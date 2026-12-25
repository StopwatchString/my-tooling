/**
 * Home model server (server, ~/serve/ai on the LAN) as the `home` provider.
 *
 * - Provider `home`: the server's live model list from `/v1/models`, or a
 *   built-in copy of it when the server can't be reached at startup. Today
 *   that is three models: `mistral5-nano-95b-a7b-mxfp4-1m` (Mistral 5 Nano, the default) and
 *   `muse-glimmer1.5-30b-nvfp4-1m` (Muse Glimmer 1.5), one per card and both loaded, and
 *   `swift-qwen4-35b-a3b-nvfp4-1m` (faster; loading it evicts one of them).
 * - Event `before_agent_start`: adds a short `home_models` prompt section
 *   saying what the models are for and how many requests run at once.
 *
 * Key: $HOME_AI_KEY. The `pi` shell function (shell/common/functions.sh)
 * fills it from 1Password (op://homelab/ai-router/pi) for each run; it is
 * never stored in a file. $HOME_AI_URL overrides the default
 * https://ai.lab.masonspeck.com (Caddy on OPNsense in front of server:8000).
 */
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

const URL_DEFAULT = "https://ai.lab.masonspeck.com";

type ServerModel = {
	id: string;
	description: string;
	use?: string;
	max_model_len: number;
	max_concurrency?: number;
	copies?: number;
	input: ("text" | "image")[];
	thinking: "effort" | "onoff";
	sampling: Record<string, unknown>;
	running?: { gpus: number[]; state: string }[];
};

// Used when the server is unreachable at startup, so the provider and its
// models always exist. Keep in step with server:~/dev/nixos-config/hosts/server/modules/services/ai/models.nix.
const SAMPLING = { temperature: 1.0, top_p: 0.95, top_k: 20, min_p: 0 };
const FALLBACK: ServerModel[] = [
	{
		id: "mistral5-nano-95b-a7b-mxfp4-1m",
		description: "Mistral 5 Nano Preview 95B-A7B (MoE, 7B active), Mistral's native MXFP4 experts, full 1M context, vision, MTP drafting - Basalt, one card plus RAM",
		use: "The default. Coding, agents, chat, long context (up to 1M tokens), images. 4 requests at once. reasoning_effort low / high (default) / max; other levels are mapped to the nearest.",
		max_model_len: 1048576,
		max_concurrency: 4,
		copies: 1,
		input: ["text", "image"],
		thinking: "effort",
		sampling: { temperature: 1.0, top_p: 1.0, min_p: 0.005 },
	},
	{
		id: "muse-glimmer1.5-30b-nvfp4-1m",
		description: "Muse Glimmer 1.5 30B (dense), Meta's own NVFP4 release, full 1M context, vision, DFlash 2 drafting - Basalt, one card",
		use: "Second opinion and parallel work beside Mistral: coding, agents, images. 4 requests at once. Very long prompts are slow (1M tokens: ~11 min; Mistral: ~2 min). reasoning_effort low / medium / high / xhigh.",
		max_model_len: 1048576,
		max_concurrency: 4,
		copies: 1,
		input: ["text", "image"],
		thinking: "effort",
		sampling: { temperature: 1.0, top_p: 0.95, top_k: 64 },
	},
	{
		id: "swift-qwen4-35b-a3b-nvfp4-1m",
		description: "Swift Qwen4-35B-A3B (UkisAI's shorter-thinking fine-tune of Qwen4-35B-A3B, NVFP4 experts) on Basalt - full 1M context, vision, one copy per GPU",
		use: "Fast and parallel: 2 requests per copy, a copy per GPU. Loading it evicts Mistral or Glimmer, whichever was used least recently. Tuned for reasoning_effort xhigh.",
		max_model_len: 1048576,
		max_concurrency: 2,
		copies: 2,
		input: ["text", "image"],
		thinking: "effort",
		sampling: SAMPLING,
	},
];

function serverUrl(): string {
	return (process.env.HOME_AI_URL || URL_DEFAULT).replace(/\/+$/, "");
}

/** HOME_AI_KEY; without it only loopback on server works (the router trusts it). */
function apiKey(): string {
	return process.env.HOME_AI_KEY || "local";
}

async function listModels(key: string, signal?: AbortSignal): Promise<ServerModel[] | undefined> {
	try {
		const r = await fetch(`${serverUrl()}/v1/models`, {
			signal: signal ?? AbortSignal.timeout(3000),
			headers: { Authorization: `Bearer ${key}` },
		});
		if (!r.ok) return undefined;
		return ((await r.json()) as { data: ServerModel[] }).data;
	} catch {
		return undefined;
	}
}

function toPiModel(m: ServerModel) {
	const effort = m.thinking === "effort";
	// The server reserves KV for prompt + max_tokens per request, so the
	// high-concurrency model gets a smaller output budget per agent.
	const maxOut = (m.max_concurrency ?? 1) > 2 ? 32768 : 65536;
	return {
		id: m.id,
		name: `${m.id} (home) ${m.description}`,
		reasoning: true,
		input: m.input,
		contextWindow: m.max_model_len,
		maxTokens: Math.min(maxOut, Math.floor(m.max_model_len / 4)),
		cost: { input: 0, output: 0, cacheRead: 0, cacheWrite: 0 },
		thinkingLevelMap: effort
			? { minimal: null, low: "low", medium: "medium", high: null, xhigh: "xhigh", max: null }
			: { minimal: null, low: null, medium: null, high: "high", xhigh: null, max: null },
		samplingParams: m.sampling,
		compat: {
			supportsStore: false,
			supportsDeveloperRole: false,
			supportsReasoningEffort: false,
			maxTokensField: "max_tokens",
			thinkingFormat: "chat-template",
			chatTemplateKwargs: {
				enable_thinking: { $var: "thinking.enabled" },
				...(effort ? { reasoning_effort: { $var: "thinking.effort", omitWhenOff: true } } : {}),
			},
		},
	} as const;
}

export default async function (pi: ExtensionAPI) {
	const key = apiKey();
	const live = await listModels(key);
	const models = live?.length ? live : FALLBACK;

	pi.registerProvider("home", {
		baseUrl: `${serverUrl()}/v1`,
		api: "openai-completions",
		apiKey: key,
		models: models.map(toPiModel),
		async refreshModels(ctx) {
			const fresh = await listModels(key, ctx.signal);
			return (fresh?.length ? fresh : models).map(toPiModel);
		},
	});

	const lines = models.map((m) => {
		const n = (m.max_concurrency ?? 1) * Math.max(m.copies ?? 1, 1);
		const par = n > 1 ? `; ${n} requests run at once, more wait in a queue (never truncated)` : "";
		return `- home/${m.id}: ${m.description}${par}.${m.use ? ` ${m.use}` : ""}`;
	});
	const section =
		`Local models on the home server (OpenAI-compatible API at ${serverUrl()}/v1; ` +
		`LAN clients send $HOME_AI_KEY as a Bearer token)` +
		(live ? ":" : " - not reachable when this session started:") +
		`\n${lines.join("\n")}`;

	pi.on("before_agent_start", (event) => {
		event.systemPromptOptions.sections.home_models = section;
	});
}

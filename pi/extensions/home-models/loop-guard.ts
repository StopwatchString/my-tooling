/**
 * Loop guard for the `home` provider: wraps its stream (index.ts registers it).
 *
 * Mistral 5 Nano can get stuck in long sessions, on any engine: it repeats itself
 * inside one thought, or copies the previous turn's reasoning and tool calls
 * turn after turn (discussions 68 and 71 on the model's Hugging Face page). What
 * stopped the copying there was no longer sending old reasoning back, so:
 *
 * - A thought that repeats itself is cut off as a retryable error. Pi drops the
 *   attempt and asks again (settings `retry`, 3 times), also with `-p` and
 *   `--mode json`, where it shows as `auto_retry_start`.
 * - After that, or when two turns in a row have the same reasoning, reasoning
 *   from before that point is left out of requests. Newer reasoning is sent as
 *   usual. The saved session isn't changed.
 * - MAX_SAME_TURNS turns in a row with the same reasoning and the same calls end
 *   the run with an error, so an unattended run can't go on all night.
 */
import type { AssistantMessage, SimpleStreamOptions, StreamFunction } from "@earendil-works/pi-ai";
import { createAssistantMessageEventStream, openAICompletionsApi } from "@earendil-works/pi-ai/compat";

type Stream = StreamFunction<"openai-completions", SimpleStreamOptions>;
type Context = Parameters<Stream>[1];

const GRAM = 40; // characters compared at a time
const CHECK_EVERY = 2000; // new characters of thinking between checks
const WINDOWS = [4000, 12000, 40000]; // short loops up to two long thoughts taking turns
const MIN_NEW = 0.25; // below this share of distinct text a window is a loop (about 4 copies)
const MIN_REASONING = 300; // shorter reasoning ("still building, wait") may repeat
const SAME = 0.8;
const MAX_SAME_TURNS = 8;

function grams(text: string): Set<string> {
	const set = new Set<string>();
	for (let i = 0; i + GRAM <= text.length; i++) set.add(text.slice(i, i + GRAM));
	return set;
}

/** Whether the end of `text` keeps repeating itself. */
export function isLooping(text: string): boolean {
	return WINDOWS.some((w) => text.length >= w && grams(text.slice(-w)).size < MIN_NEW * (w - GRAM + 1));
}

function reasoning(m: AssistantMessage): string {
	return m.content.map((b) => (b.type === "thinking" ? b.thinking : "")).join("");
}

function calls(m: AssistantMessage): string {
	return JSON.stringify(m.content.map((b) => (b.type === "toolCall" ? [b.name, b.arguments] : 0)).filter(Boolean));
}

/** Whether two turns start with (nearly) the same reasoning. */
export function sameReasoning(a: AssistantMessage, b: AssistantMessage): boolean {
	const [x, y] = [reasoning(a).slice(0, 1500), reasoning(b).slice(0, 1500)];
	if (Math.min(x.length, y.length) < MIN_REASONING) return false;
	const [gx, gy] = [grams(x), grams(y)];
	let shared = 0;
	for (const g of gx) if (gy.has(g)) shared++;
	return shared > SAME * Math.max(gx.size, gy.size);
}

/** How many of the last turns repeat the one before in both reasoning and calls. */
export function sameTurns(turns: AssistantMessage[]): number {
	let n = 0;
	for (let i = turns.length - 1; i > 0; i--, n++) {
		if (!sameReasoning(turns[i], turns[i - 1]) || calls(turns[i]) !== calls(turns[i - 1])) break;
	}
	return n;
}

/** Leaves out the reasoning of turns up to `until`; a turn that is only reasoning stays as it is. */
export function dropReasoning(context: Context, until: number): Context {
	return {
		...context,
		messages: context.messages.map((m) => {
			if (m.role !== "assistant" || m.timestamp > until) return m;
			const content = m.content.filter((b) => b.type !== "thinking");
			return content.length ? { ...m, content } : m;
		}),
	};
}

function errorMessage(model: Parameters<Stream>[0], text: string, partial?: AssistantMessage): AssistantMessage {
	return {
		role: "assistant",
		content: [],
		api: model.api,
		provider: model.provider,
		model: model.id,
		usage: {
			input: 0,
			output: 0,
			cacheRead: 0,
			cacheWrite: 0,
			totalTokens: 0,
			cost: { input: 0, output: 0, cacheRead: 0, cacheWrite: 0, total: 0 },
		},
		timestamp: Date.now(),
		...partial,
		stopReason: "error",
		errorMessage: text,
	};
}

/** `inner` with the guard around it. Subagents run in this process too: state is per session. */
export function guard(inner: Stream = (...args) => openAICompletionsApi().streamSimple(...args)): Stream {
	const dropUntil = new Map<string, number>();
	return (model, context, options) => {
		const session = options?.sessionId ?? "";
		const turns = context.messages.filter((m) => m.role === "assistant");
		const last = turns.at(-1);
		const out = createAssistantMessageEventStream();

		if (sameTurns(turns) >= MAX_SAME_TURNS - 1) {
			// Worded so that pi doesn't take it for a passing failure and retry.
			const error = errorMessage(model, `Stopped by the loop guard: ${MAX_SAME_TURNS} turns in a row with the same reasoning and tool calls.`);
			out.push({ type: "error", reason: "error", error });
			return out;
		}
		const before = turns.at(-2);
		if (last && before && sameReasoning(last, before)) dropUntil.set(session, last.timestamp);

		const until = dropUntil.get(session);
		const stop = new AbortController();
		const signal = options?.signal ? AbortSignal.any([options.signal, stop.signal]) : stop.signal;
		const stream = inner(model, until === undefined ? context : dropReasoning(context, until), { ...options, signal });

		void (async () => {
			let thought = "";
			let checked = 0;
			for await (const event of stream) {
				if (event.type === "thinking_start") {
					thought = "";
					checked = 0;
				}
				if (event.type === "thinking_delta") {
					thought += event.delta;
					if (thought.length - checked >= CHECK_EVERY) {
						checked = thought.length;
						if (isLooping(thought)) {
							stop.abort();
							if (last) dropUntil.set(session, last.timestamp);
							// "provider returned error" is what makes pi retry.
							const text = `Provider returned error: the model repeated the same thoughts (loop guard, after ${thought.length} characters)`;
							out.push({ type: "error", reason: "error", error: errorMessage(model, text, event.partial) });
							return;
						}
					}
				}
				out.push(event);
			}
		})().catch((e: unknown) => {
			out.push({ type: "error", reason: "error", error: errorMessage(model, e instanceof Error ? e.message : String(e)) });
		});
		return out;
	};
}

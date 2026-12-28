# pi

Configuration for the [pi coding agent](https://github.com/earendil-works/pi).
`./setup.sh` at the repo root wires it into `~/.pi/agent/` (Linux and macOS),
together with the `pi/` directory of any downstream layer (see
`../docs/integration-guide.md`).
Only config that applies on every machine lives here. The one shared service
it knows about is the home model server (`home-models/`); secrets and
anything for a single machine stay untracked in `~/.pi/agent/` or
`~/.config/shell/local.sh`.

Formerly the separate `~/dev/pi-harness` repo, which is retired.

## Installing pi

This repo configures pi; it doesn't install it.

- **NixOS:** the `pi-coding-agent` package, in `environment.systemPackages`.
  Update it with the system;
  `pi update` can't. Don't also keep pi's own launcher in `~/.local/bin`: it
  comes first in PATH and hides the Nix one.
- **macOS:** Homebrew's `pi-coding-agent`, in the `../Brewfile`. Update it
  with `brew upgrade`.
- **Elsewhere (Ubuntu):** pi's installer, which keeps releases in
  `~/.pi/agent/install/` and a launcher at `~/.local/bin/pi`; `pi update`
  updates it.

## How it's wired

| Repo path | In `~/.pi/agent/` | How |
|---|---|---|
| `extensions/`, `skills/`, `themes/` | same names | real dirs; each item symlinked; pi auto-loads them |
| `mcp.json` | `mcp.json` | **merged**; pi's built-in MCP servers (see below) |
| `../agents/AGENTS.md` | `AGENTS.md` | copied into a managed block; shared with Claude Code |
| `settings.json` | `settings.json` | **merged** (see below) |

Items with the same name in a later layer replace this repo's (setup warns).
Merged files take every layer's keys, later layers winning. Text in a file
outside the managed block is the host's own and comes last.

After changing anything, run `/reload` in pi (or restart it).

### Settings

pi rewrites `~/.pi/agent/settings.json` itself (package list, changelog
version, ...), so it is merged, not linked.
`settings.json` here holds the intended values; `./setup.sh` merges them into
the live file (repo wins for those keys, everything else is left alone) and
drops the old `pi-harness` package entry. `./setup.sh -s` reports `DIFF` when
the live file has drifted.

| Key | Value | Purpose |
|---|---|---|
| `defaultProvider` | `home` | start on the home model server (`home-models/`) |
| `defaultModel` | `mistral5-nano-95b-a7b-mxfp4-1m` | its model |
| `quietStartup` | `"header"` | keep the header (`header.ts`, which also lists the context files) but hide pi's startup listings ([Context], [Skills], [Extensions], ...); warnings still show. `pi --verbose` brings the listings back for one run |
| `compaction.enabled` | `true` | summarise old messages by itself when the context fills up, also in the middle of a headless run (`pi -p`), which then carries on |
| `compaction.modelOverrides` | Mistral: `reserveTokens` 548576 | compact Mistral 5 Nano at 500,000 tokens (its 1,048,576 window minus this; change both together) instead of near 1M: the reports of it looping are from about 300K tokens up |
| `theme` | `claude-light/claude-dark` | Claude Code's colours (`themes/`), light or dark to match the terminal |

To try a value without committing, edit the live file directly.

### MCP servers

`mcp.json` uses pi's built-in MCP support (`docs/mcp.md`). Changes made in
`/mcp` (exposure, enable/disable) and `pi mcp add`/`remove` write to the live
`~/.pi/agent/mcp.json`. Servers added there stay; changes to a server defined
here are reset by the next `./setup.sh`, so copy those back. Keep only
servers every machine should have here.

| Server | What |
|---|---|
| `home-search` | Web search on the home server (`server`: SearXNG + mcp-searxng) at `https://search.lab.masonspeck.com/mcp`. `searxng_web_search` and `web_url_read` are `direct` tools; the other two are hidden. Bearer key `$HOME_SEARCH_KEY` (`op://homelab/search/MCP_HTTP_AUTH_TOKEN`), needed on server too. Check with `pi mcp list`. |
| `sourcebot` | Code search on the home server (`server`) at `https://code.lab.masonspeck.com/api/mcp`: grep/search over the indexed repos, file reads, symbol navigation, `ask_codebase` (answered by the router's model). Key `$HOME_CODE_KEY` (`op://homelab/sourcebot/pi_api_key`), sent as `Bearer sbk_${HOME_CODE_KEY}` (Sourcebot API keys need the `sbk_` prefix); server registers it (`sourcebot-api-keys.service`). |

## Contents

- `extensions/home-models/`: the home model server (the AI router on `server`)
  as provider `home`: `mistral5-nano-95b-a7b-mxfp4-1m` (Mistral 5 Nano, full 1M context,
  vision), always running as a copy on each of its two GPUs, 8 requests at once. Reads the live list
  from `/v1/models`, falling back to a built-in copy if the server is
  unreachable, and adds a `home_models` system-prompt section. The key comes
  from `$HOME_AI_KEY`, which the `pi` shell function
  (`shell/common/functions.sh`) reads from 1Password with the two search keys
  (`op://homelab/ai-router/pi`; one `op inject` per boot, then kept in memory by `shell/common/home-keys.sh`), so machines need only
  the `op` CLI, signed in to an account that can see the `homelab` vault. `HOME_AI_URL` overrides the default
  `https://ai.lab.masonspeck.com` (LAN or WireGuard).
  `loop-guard.ts` watches the replies, since Mistral can get stuck repeating itself: a thought that
  repeats is cut off and retried (pi's `retry`, 3 times), and after that, or when two turns in a row
  have the same reasoning, older reasoning is no longer sent. Eight turns in a row with the same
  reasoning and tool calls end the run with an error (`pi -p` exits 1; `--mode json` exits 0, with
  `stopReason: "error"` in the last message).
- `extensions/header.ts`: replaces the startup header (logo, key hints,
  onboarding text) with the pi logo, version and working directory
  (the model is in the footer), followed in grey by the loaded context files (what pi listed
  under `[Context]`). The other listings are off (`quietStartup`, above).
- `extensions/exit.ts`: `/exit` quits pi. Hides `/quit`, `/share`, `/bug`,
  `/fork`, `/clone`, `/llama`, `/tree`, `/export`, `/import` and `/changelog`
  from the `/` menu (`HIDDEN`; typing one still works, pi has no way to
  remove built-ins)
- `extensions/cd.ts`: `/cd <dir>` moves the conversation to another
  working directory. pi ties the cwd to the session, so it copies the session
  into a new one for `<dir>` (filed with that directory's sessions) and
  switches to it: history kept, tools, system prompt and context files
  rebuilt for `<dir>`, running tasks stopped. A note for the model goes into
  the conversation, shown as a tool-style line (`⏺ cd ~/dir`, `⎿ from ~/old`). Takes relative paths, `~`, `-` (previous) or nothing (home);
  tab completes directories. Needs a saved session (not `--no-session`, and
  not before the first message).
- `extensions/footer.ts`: replaces pi's two-line footer with one line in the
  style of the Claude Code status line: `user@host:dir` (zsh prompt colors),
  the model with its thinking level, and context fill (`ctx 8%`). The
  permission mode (`modes.ts`) sits at the right; other extension statuses
  still get a second line. The task view (`tasks/`) ends with the same line
  for the agent it shows.
- `extensions/code-blocks/` (experimental): code blocks in markdown drawn
  as a tinted panel with the language in its top border instead of ```
  fences: syntax highlighting, line numbers (blocks of more than one line),
  indent guides, brackets coloured by depth (unmatched ones red), long lines
  wrapped inside the panel.
  Highlighting comes from tree-sitter (`treesitter.ts`) for bash, C, C++,
  Go, JavaScript, JSON, Lua, Python, Rust, TSX and TypeScript, and from pi's
  highlight.js for anything else (and for the moment after start-up while
  the grammars load).
  - Colours come from a code theme: `/code-theme` picks one (saved in
    `~/.pi/agent/code-blocks.json`), `light/dark` picks by pi's appearance.
    Default `vs-light/vs-dark`, Visual Studio 2022's Light and Dark (control
    keywords purple, as there). Also `dark-plus`/`light-plus` (VS Code) and
    `pi` (pi's own `syntax*` colours on a tint of the terminal). A theme is a
    JSON file in `themes/` (format in `themes.ts`): panel colours plus
    tree-sitter capture names to colours; highlight.js blocks are mapped
    onto the same colours. Only the panels use it: inline `code` and the
    rest of the text stay as pi draws them.
  - Copying a block from the terminal takes the borders
  and numbers along. pi has no hook for this, so it patches pi-tui's
  `Markdown` (check after a pi upgrade); delete the directory to go back to
  pi's fences.
  - `vendor/` holds the pinned tree-sitter files: web-tree-sitter 0.27.0,
    each grammar's release `.wasm`, its highlight queries and licence (all
    MIT, about 11 MB). `vendor/manifest` lists each file with its sha256 and
    source; `vendor/fetch.sh` fetches and checks them (`--check` only
    checks, offline). pi reads the checked-in copies and passes them to
    tree-sitter as bytes: no code is fetched or sent anywhere at runtime.
  - To add a language: put its `.wasm`, `highlights.scm` and `LICENSE`
    lines (pinned to a release commit) in the manifest, run `fetch.sh`, and
    add it to `GRAMMARS` (and `ALIASES`) in `treesitter.ts`.
- `extensions/context-bar.ts` (experimental): turns the prompt's rules
  (above and below the input) into bars that fill with the context, shading
  from green through yellow (70%) to red (90%). The task view shows it above
  an agent's status line. `/context-bar` toggles it (`on`/`off` to set it), saved in
  `~/.pi/agent/context-bar.json` for later sessions; on by default. Delete
  the file and `/reload` to drop it; the editor draws it only while it is
  loaded.
- `extensions/editor.ts`: the input box in the style of Claude Code's prompt:
  grey rules above and below (instead of rules coloured by thinking level)
  and a `>` before the text. In bash mode (`!`), the rules and the `>` take the
  bash-mode colour. With `context-bar.ts` loaded, both rules are its
  context bar (except in bash mode). Esc twice clears the text, as in Claude Code (the first
  marks the rule "Esc again to clear"; ↑ brings the text back); while pi
  works, Esc still interrupts. pi's `editorPaddingX` setting is ignored.
- `extensions/user-message.ts`: sent messages in the style of Claude Code's
  transcript: `> ` before the text on a one-line `userMessageBg` band,
  instead of pi's padded block. pi has no
  hook for this, so it patches the exported `UserMessageComponent`; check it
  still works after a pi upgrade.
- `extensions/working.ts`: Claude Code's working status. While pi works:
  `✢ Gesticulating… (13s · ↓ 624 tokens · esc to interrupt)` with Claude
  Code's spinner and verbs; when done, `✻ Churned for 19s · ↓ 1.2k tokens ·
  done 12:04 AM` stays in the transcript (a custom entry, not sent to the
  model). Tokens are estimated while streaming and replaced by the
  provider's count per message. Thinking is never shown: it patches the
  exported `AssistantMessageComponent` to drop thinking blocks (check after
  a pi upgrade).
- `extensions/tools.ts`: tool calls in the style of Claude Code's
  transcript: `⏺ Bash(git status)` with the result under `⎿`, no panel.
  The bullet blinks while the call runs, then turns green, or red on an error.
  Bash, MCP and other output is cut to 3 lines, and a new file to its first 10.
  Read, grep, find and ls show only a summary ("Read 125 lines"), and a run of
  them with no text in between folds into one line ("Read 3 files"). Edits
  show "Updated <file> with 1 addition and 1 removal" and the diff the way
  Claude Code draws it: numbered, syntax-highlighted lines, removed and added
  ones on dark red and green bands (the colours of its own diff view, dark or
  light by theme), with the changed words in a stronger shade. MCP tools
  read `server - tool (MCP)(args)`. pi's expand key (`ctrl+o`) or a click on a row
  shows every call in full. Uses pi's `registerToolRenderer`, so it covers
  every tool without patching.
- `extensions/assistant-message.ts`: a `⏺` before each block of assistant
  text, like tool calls. pi has no hook for this, so it patches the exported
  `AssistantMessageComponent` (check after a pi upgrade).
- `extensions/modes.ts`: permission modes like Claude Code's, cycled with
  shift+tab (which no longer cycles the thinking level) or set with `/mode`,
  and shown at the right of the footer:
  - `⏸ read-only` (lavender): only tools that read or look things up. A tool
    counts when its `readOnlyHint` annotation says so: MCP servers declare it
    per tool (all of home-search's, and sourcebot's except `create_skill` and
    `update_skill`), and our own tools set it where they register
    (`bash_output`, `task_log`, `task_list`). pi's built-in readers (read,
    grep, find, ls) carry no hints and are listed in `READ_TOOLS`, with the
    tools that only run other tools (agent, codemode, tool_search), whose
    calls are checked too. `READ_ONLY_OVERRIDES` corrects a server's hints,
    per server or tool. Anything else is blocked: bash, edit, write,
    task_stop. Annotations are never sent to the model, so this costs no
    context.
  - `⏵⏵ safe` (yellow, Claude Code's auto mode): every tool call goes to a
    model first, with the user's latest messages, and runs only if it answers
    ALLOW; a block reason goes back to the agent. If the check fails, pi asks
    you. `/safe-model` picks the checking model from pi's models (default: the
    session's); the choice is saved in `~/.pi/agent/modes.json`. The footer
    shows the checking model and how many calls it let run and blocked
    (`⏵⏵ safe mode · mistral5-nano-95b-a7b-mxfp4-1m · ✓ 12 ✗ 1`), counted across subagents since pi
    started.
  - `⏵⏵ unsafe` (red): stock pi, nothing checked. Every start begins here.
  The mode applies to subagents too, survives `/reload`, and is added to the
  system prompt in read-only and safe mode.
- `extensions/tasks/`: background shells and subagents, in the style of Claude
  Code. While one runs, the model ends its turn, and a message with the result
  starts its next turn when the task ends.
  - `bash` (replaces pi's) takes `run_in_background`. `bash_output` reads
    what a background shell has printed since the last look. Output is also
    logged to `$TMPDIR/pi-tasks/`.
  - `agent` starts a subagent: a fresh pi session in this process, in a
    working directory the model picks, with auto-compaction on (the setting
    is off for the main session) and the same model, extensions and MCP
    servers. `allow_subagents` decides whether it gets `agent` itself. Its
    final message is the answer. An agent finishes only once everything it
    started has finished too.
  - `agent_message` sends an agent more instructions. A running agent reads
    them after its current step. A finished or stopped one carries on with
    its context and answers again. One from before a restart starts afresh,
    with its saved conversation as context.
  - `task_stop` stops a shell or agent and everything it started.
  - Tasks are saved in the session file as hidden `task` entries, never
    sent to the model. For a shell: its command, status, exit code and the
    last 20 KB of output. For an agent: its conversation, meaning the
    orchestrator's messages, the agent's text replies, and its tool calls
    with their results (arguments cut to 2 KB, results to 4 KB, keeping the
    start and end), without thinking. Subagents' own tasks go into the top-level session.
    After a restart (`pi -c`), tasks that were running show as
    interrupted. `task_log` gives the model a task's record and
    `task_list` lists the tasks.
  - The list below the prompt shows the tasks, with subagents' own tasks
    nested under them, and an agent's context fill (`ctx 6%`). ↓ in an empty
    prompt moves into it: enter opens a full-screen view (a shell's command
    and its live output, or an agent's prompt and live transcript, with the
    footer's status line for it: directory, model, context fill, mode), and
    x stops the task. Finished tasks stay
    listed until you send your next prompt. `/tasks` lists every task in the
    session, finished ones included.
  - Quitting pi or switching sessions stops the session's tasks (recorded
    as interrupted) and ends its agents' sessions; `/reload` keeps them.
- `themes/claude-dark.json`, `claude-light.json`: Claude Code's dark and
  light palettes (taken from its binary, v2.1.310), mapped onto pi's colour
  roles: lavender inline code, links and accent (Claude Code's own accent,
  its orange, is left out), grey prompt rules, pink bash mode, no panels
  behind tool calls, and the code highlighting Claude Code uses (Monokai
  Extended on dark, GitHub on light). Var names follow Claude Code's theme
  keys.
- `skills/`: empty (shared skills live in `../ai/skills/`)

Everything else is pi's stock behavior.

Not tracked (machine-local or secret, stay in `~/.pi/agent/`): `auth.json`,
`models.json`, `models-store.json`, `trust.json`, `modes.json`, `context-bar.json`, `code-blocks.json`, `sessions/`, `bin/`, `install/`.

## Development

```bash
npm run check   # links .pi-sdk, installs typescript once, type-checks extensions
```

It needs Node.js. On NixOS without it installed:

```bash
nix shell nixpkgs#nodejs -c npm run check
```

See `AGENTS.md` for conventions.

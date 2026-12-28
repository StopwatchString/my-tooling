# my-tooling — dotfiles

Personal dotfiles for **Linux and macOS** (Ubuntu is the main Linux; NixOS also
appears). Windows support was dropped on purpose; don't add it back.

This repo is the **base layer** of a layered build. `setup.sh` assembles each
config from a stack of layers: this repo, then any downstream repos (each
runs its own `setup.sh`, which execs this one with `--layer <dir>`), then the
untracked host layer `~/.config/dotfiles/host/`. Later layers win, and the
host's own files win over everything. Run on its own, `setup.sh` treats
this repo as the last layer and removes what an earlier run built from
layers that aren't in the stack any more. How downstream repos plug in:
`docs/integration-guide.md`. Keep it in sync with `layer.sh`.

## Layout

```
setup.sh              Entry point (Linux and macOS): sources lib/build.sh
layer.sh              This repo's targets: what goes where, and the path
                      conventions downstream layers fill in
lib/build.sh          Layered build engine (targets, status, prune, uninstall)
lib/os.sh             POSIX OS helpers: dotfiles_os, is_linux, is_macos,
                      is_nixos, has_cmd
lib/nvim-layers.lua   Puts every layer's nvim/ on the runtimepath, runs its init.lua
docs/integration-guide.md  How to build a downstream layer (written for agents)
shell/                Stages, sourced per layer by the generated loaders
  common/             Both shells: env.sh, aliases.sh, functions.sh
  os/linux.sh         OS-specific bits (apt/fwupd aliases, ls colors)
  os/macos.sh         (Homebrew shellenv, brew update alias)
  bash/rc.bash        bash history, prompt, completion (last bash stage)
  zsh/early.zsh       submodule self-heal, p10k instant prompt (first zsh stage)
  zsh/rc.zsh          zsh options, keys, plugins, prompt (last zsh stage)
  zsh/env.zsh         cargo env, for every zsh incl. scripts (~/.zshenv)
  zsh/p10k.zsh        Powerlevel10k config, sourced from the repo
  zsh/plugins/        git submodules: powerlevel10k, zsh-autosuggestions
nvim/                 Neovim 0.12+ config (uses vim.pack), loaded from a block
                      in ~/.config/nvim/init.lua
tmux/tmux.conf        source-file'd from a block in ~/.tmux.conf
ghostty/config        -> ~/.config/ghostty/config (highest layer wins)
gnome-terminal/profile.dconf  GNOME Terminal profile (Solarized Dark, font);
                      loaded by setup.sh via scripts/gnome-terminal-profile.sh
fonts/                UbuntuMono Nerd Font Mono TTFs, installed by setup.sh via
                      scripts/install-fonts.sh (also sets GNOME Terminal /
                      Ptyxis to the font; Ghostty sets it in ghostty/config).
                      Not on NixOS, see "NixOS" below
zed/                  settings.json, keymap.json -> ~/.config/zed/ (both
                      OSes; Zed's own saves land in the repo). Provider
                      keys never go in the file or the keychain: the
                      `zed` function in shell/os/macos.sh launches Zed
                      with LOCAL_API_KEY / HOME_API_KEY (1Password)
vscode/               settings.json, keybindings.json -> VS Code's User dir
                      (VS Code's own saves land in the repo);
                      extensions.txt, installed by a setup step; jai/, a small
                      extension with Jai's highlighting
ssh/config            Include'd from a block at the bottom of ~/.ssh/config
ssh/op-agent.sh       -> ~/.ssh/op-agent.sh; loads SSH keys from 1Password
                      (op CLI) into the agent on ~/.ssh/agent.sock
ssh/op-agent-login.sh -> ~/.ssh/op-agent-login.sh (Linux); run at desktop
                      login by a generated ~/.config/autostart entry
git/config            include'd from a block at the top of ~/.gitconfig
lang/clang/.clang-format  -> ~/.clang-format (highest layer wins)
lang/clangd/config.yaml   joined into the clangd user config (path per OS)
agents/AGENTS.md      Global agent instructions, copied into blocks in
                      ~/.claude/CLAUDE.md and ~/.pi/agent/AGENTS.md
claude/settings.json  merged into ~/.claude/settings.json
claude/statusline.sh  -> ~/.claude/statusline.sh (Claude Code status line)
ai/skills/            Agent skills, each linked into ~/.agents/skills (pi)
                      and ~/.claude/skills (Claude Code). bento-slides
                      bundles its own copies of bento.page's agent guide,
                      schema, empty app and gallery samples so it never
                      goes online; its update.sh refreshes them
vendor/               Third-party repos as shallow git submodules, checked
                      out by the setup step: bento (nyblnet/bento, single-file
                      .bento.html office apps; source and design docs). Update with
                      `git submodule update --remote --depth 1 vendor/<name>`
pi/                   pi coding agent config (formerly ~/dev/pi-harness); see
                      pi/README.md. extensions/ skills/ themes/ items are linked into
                      ~/.pi/agent/<dir>/; settings.json, mcp.json are merged.
                      Kept minimal on purpose: the home model server, MCP
                      servers, skills. Machine-specific bits stay untracked.
scripts/              Standalone utilities, not linked
                      (nvidia-nix-link.sh, install-fonts.sh,
                      install-clice.sh (C/C++ LSP; re-run to upgrade),
                      install-jai-grammar.sh (builds tree-sitter-jai for
                      nvim and Zed from a pinned commit), install-jails.sh
                      (Jai LSP: hgranthorner's Jails fork, pinned, plus
                      scripts/patches/),
                      install-vscode-extensions.sh,
                      gnome-terminal-profile.sh load|export, cheatsheet.sh
                      a.k.a. the `cheat` alias)
Brewfile              macOS Homebrew packages; a setup step installs what's
                      missing (no upgrades, no removals). Refresh with
                      `brew bundle dump --force --file "$DOTFILES/Brewfile"`
```

## Setup

- Always run `./setup.sh` (both OSes; OS differences are `is_macos`
  conditionals in `layer.sh`). Flags: none = build everything, `-n` dry run,
  `-s` status, `-u` uninstall, `--layer DIR` (repeatable), `--skip PATTERN`
  (this also removes what an earlier run installed for the targets it matches).
- Pushing is allowed; then update the other machines (`~/dev/homelab/AGENTS.md`).
- `lib/build.sh` sources each layer's `layer.sh` in stack order. Targets run
  as they're declared and each one gathers its path from **every** layer:
  - `link <path> <dest>`: symlink to the highest layer's file.
  - `link_each <dir> <dest dir>`: link every item of `<dir>` from every
    layer; same name in two layers → later wins, with a `WARN`. A
    `.remove-<item>` file in a layer's `<dir>` lists item names (one per
    line) it removes from lower layers.
  - `block <dest> top|bottom hash|lua|html <render...>`: a marked block in a
    file the host owns; the host's lines outside it win.
  - `generate <dest> <render...>`: a whole generated file (no includes
    possible); host overrides go in the host layer.
  - `json <path> <dest> [filter]`: deep-merge every layer's JSON(C) over the
    live file, for files the app also writes. Removes keys a layer stops
    setting; a `null` value deletes the key, so a higher layer can drop a
    lower layer's key. Needs `jq`.
  - `step <name> <check fn> <apply fn>`: setup that isn't a file (git
    submodules, fonts + terminal font, GNOME Terminal
    profile, missing Homebrew packages on macOS). The apply only runs when
    the check fails. Scripts that back a step take a `--check`/`check` mode
    that changes nothing and exits 0 when already done.
  - `need <command> <why>`: a command setup relies on but doesn't install
    (`jq`); missing is reported as a problem with an install hint.
  - `shadow_check <dir>`: warn when two layers have the same file (nvim/lua).
  - Renderers for block/generate: `render_concat`, `render_each`,
    `render_lines`, plus `render_shell`/`render_nvim`/... in `layer.sh`.
- What was built is recorded in `~/.config/dotfiles/build/managed`
  (generated loaders and JSON state live there too). The next run removes
  whatever it no longer declares; `-s` shows those as `stale`.
- Idempotent. Files in the way are moved to `<dest>.backup.<timestamp>`; old
  symlinks into a layer (the pre-layering setup) are replaced, including
  whole-directory ones like `~/.config/nvim`.
- **To add a config:** put the file under a conventional path, then declare a
  target in `layer.sh`. **Prefer `link`** (the user wants edits on either
  side to land in the repo, including what the app saves itself), or
  `link_each` for directories of named items. Use `block`/`json` only when a
  link can't work: the app replaces the link on save, the file collects
  machine-specific content (installers appending to shell rc files, ssh
  hosts), or it mixes in per-machine state (Claude Code, pi settings). Then
  document the path in the integration guide's conventions table.
- Every script meant to be run by hand (`setup.sh`, `scripts/*`,
  `pi/dev-setup.sh`, `ai/skills/bento-slides/update.sh`) takes
  `-h`/`--help` and exits 2 on unknown arguments.
- `setup.sh`, `layer.sh` and `lib/build.sh` must run under **bash 3.2** (macOS
  `/bin/bash`): no associative arrays, no `mapfile`, no `readlink -f`, no
  `${var,,}`. `layer.sh` runs under `set -euo pipefail`.

## NixOS

- On NixOS (`is_nixos`), the system configuration in the `nixos-config` repo
  installs software and `setup.sh` leaves out the fonts and clice steps:
  downloaded binaries mostly don't run there. macOS and other Linuxes still
  get them from the steps. The Jai grammar comes from there too; its step only
  puts Zed's extension together.
- Neovim, Zed and VS Code are meant to run the same language servers, from
  PATH: a change in `nvim/lsp/` or `nvim/lua/base/lsp.lua` usually needs one in
  `zed/settings.json` and `vscode/settings.json` + `extensions.txt`.
- The dotfiles themselves stay in this repo on every OS, linked, so edits are
  live without a rebuild. No Home Manager.
- `nixos-config` pins its own clice and tree-sitter-jai. `nvim/queries/jai` are
  the queries of the pinned tree-sitter-jai commit (cpoile's fork): move them,
  `GRAMMAR_REV` in `scripts/install-jai-grammar.sh` and that pin together.

## Shell conventions

- The host's `~/.bashrc`, `~/.zshrc`, `~/.zshenv` and `~/.bash_profile` are
  real files with a managed block at the top; the host's own lines below it
  win. The block sources a loader generated into
  `~/.config/dotfiles/build/` (`bashrc`, `zshrc`, `zshenv`).
- The loader sets `$DOTFILES` (this repo), `$DOTFILES_LAYERS`, `$DOTFILES_OS`,
  sources `lib/os.sh`, then runs each stage for every layer (with
  `$DOTFILES_LAYER` set to that layer) before the next stage:
  bash: `os/<os>.sh`, `common/env.sh`, `common/aliases.sh`,
  `common/functions.sh`, legacy `~/.config/shell/local.sh`, `bash/rc.bash`.
  zsh: `zsh/early.zsh` first, then the same, ending with `zsh/rc.zsh`.
- Everything under `shell/common`, `shell/os` must parse in **both bash and
  zsh** (and `lib/os.sh` in plain `sh`). Only bash/zsh-specific settings
  (history, prompt, completion, shopt/setopt) go in the per-shell stages.
- Guard tool-specific aliases with `has_cmd`.
- zsh plugins are submodules under `shell/zsh/plugins/`. `early.zsh` runs
  `git submodule update --init` itself if they're missing (fresh clone without
  `--recursive`) and `rc.zsh` falls back to a plain prompt if that fails.
  Plugins are sourced directly, no plugin manager. Anything that prints or
  reads input must go in `early.zsh` above the p10k instant-prompt block.
- `p10k configure` writes back to `shell/zsh/p10k.zsh` (via
  `POWERLEVEL9K_CONFIG_FILE`); review the diff, it replaces the trimmed file
  with the full generated one.
- In tmux, `ssh-refresh` runs before every prompt (bash `PROMPT_COMMAND`, zsh
  `precmd`) so panes use the ssh agent of whichever client attached last,
  or `~/.ssh/agent.sock` if that client has none.
- Exported for use anywhere: `$DOTFILES`, `$DOTFILES_LAYERS`, `$DOTFILES_OS`,
  `$DEV` (`~/dev`).

## SSH notes

- 1Password goes through the `op` CLI by default, not the desktop app, on
  every machine, app installed or not (`OP_BIOMETRIC_UNLOCK_ENABLED=false`
  in `shell/common/env.sh`; the `op` wrapper in `functions.sh` asks for the
  master password when there's no session and caches it in
  `$XDG_RUNTIME_DIR`). `op-desktop on` switches one shell (op and ssh) to
  the desktop app; `op-desktop off` switches back.
- `ssh/config` runs `~/.ssh/op-agent.sh` (`ssh/op-agent.sh`) through a
  `Match exec` before every connection and uses the plain ssh-agent on
  `~/.ssh/agent.sock`. The script starts that agent if needed and, when it's
  empty and there's a terminal, signs in to `op` and loads every "SSH Key"
  item; they stay until reboot, `ssh-add -D` or `op signout`. Agents without
  a terminal (Claude Code's shell) can use the keys once they're loaded.
  Skipped inside an ssh session whose forwarded agent holds keys, and after
  `op-desktop on` while the app's agent socket exists.
- On Linux desktops, `ssh/op-agent-login.sh` runs at login (generated
  `~/.config/autostart/op-agent-login.desktop`). If the agent has no keys, it
  opens a Ghostty window (else Konsole) that runs `op-agent.sh`, so you type
  the master password once per boot and agents without a terminal can sign
  commits from the start. The same sign-in fetches pi's keys for the home
  server into memory (`shell/common/home-keys.sh`), so pi, also without a
  terminal, needs no session later; `home-keys --refresh` after changing one.
  Closing the window skips it. Headless machines
  never run it.
- The block at the top of `~/.ssh/authorized_keys` holds the public key of
  the 1Password SSH Key item titled "Personal" (`$OP_AUTHORIZED_KEY_ITEM`) in
  the account op uses on that machine (`$OP_ACCOUNT`), read by
  `ssh/op-agent.sh --authorized-keys` at setup time and cached in the build
  dir. No public key lives in a repo, so a downstream layer's machines,
  signed in to their own account, authorize that account's key instead.
- git signs commits and tags with that same key through the ssh-agent
  (`ssh-keygen`, git's default signer), not the desktop app's `op-ssh-sign`;
  a setup step drops that from `~/.gitconfig`. The agent must hold the key:
  after a reboot, run any ssh/git fetch in a terminal before committing.
  `user.name`/`user.email` are in `git/config`; `allowed_signers` stays with the host.
- `git/config` pages diffs through delta (installed by the NixOS config and the
  Brewfile), falling back to `less` where delta is missing.
- New machine: install `op` and `jq` (NixOS: system config; macOS:
  Brewfile, jq ships with macOS), and pi if wanted (see `pi/README.md`),
  run `./setup.sh`, then any ssh/git command
  asks for the master password (and adds the account the first time).
- ssh takes the first value per option, so host blocks go above the agent
  `Match` blocks. Check resolution with `ssh -G <host>`.

## nvim notes

- This repo doesn't install Neovim on Linux; it comes from the system
  (distro package; nixos-config pins one version for all NixOS machines, in
  modules/common/editor.nix). On macOS it's in the `Brewfile`. The
  config needs 0.12+ (`vim.pack`).
- `init.lua` loads each `lua/base/<module>.lua` in its own `pcall`, so one
  broken module doesn't take down the whole config. `plugins` stays last: it
  is the only one that needs the network.
- `nvim/nvim-pack-lock.json` pins the plugin revisions and is linked into
  `~/.config/nvim`. After `:lua vim.pack.update()`, commit it. When removing a
  plugin, also run `:lua vim.pack.del({ '<name>' })` on each machine: `vim.pack`
  writes any plugin still on disk back into the lockfile.

## Verifying changes

There are no tests. Before committing:
- `bash -n` / `zsh -n` on any changed shell files (both shells for shared ones).
- `HOME=$(mktemp -d) ./setup.sh` followed by `./setup.sh -s` gives a full run in
  a sandbox home (`--skip 'step: *'` leaves out the slow steps). Add
  `GSETTINGS_BACKEND=memory` so the terminal steps don't touch the real
  desktop settings; terminal-font checks then always say `todo`, because
  dconf reads its database from `$HOME`. To exercise the macOS route, put a
  stub `uname` that prints `Darwin` for `-s` first on `PATH`.
- Layering: make a throwaway downstream dir with a `setup.sh` that execs this
  one with `--layer` (see the integration guide), give it a few files, run
  it in the sandbox, then run this repo's `./setup.sh` again and check the
  downstream pieces are gone (`-s` shows no `stale`).
- `HOME=<sandbox> bash -ic 'echo $DOTFILES'` and the same with `zsh -ic`
  check that the shells start up.

## Status (2026-10)

Done (branch `dotfiles-overhaul`):
- Removed the Windows tooling (`environment/windows`, VS Code `.bat` copiers,
  nvim `portable_environment`, Windows branches in nvim and VS Code settings).
- Restructured into one repo of linked configs (`setup.sh`, `setup-macos.sh`,
  `lib/link.sh`); superseded by the layered build below.
- Replaced the old per-tool link scripts (`tmux/symlink_conf.sh`, and the
  config-linking half of the nvim installer).
- Shared bash+zsh shell layer. The old repo `.bashrc` aliases/functions now
  live in `shell/common/functions.sh` and `shell/os/linux.sh`.
- Claude Code and pi share global instructions in `agents/AGENTS.md`.
- Ported the machine-independent parts of the retired `~/dev/pi-harness`
  repo into `pi/` (generic extensions, `/harness` prompt, keybindings,
  `hideThinkingBlock`; pi-only instructions in `APPEND_SYSTEM.md`). Left out
  on purpose: the old router-specific pieces (models.json,
  local-models/model-autostart/second-opinion extensions, the swift-serve
  skill, `ai.sh` shell helpers). The home model server (the AI
  router on `server`) came back as `pi/extensions/home-models/`, since every
  LAN machine uses it.
  `setup.sh` relinks its old symlinks, backs up the old `extensions/` dir and
  drops its `packages` entry from pi's settings.json.
- Integrated this machine's old ~/.zshrc / ~/.zshenv: vi mode, `$` prompt,
  `~/.histfile`, NOTIFY/NO_BEEP, cargo env.
- Ported settings from another dotfiles repo: zsh history/options, completion
  menu, vi-mode key bindings, block cursor, Powerlevel10k + autosuggestions
  (submodules), `ssh-refresh` in tmux, `scratch`, `~/go/bin`, dircolors,
  Nerd Fonts + GNOME Terminal profile scripts, cheat sheet. Not ported on
  purpose: that repo's "append a source line to the distro ~/.bashrc"
  approach (this repo links its own bashrc) and its `MSPECK_TOOLING_PATH`
  (same role as `$DOTFILES`). The layered build later adopted the managed
  block in the host's rc files after all, for host-wins ordering.

Done (branch `layered-build`):
- Layered build: `lib/build.sh` + `layer.sh` replace `lib/link.sh` and the
  two per-OS manifests. Every target gathers from all layers; downstream
  repos plug in with `--layer`; host layer in `~/.config/dotfiles/host/`;
  stale pruning; `docs/integration-guide.md`.
- Shell files split into stages (`shell/bash/rc.bash`, `shell/zsh/early.zsh`,
  `rc.zsh`, `env.zsh`); `shell/init.sh` replaced by generated loaders.

Caveats / open items:
- The layered `setup.sh` has not been run against the real `$HOME` yet; it
  still has the old symlinks. The first run replaces them (shown as `LEGACY`
  by `-s`) with real files holding a managed block, per-item links and
  merged JSON. Exercised on a sandbox copy of that layout.
- Merged JSON (Claude Code, pi settings): changes an app saves to a
  key the layers set are reset by the next `./setup.sh` (`-s` shows `DIFF`;
  a backup is kept). Put lasting changes in a layer, or the host layer for
  one machine. Keys the layers don't set are left alone.
- Blocks with copied content (`agents/AGENTS.md`) and generated files need
  `./setup.sh` after an edit; `-s` shows `DIFF` until then. Linked and
  include-based targets are live.
- Don't put machine-specific config (hardware, local services) in this
  repo; it targets several machines. Exception: the LAN-wide home model
  server in `pi/extensions/home-models/` and its search and code-search MCP servers in
  `pi/mcp.json` (keys read from 1Password, vault `homelab`, by the `pi` shell function).
- `agents/AGENTS.md` is a starter. Grow it with real preferences.
- The macOS path has only been exercised with a stubbed `uname`, never on a
  real Mac.
- Candidates to add later: more git config (global gitignore, aliases), other terminal
  configs, `.editorconfig`, rustfmt/ruff/prettier configs under
  `lang/`, a package bootstrap (apt list).

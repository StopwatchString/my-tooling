# layer.sh — the targets this repo declares, sourced by lib/build.sh with
# $LAYER set to this repo. Every target gathers its path from every layer in
# the stack (this repo, downstream layers, the host layer), so the paths used
# here are the conventions downstream layers fill in. Documented for them in
# docs/integration-guide.md; keep the two in sync.
#
# Runs under `set -euo pipefail` and bash 3.2: use `if`, not `cond && cmd`,
# for anything that can be false as the last command.

if is_macos; then
  VSCODE_USER="$HOME/Library/Application Support/Code/User"
  CLANGD_CONFIG="$HOME/Library/Preferences/clangd/config.yaml"
else
  VSCODE_USER="$CONFIG_HOME/Code/User"
  CLANGD_CONFIG="$CONFIG_HOME/clangd/config.yaml"
fi
PI_DIR="${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}"
NOTE="Managed by $DOTFILES/setup.sh from the layers; edit those, not this block."

# ------------------------------------------------------------ requirements ---
# First, so a missing one is reported before whatever breaks without it.
need jq "loading SSH keys from 1Password and merging JSON settings"

# ---------------------------------------------------------------- shells ---
# The host's ~/.bashrc, ~/.zshrc and ~/.zshenv keep a managed block at the
# top that sources a generated loader; the host's own lines below it win.
# The loader runs each stage below for every layer before the next stage, with
# $DOTFILES_LAYER set to the layer being sourced.

# render_shell rc|env <stage>...: a loader. A stage is a path under shell/;
# `os` means shell/os/$DOTFILES_OS.sh and `local` the legacy, untracked
# ~/.config/shell/local.sh. rc loaders first set $DOTFILES (this repo),
# $DOTFILES_LAYERS (all layers, ':'-joined) and $DOTFILES_OS, and load
# lib/os.sh (has_cmd, is_linux, is_macos).
render_shell() {
  local kind="$1" stage l path
  shift
  if [[ $kind == rc ]]; then
    echo "DOTFILES=$(shq "$DOTFILES")"
    echo "DOTFILES_LAYERS=$(shq "$(layers_joined)")"
    echo "export DOTFILES DOTFILES_LAYERS"
    echo ". $(shq "$DOTFILES/lib/os.sh")"
    echo 'DOTFILES_OS="$(dotfiles_os)"; export DOTFILES_OS'
  fi
  for stage in "$@"; do
    if [[ $stage == local ]]; then
      echo '# legacy per-machine overrides (prefer the host layer or your own rc)'
      echo '[ -f "${XDG_CONFIG_HOME:-$HOME/.config}/shell/local.sh" ] && . "${XDG_CONFIG_HOME:-$HOME/.config}/shell/local.sh"'
      continue
    fi
    echo "# shell/$stage"
    for l in "${LAYERS[@]}"; do
      if [[ $stage == os ]]; then
        path="$(shq "$l/shell/os/")\"\$DOTFILES_OS\".sh"
      else
        path="$(shq "$l/shell/$stage")"
      fi
      echo "DOTFILES_LAYER=$(shq "$l"); [ -f $path ] && . $path"
    done
  done
  echo 'unset DOTFILES_LAYER'
}

generate "$BUILD/bashrc" render_shell rc \
  os common/env.sh common/aliases.sh common/functions.sh local bash/rc.bash
generate "$BUILD/zshrc" render_shell rc \
  zsh/early.zsh os common/env.sh common/aliases.sh common/functions.sh local zsh/rc.zsh
generate "$BUILD/zshenv" render_shell env zsh/env.zsh

block "$HOME/.bashrc" top hash render_lines "# $NOTE" \
  "case \$- in *i*) [ -f $(shq "$BUILD/bashrc") ] && . $(shq "$BUILD/bashrc") ;; esac"
block "$HOME/.zshrc" top hash render_lines "# $NOTE" \
  "[ -f $(shq "$BUILD/zshrc") ] && . $(shq "$BUILD/zshrc")"
block "$HOME/.zshenv" top hash render_lines "# $NOTE" \
  "[ -f $(shq "$BUILD/zshenv") ] && . $(shq "$BUILD/zshenv")"
# Login bash (macOS Terminal, ssh) reads only this; it doesn't source
# ~/.profile on purpose, everything that would set up lives in the layers.
block "$HOME/.bash_profile" top hash render_lines "# $NOTE" \
  '[ -f "$HOME/.bashrc" ] && . "$HOME/.bashrc"'

# ------------------------------------------------------ terminal / editors ---
# tmux: every layer's tmux/tmux.conf, in order; host lines below win.
render_tmux() { render_lines "# $NOTE"; render_each 'source-file -q "%s"' tmux/tmux.conf; }
block "$HOME/.tmux.conf" top hash render_tmux

# nvim: lib/nvim-layers.lua puts every layer's nvim/ on the runtimepath and
# runs its init.lua; the host's ~/.config/nvim/init.lua continues below.
render_nvim() {
  local l list=""
  for l in "${LAYERS[@]}"; do list="$list[==[$l/nvim]==], "; done
  echo "-- $NOTE"
  echo "dofile([==[$DOTFILES/lib/nvim-layers.lua]==])({ ${list%, } })"
}
block "$CONFIG_HOME/nvim/init.lua" top lua render_nvim
shadow_check nvim/lua
# Plugin revisions. A link, so vim.pack's updates land in the repo.
link nvim/nvim-pack-lock.json "$CONFIG_HOME/nvim/nvim-pack-lock.json"

# Ghostty and Zed: symlinks to the highest layer's file, so edits on either
# side are live in the repo. Zed writes through the link when it saves.
link ghostty/config "$CONFIG_HOME/ghostty/config"

# VS Code writes through the links too, so its own saves land in the repo.
link vscode/settings.json    "$VSCODE_USER/settings.json"
link vscode/keybindings.json "$VSCODE_USER/keybindings.json"

# Zed keeps its config in ~/.config/zed on macOS too.
link zed/settings.json "$CONFIG_HOME/zed/settings.json"
link zed/keymap.json   "$CONFIG_HOME/zed/keymap.json"

# ------------------------------------------------------------------- ssh ---
# ssh takes the FIRST value it finds, so the block goes at the bottom of the
# host's ~/.ssh/config and includes the highest layer first. Host lines go
# above the block.
render_ssh() {
  render_lines "# $NOTE" "# ssh uses the first value it finds: put host lines ABOVE this block." 'Match all'
  render_each 'Include "%s"' ssh/config reverse
}
block "$HOME/.ssh/config" bottom hash render_ssh
# Run by a Match exec in ssh/config before every connection.
link ssh/op-agent.sh "$HOME/.ssh/op-agent.sh"

# Linux desktops: at login, a terminal window asks for the 1Password master
# password if the agent has no keys, so agents without a terminal can sign
# commits from the start. Generated for the absolute path: Exec doesn't
# expand ~ or $HOME. Headless machines never run autostart entries.
render_op_login() {
  render_lines '[Desktop Entry]' 'Type=Application' 'Name=1Password SSH keys' \
    "Exec=$HOME/.ssh/op-agent-login.sh" 'NoDisplay=true' 'X-KDE-autostart-phase=2'
}
if is_linux; then
  link ssh/op-agent-login.sh "$HOME/.ssh/op-agent-login.sh"
  generate "$CONFIG_HOME/autostart/op-agent-login.desktop" render_op_login
fi

# The public key every machine accepts comes from 1Password, never a repo:
# the SSH Key item titled $OP_AUTHORIZED_KEY_ITEM (default "Personal") in the
# account op uses ($OP_ACCOUNT, else op's default). A machine signed in to
# another account (a downstream layer's) gets that account's key. Only an
# install run asks for the master password; otherwise, or when op can't
# answer, the last key fetched (cached in the build dir) is used.
render_authorized_keys() {
  local cache="$BUILD/authorized_keys" script="" key="" l
  local flags=--no-prompt
  for l in "${LAYERS[@]}"; do
    if [[ -f $l/ssh/op-agent.sh ]]; then script="$l/ssh/op-agent.sh"; fi
  done
  if [[ $MODE == install ]]; then flags=""; fi
  if [[ -n $script ]] && key="$(sh "$script" --authorized-keys $flags)"; then
    if [[ $MODE == install ]]; then
      mkdir -p "$BUILD"
      printf '%s\n' "$key" > "$cache"
    fi
  elif [[ -f $cache ]]; then
    key="$(cat "$cache")"
  else
    say WARN "$HOME/.ssh/authorized_keys: no key from 1Password yet (needs op and a sign-in)" >&2
  fi
  render_lines "# $NOTE" \
    "# 1Password SSH Key \"${OP_AUTHORIZED_KEY_ITEM:-Personal}\"; this machine's own keys go below."
  if [[ -n $key ]]; then printf '%s\n' "$key"; fi
}
block "$HOME/.ssh/authorized_keys" top hash render_authorized_keys

# ------------------------------------------------------------------- git ---
# Every layer's git/config, included in order; host lines below win. Commits
# are signed with the 1Password key cached by authorized_keys above (so keep
# this after it), through the ssh-agent. Until there is a key, signing stays
# off, since git would refuse to commit.
render_git() {
  local cache="$BUILD/authorized_keys"
  if [[ -s $cache ]]; then
    render_lines '[user]' "	signingkey = \"key::$(head -n 1 "$cache")\"" \
      '[commit]' '	gpgsign = true' '[tag]' '	gpgsign = true'
  fi
  render_lines '[include]'
  render_each '	path = "%s"' git/config
}
generate "$BUILD/gitconfig" render_git
# Only an include in ~/.gitconfig: with a [user] section in the block, `git config --global
# user.name` would write into it, and the next run would drop the name.
render_git_include() {
  render_lines "# $NOTE" '[include]' "	path = \"$BUILD/gitconfig\""
}
block "$HOME/.gitconfig" top hash render_git_include

# The 1Password app's "configure git signing" button writes its own signer to
# ~/.gitconfig, which would win over the block and needs the app's SSH agent.
base_git_signer_ok() {
  ! git config --global --get-all gpg.ssh.program | grep -q 'op-ssh-sign'
}
base_git_signer_unset() {
  git config --global --unset-all gpg.ssh.program 'op-ssh-sign'
}
if has_cmd git; then
  step "git signing without the 1Password app" base_git_signer_ok base_git_signer_unset
fi

# ------------------------------------------------------- language tooling ---
link lang/clang/.clang-format "$HOME/.clang-format"
# clangd applies the fragments of a multi-document file in order.
generate "$CLANGD_CONFIG" render_concat lang/clangd/config.yaml '# --- %s' '---'

# --------------------------------------------------------- coding agents ---
# One instructions file for Claude Code and pi, copied in layer order.
block "$HOME/.claude/CLAUDE.md" top html render_concat agents/AGENTS.md '<!-- from %s -->'
block "$PI_DIR/AGENTS.md"       top html render_concat agents/AGENTS.md '<!-- from %s -->'
json claude/settings.json "$HOME/.claude/settings.json"
link claude/statusline.sh "$HOME/.claude/statusline.sh"

# Skills (ai/skills/<name>/SKILL.md), linked one by one for both harnesses.
link_each ai/skills "$HOME/.agents/skills"
link_each ai/skills "$HOME/.claude/skills"

# pi (see pi/README.md). The filter drops the package entry of the retired
# ~/dev/pi-harness repo.
json pi/mcp.json         "$PI_DIR/mcp.json"
json pi/settings.json    "$PI_DIR/settings.json" \
  'if .packages then .packages |= map(select(tostring | test("pi-harness") | not))
     | if .packages == [] then del(.packages) else . end else . end'
for _d in extensions skills themes; do
  link_each "pi/$_d" "$PI_DIR/$_d"
done
unset _d

# -------------------------------------------------------------- not files ---
# A submodule line starting with '-' isn't checked out yet.
base_submodules_ok() {
  local s
  s="$(git -C "$DOTFILES" submodule status)" || return 1
  [[ $s != -* && $s != *$'\n-'* ]]
}
base_submodules_init() { git -C "$DOTFILES" submodule update --init --depth 1; }
base_fonts_ok()        { "$DOTFILES/scripts/install-fonts.sh" --check; }
base_fonts_install()   { "$DOTFILES/scripts/install-fonts.sh"; }
base_gterm_ok()        { "$DOTFILES/scripts/gnome-terminal-profile.sh" check; }
base_gterm_load()      { "$DOTFILES/scripts/gnome-terminal-profile.sh" load; }

base_clice_ok()        { "$DOTFILES/scripts/install-clice.sh" --check; }
base_clice_install()   { "$DOTFILES/scripts/install-clice.sh"; }
base_jai_ok()          { "$DOTFILES/scripts/install-jai-grammar.sh" --check; }
base_jai_install()     { "$DOTFILES/scripts/install-jai-grammar.sh"; }
base_vscode_ext()      {
  local l files
  files=()
  for l in "${LAYERS[@]}"; do
    if [[ -f $l/vscode/extensions.txt ]]; then files+=("$l/vscode/extensions.txt"); fi
  done
  "$DOTFILES/scripts/install-vscode-extensions.sh" "$@" "${files[@]}"
}
base_vscode_ext_ok()   { base_vscode_ext --check; }
base_jails_ok()        { "$DOTFILES/scripts/install-jails.sh" --check; }
base_jails_install()   { "$DOTFILES/scripts/install-jails.sh"; }

step "git submodules"        base_submodules_ok base_submodules_init
# On NixOS the system configuration installs these (nixos-config: gui/fonts.nix,
# common/clice.nix, common/nvim-parsers.nix), and the downloaded binaries wouldn't run.
if ! is_nixos; then
  step "fonts + terminal font" base_fonts_ok    base_fonts_install
  step "clice (C/C++ LSP)"     base_clice_ok    base_clice_install
fi
step "Jai grammar (nvim + Zed)" base_jai_ok     base_jai_install
step "Jails (Jai LSP)"       base_jails_ok      base_jails_install
step "VS Code extensions"    base_vscode_ext_ok base_vscode_ext
# Homebrew: install what any layer's Brewfile lists and is missing. Never
# upgrades or removes. Skipped until Homebrew itself is installed.
BREW=""
for _b in "$(command -v brew || true)" /opt/homebrew/bin/brew /usr/local/bin/brew; do
  if [[ -n $_b && -x $_b ]]; then BREW="$_b"; break; fi
done
unset _b
base_brew_each() {
  local l
  for l in "${LAYERS[@]}"; do
    if [[ -f $l/Brewfile ]]; then
      "$BREW" bundle "$@" --no-upgrade --file "$l/Brewfile" || return 1
    fi
  done
}
base_brew_ok()      { base_brew_each check; }
base_brew_install() { base_brew_each install; }
if is_macos && [[ -n $BREW ]]; then
  step "Homebrew packages"   base_brew_ok       base_brew_install
fi

if is_linux; then
  step "GNOME Terminal profile" base_gterm_ok  base_gterm_load
fi

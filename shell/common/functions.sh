# Functions shared by bash and zsh.

# Symlink a file into /usr/local/bin.
symlink-binary() {
  if [ $# -ne 1 ]; then
    echo "usage: symlink-binary <file>" >&2
    return 1
  fi
  local src
  src="$(realpath "$1")" || return 1
  if [ ! -f "$src" ]; then
    echo "not a file: $src" >&2
    return 1
  fi
  sudo ln -s "$src" "/usr/local/bin/$(basename "$src")"
}

# Find and (optionally) remove dangling symlinks in /usr/local/bin.
prune-binaries() {
  local dir=/usr/local/bin
  local dead
  dead="$(find "$dir" -maxdepth 1 -type l ! -exec test -e {} \; -print)"
  if [ -z "$dead" ]; then
    echo "no dead symlinks in $dir"
    return 0
  fi
  echo "dead symlinks:"
  echo "$dead"
  printf "remove these? [y/N] "
  read -r reply
  case "$reply" in
    [yY]*) sudo find "$dir" -maxdepth 1 -type l ! -exec test -e {} \; -exec rm -- {} \; -print ;;
    *) echo "aborted" ;;
  esac
}

# 1Password CLI on its own, not through the desktop app (that integration is
# off in env.sh; see op-desktop below). A session is a token in
# OP_SESSION_<account> that expires after 30 idle minutes, so nothing can
# carry it over a reboot. When there's no live session and a terminal is at
# hand, this asks for the master password (first time on a machine op offers
# to add the account), then keeps the token in $XDG_RUNTIME_DIR (this user
# only, cleared at logout/reboot) so other shells and tmux panes reuse it.
# Without a terminal it just runs op.
_op_session_file="${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}/op-session.$(id -u)"
if has_cmd op; then
  op() {
    case "${1:-}" in
      signin|account|update|completion|help|--help|-h|--version|-v|"")
        command op "$@"; return ;;
      signout)
        command op "$@"
        local rc=$? v
        rm -f "$_op_session_file"
        # Also drop the SSH keys ssh/op-agent.sh loaded from 1Password.
        SSH_AUTH_SOCK="$HOME/.ssh/agent.sock" ssh-add -D >/dev/null 2>&1
        for v in $(env | sed -n 's/^\(OP_SESSION_[A-Za-z0-9_]*\)=.*/\1/p'); do
          unset "$v"
        done
        return $rc ;;
    esac
    [ -n "${OP_DESKTOP:-}" ] && { command op "$@"; return; }
    [ -f "$_op_session_file" ] && . "$_op_session_file"
    if ! command op whoami >/dev/null 2>&1 && { true </dev/tty; } 2>/dev/null; then
      local session
      if session="$(command op signin </dev/tty 2>/dev/tty)"; then
        (umask 077 && printf '%s\n' "$session" >"$_op_session_file")
        eval "$session"
      fi
    fi
    command op "$@"
  }
fi

# op-desktop on|off|status: in this shell, let op and ssh go through the
# 1Password desktop app (its CLI integration and SSH agent, which must be
# switched on in the app's settings), or back to the CLI-only default.
op-desktop() {
  case "${1:-status}" in
    on) export OP_DESKTOP=1 OP_BIOMETRIC_UNLOCK_ENABLED=true ;;
    off) unset OP_DESKTOP; export OP_BIOMETRIC_UNLOCK_ENABLED=false ;;
    status) ;;
    *) echo "usage: op-desktop on|off|status" >&2; return 2 ;;
  esac
  if [ -n "${OP_DESKTOP:-}" ]; then
    echo "op and ssh: 1Password desktop app"
  else
    echo "op and ssh: op CLI (master password)"
  fi
}

# pi with its home-server keys pulled from 1Password (vault homelab) into the
# env for that run only: HOME_AI_KEY (model router, pi/extensions/home-models.ts),
# HOME_SEARCH_KEY and HOME_CODE_KEY (web and code search, pi/mcp.json). One
# `op inject` reads all three; any already set in the env is kept. Skipped when
# `op` isn't installed. The op wrapper above asks for the master password if
# there's no session.
pi() {
  if has_cmd op && { [ -z "${HOME_AI_KEY:-}" ] || [ -z "${HOME_SEARCH_KEY:-}" ] || [ -z "${HOME_CODE_KEY:-}" ]; }; then
    local keys
    if keys="$(printf '%s\n' \
      'ai={{ op://homelab/ai-router/pi }}' \
      'search={{ op://homelab/search/MCP_HTTP_AUTH_TOKEN }}' \
      'code={{ op://homelab/sourcebot/pi_api_key }}' | op inject 2>/dev/null)"; then
      HOME_AI_KEY="${HOME_AI_KEY:-$(printf '%s\n' "$keys" | sed -n 's/^ai=//p')}" \
      HOME_SEARCH_KEY="${HOME_SEARCH_KEY:-$(printf '%s\n' "$keys" | sed -n 's/^search=//p')}" \
      HOME_CODE_KEY="${HOME_CODE_KEY:-$(printf '%s\n' "$keys" | sed -n 's/^code=//p')}" \
        command pi "$@"
      return
    fi
    echo "pi: couldn't read the home server keys from 1Password (vault homelab); home models and search will fail" >&2
  fi
  command pi "$@"
}

# Switch what the home model server (socrates, ~/serve/ai) has loaded, from any
# machine: runs its `ai` CLI over ssh (locally on socrates itself). Modes:
#   swift    swift on both GPUs (the default, as at boot)
#   mixed    swift on GPU 0, megacapybara-agentic (12 agents) on GPU 1
#   agents   megacapybara-agentic on both GPUs (24 agents)
#   status   what is loaded (also with no mode)
# Override the host with AI_HOST (an ssh alias) in ~/.config/shell/local.sh.
ai-mode() {
  local host="${AI_HOST:-socrates}" cmd
  case "${1:-status}" in
    swift) cmd="start" ;;
    mixed) cmd="use swift@0 megacapybara-agentic@1" ;;
    agents) cmd="use megacapybara-agentic megacapybara-agentic" ;;
    status) cmd="status" ;;
    *)
      echo "usage: ai-mode [swift|mixed|agents|status]" >&2
      return 1
      ;;
  esac
  if [ "$(hostname -s)" = "$host" ]; then
    eval "\"\$HOME/.local/bin/ai\" $cmd"
  else
    ssh "$host" "~/.local/bin/ai $cmd"
  fi
}

# Inside tmux, take SSH_AUTH_SOCK / SSH_CONNECTION from the session, which tmux
# updates from whichever client attached last (local or over ssh). Run before
# every prompt in tmux by bashrc/zshrc, so agent forwarding keeps working
# after reattaching from another machine.
ssh-refresh() {
  [ -n "${TMUX:-}" ] || return 0
  eval "$(tmux show-environment -s SSH_AUTH_SOCK 2>/dev/null)"
  eval "$(tmux show-environment -s SSH_CONNECTION 2>/dev/null)"
}

# Attach to the tmux session "scratch", creating it if needed. Inside tmux,
# switch to it instead of nesting.
scratch() {
  if [ -n "${TMUX:-}" ]; then
    tmux has-session -t =scratch 2>/dev/null || tmux new-session -d -s scratch
    tmux switch-client -t =scratch
  else
    tmux new-session -A -s scratch
  fi
}

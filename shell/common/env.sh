# Environment shared by bash and zsh.

# path_prepend DIR: put DIR at the front of PATH if it exists and isn't already there.
path_prepend() {
  [ -d "$1" ] || return 0
  case ":$PATH:" in
    *":$1:"*) ;;
    *) PATH="$1:$PATH" ;;
  esac
}

path_prepend "$HOME/go/bin"
# Jails finds the Jai compiler (jai-macos / jai-linux) through PATH.
path_prepend "$HOME/dev/jai/bin"
path_prepend "$HOME/.local/bin"
export PATH

# Rust toolchain (rustup). Also in zsh/zshenv for non-interactive zsh.
[ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"

if has_cmd nvim; then
  export EDITOR=nvim VISUAL=nvim
fi

export DEV="$HOME/dev"

# 1Password CLI signs in by itself (master password, see the op wrapper in
# functions.sh), not through the desktop app, even while the app runs.
# `op-desktop on` switches a shell over to the app.
export OP_BIOMETRIC_UNLOCK_ENABLED=false

# ssh-add and friends talk to the agent ssh/op-agent.sh keeps stocked from
# 1Password (ssh itself finds it through ssh/config), except over ssh with a
# forwarded agent.
if [ -z "${SSH_CONNECTION:-}" ] || [ -z "${SSH_AUTH_SOCK:-}" ]; then
  export SSH_AUTH_SOCK="$HOME/.ssh/agent.sock"
fi

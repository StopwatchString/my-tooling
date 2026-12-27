#!/bin/sh
# Load the SSH keys from 1Password once at desktop login (Linux).
#
# op-agent-login.sh
#   Run by ~/.config/autostart/op-agent-login.desktop when a graphical
#   session starts. Keys already in the agent on ~/.ssh/agent.sock: does
#   nothing. Otherwise opens a terminal window that runs op-agent.sh, which
#   asks for the 1Password master password and loads the keys, so agents
#   without a terminal (Claude Code, an editor) can sign and push from the
#   start. Close the window to skip; ssh asks again on the next connection.
#
# op-agent-login.sh --in-terminal
#   What that window runs: op-agent.sh, then a retry prompt if no key came.
#
# Linked to ~/.ssh/op-agent-login.sh by setup.sh.

set -u

SSH_AUTH_SOCK="$HOME/.ssh/agent.sock"
export SSH_AUTH_SOCK
agent="$HOME/.ssh/op-agent.sh"

has_keys() { ssh-add -l >/dev/null 2>&1; }

case "${1:-}" in
  -h|--help) sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
  --in-terminal)
    while :; do
      sh "$agent"
      if has_keys; then
        echo "SSH keys loaded. This window closes in 2 seconds."
        sleep 2
        exit 0
      fi
      printf 'No SSH keys loaded. Press Enter to try again, or close this window to skip. '
      read -r _ || exit 1
    done ;;
  '') ;;
  *) echo "usage: $0 [--in-terminal] [-h]" >&2; exit 2 ;;
esac

has_keys && exit 0
self="$(command -v "$0" 2>/dev/null || echo "$0")"
title="1Password: SSH keys"
if command -v ghostty >/dev/null 2>&1; then
  exec ghostty --title="$title" -e "$self" --in-terminal
elif command -v konsole >/dev/null 2>&1; then
  exec konsole -p tabtitle="$title" -e "$self" --in-terminal
elif command -v x-terminal-emulator >/dev/null 2>&1; then
  exec x-terminal-emulator -e "$self" --in-terminal
fi
echo "op-agent-login.sh: no terminal found (ghostty, konsole, x-terminal-emulator)" >&2
exit 1

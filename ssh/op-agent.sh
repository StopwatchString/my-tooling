#!/bin/sh
# Keep a plain ssh-agent on ~/.ssh/agent.sock stocked with the SSH keys from
# 1Password, via the op CLI rather than the desktop app. ssh/config runs this
# before every local ssh connection (git included) and points IdentityAgent at
# the socket when it exits 0.
#
# - No agent on the socket (first use, after a reboot): start one.
# - Agent has no keys and a terminal is at hand: sign in to op (master
#   password, the same cached session as the op shell wrapper in
#   shell/common/functions.sh), then load every "SSH Key" item. They stay
#   loaded until reboot, `ssh-add -D` or `op signout`.
# - No terminal (an editor's background fetch): load nothing, ask nothing.
#
# Linked to ~/.ssh/op-agent.sh by setup.sh. Run it by hand to load the keys.

set -u

case "${1:-}" in
  -h|--help)
    sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'
    exit 0 ;;
  "") ;;
  *) echo "usage: $0 [-h]" >&2; exit 2 ;;
esac

sock="$HOME/.ssh/agent.sock"
SSH_AUTH_SOCK="$sock"
export SSH_AUTH_SOCK

ssh-add -l >/dev/null 2>&1
case $? in
  0) exit 0 ;;   # keys loaded
  1) ;;          # agent up, no keys
  *)             # no agent (or a stale socket from before a reboot)
    rm -f "$sock"
    ssh-agent -a "$sock" >/dev/null || exit 1 ;;
esac

# Below here only with a terminal; ssh still uses the (empty) agent.
command -v op >/dev/null 2>&1 || exit 0
{ true </dev/tty; } 2>/dev/null || exit 0
exec 3>/dev/tty

# Same session file as the op wrapper in shell/common/functions.sh.
OP_BIOMETRIC_UNLOCK_ENABLED=false
export OP_BIOMETRIC_UNLOCK_ENABLED
session_file="${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}/op-session.$(id -u)"
[ -f "$session_file" ] && . "$session_file"
if ! op whoami >/dev/null 2>&1; then
  echo "ssh: signing in to 1Password to load your SSH keys" >&3
  session="$(op signin </dev/tty 2>&3)" || exit 0
  (umask 077 && printf '%s\n' "$session" >"$session_file")
  eval "$session"
fi

# One reference per line ("private key" has a space in it).
op item list --categories "SSH Key" --format json 2>&3 \
  | jq -r '.[] | "op://\(.vault.id)/\(.id)/private key?ssh-format=openssh"' \
  | {
    n=0
    while IFS= read -r ref; do
      op read "$ref" </dev/null 2>&3 | ssh-add -q - 2>&3 && n=$((n + 1))
    done
    echo "ssh: loaded $n key(s) from 1Password" >&3
  }
exit 0

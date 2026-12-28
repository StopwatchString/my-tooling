#!/bin/sh
# SSH keys from 1Password via the op CLI rather than the desktop app.
#
# op-agent.sh
#   Keep a plain ssh-agent on ~/.ssh/agent.sock stocked with every "SSH Key"
#   item. ssh/config runs this before each connection (git included) and
#   points IdentityAgent at the socket when it exits 0.
#   - No agent on the socket (first use, after a reboot): start one.
#   - Agent has no keys and a terminal is at hand: sign in to op (master
#     password, the same cached session as the op shell wrapper in
#     shell/common/functions.sh) and load the keys. They stay loaded until
#     reboot, `ssh-add -D` or `op signout`.
#   - No terminal (an editor's background fetch): load nothing, ask nothing.
#
# op-agent.sh --authorized-keys [--no-prompt]
#   Print the public key of the SSH Key item titled $OP_AUTHORIZED_KEY_ITEM
#   (default "Personal") in the account op uses ($OP_ACCOUNT, else op's
#   default), for setup.sh's block in ~/.ssh/authorized_keys. Signs in on
#   the terminal unless --no-prompt. Exits 1 if it can't get one.
#
# Linked to ~/.ssh/op-agent.sh by setup.sh. Run it by hand to load the keys.

set -u

mode=agent prompt=1
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) sed -n '2,21p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    --authorized-keys) mode=pubkeys ;;
    --no-prompt) prompt=0 ;;
    *) echo "usage: $0 [--authorized-keys [--no-prompt]] [-h]" >&2; exit 2 ;;
  esac
  shift
done

# op_ready <why>: true once op has a live session. Reuses the session file
# the op wrapper in shell/common/functions.sh keeps; signs in on the terminal
# (saying <why>) if allowed and there's no live session.
op_ready() {
  command -v op >/dev/null 2>&1 || return 1
  # Before any sign-in: without jq the password would be asked for nothing.
  command -v jq >/dev/null 2>&1 || {
    echo "op-agent.sh: jq is not installed; can't load SSH keys from 1Password" >&2
    return 1
  }
  OP_BIOMETRIC_UNLOCK_ENABLED=false
  export OP_BIOMETRIC_UNLOCK_ENABLED
  session_file="${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}/op-session.$(id -u)"
  # Not `op whoami`: it still says yes after the session has expired.
  op vault list </dev/null >/dev/null 2>&1 && return 0
  [ -f "$session_file" ] && . "$session_file"
  op vault list </dev/null >/dev/null 2>&1 && return 0
  [ "$prompt" = 1 ] || return 1
  { true </dev/tty; } 2>/dev/null || return 1
  echo "$1" >/dev/tty
  session="$(op signin </dev/tty 2>/dev/tty)" || return 1
  eval "$session"
  if ! op vault list </dev/null >/dev/null 2>/dev/tty; then
    echo "1Password sign-in didn't take; try again, or run op signin" >/dev/tty
    return 1
  fi
  (umask 077 && printf '%s\n' "$session" >"$session_file")
}

if [ "$mode" = pubkeys ]; then
  op_ready "setup: signing in to 1Password for your authorized SSH key" || exit 1
  ref="$(op item list --categories "SSH Key" --format json \
    | jq -r --arg t "${OP_AUTHORIZED_KEY_ITEM:-Personal}" \
      'map(select(.title == $t)) | .[0] // empty | "op://\(.vault.id)/\(.id)/public key"')"
  [ -n "$ref" ] || exit 1
  key="$(op read "$ref")" && [ -n "$key" ] || exit 1
  printf '%s\n' "$key"
  exit 0
fi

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
op_ready "ssh: signing in to 1Password to load your SSH keys" || exit 0
exec 3>/dev/tty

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

# The same sign-in also gets pi's keys for the home server, so that pi works
# without a session later. No such vault on this machine's account: fine.
here="$(dirname "$(readlink -f "$0" 2>/dev/null || echo "$0")")"
"$here/../shell/common/home-keys.sh" --load 2>/dev/null \
  && echo "pi: got the home server keys from 1Password" >&3
exit 0

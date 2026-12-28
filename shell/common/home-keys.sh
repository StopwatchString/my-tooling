#!/bin/sh
# The home server's client keys (models, web search, code search) for pi,
# read from 1Password once and then kept in memory until the next reboot.
#
# home-keys.sh            Print them as "name=key" lines. From the file below,
#                         else from 1Password if op has a live session.
#                         Exits 1 if it can't get them. Never asks anything.
# home-keys.sh --load     The same without printing, for ssh/op-agent.sh.
# home-keys.sh --refresh  Read them from 1Password again (a key was changed).
# home-keys.sh --forget   Delete the file.
#
# The file is $XDG_RUNTIME_DIR/home-keys.<uid>: memory only, readable by this
# user only, gone at logout or reboot. Without XDG_RUNTIME_DIR (macOS) nothing
# is kept and every run asks 1Password. These keys only open the home server's
# services, unlike an op session, which opens every vault.

set -u

case "${1:-}" in
  ''|--load|--refresh|--forget) ;;
  *) sed -n '2,17p' "$0" | sed 's/^# \{0,1\}//'; [ "$1" = -h ] || [ "$1" = --help ]; exit ;;
esac

file=
[ -n "${XDG_RUNTIME_DIR:-}" ] && file="$XDG_RUNTIME_DIR/home-keys.$(id -u)"
case "${1:-}" in --refresh|--forget) [ -n "$file" ] && rm -f "$file" ;; esac
[ "${1:-}" = --forget ] && exit 0

if [ -n "$file" ] && [ -s "$file" ]; then
  keys="$(cat "$file")"
else
  command -v op >/dev/null 2>&1 || exit 1
  keys="$(printf '%s\n' \
    'ai={{ op://homelab/ai-router/pi }}' \
    'search={{ op://homelab/search/MCP_HTTP_AUTH_TOKEN }}' \
    'code={{ op://homelab/sourcebot/pi_api_key }}' | op inject 2>/dev/null)" || exit 1
  [ -n "$keys" ] || exit 1
  if [ -n "$file" ]; then
    (umask 077 && printf '%s\n' "$keys" >"$file.$$" && mv "$file.$$" "$file")
  fi
fi
[ -n "${1:-}" ] || printf '%s\n' "$keys"

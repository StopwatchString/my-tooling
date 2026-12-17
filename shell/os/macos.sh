# macOS-only shell setup (bash and zsh).

# Homebrew: Apple Silicon installs to /opt/homebrew, Intel to /usr/local.
for _brew in /opt/homebrew/bin/brew /usr/local/bin/brew; do
  if [ -x "$_brew" ]; then
    eval "$("$_brew" shellenv)"
    break
  fi
done
unset _brew

export CLICOLOR=1
alias ls='ls -l'
alias grep='grep --color=auto'

has_cmd brew && alias update='brew update && brew upgrade && brew cleanup'
has_cmd determinate-nixd && alias update-nix='sudo determinate-nixd upgrade'

# Zed with its model-provider keys in its environment for this launch only,
# never stored. Zed reads an OpenAI-compatible provider's key from
# <ID>_API_KEY (ids in zed/settings.json: local, home) and won't call a
# provider without one, even one that checks no key: the local llama-server
# gets a placeholder, the home server's key comes from 1Password like pi's
# (HOME_AI_KEY, else HOME_AI_KEY_REF, else op://Personal/home-ai-server/credential).
# `open --env` needs NAME=VALUE (a bare NAME sets it empty), so the key is in
# open's argv for the moment it runs; Zed's env is readable by this user anyway.
# Only a launch passes the keys: with Zed already running, quit it first.
zed() {
  if [ -x /Applications/Zed.app/Contents/MacOS/zed ] \
    && ! pgrep -qf '^/Applications/Zed.app/Contents/MacOS/zed$'; then
    local key="${HOME_AI_KEY:-}"
    if [ -z "$key" ] && has_cmd op; then
      key="$(op read "${HOME_AI_KEY_REF:-op://Personal/home-ai-server/credential}" </dev/null 2>/dev/null)" \
        || echo "zed: couldn't read the home-ai-server key from 1Password; home models will fail" >&2
    fi
    open -a Zed --env LOCAL_API_KEY=none --env "HOME_API_KEY=$key" || return
    # Hand any paths/flags to the CLI once the app is up.
    [ $# -eq 0 ] && return
    local i=0
    while [ $i -lt 50 ] && ! pgrep -qf '^/Applications/Zed.app/Contents/MacOS/zed$'; do
      sleep 0.1; i=$((i + 1))
    done
  fi
  command zed "$@"
}

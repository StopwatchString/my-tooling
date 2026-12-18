#!/usr/bin/env bash
# dev-setup.sh — type-checking support for pi/extensions. Not needed to run pi.
#   - links .pi-sdk to the installed pi release's node_modules (types + docs)
#   - installs typescript/@types/node into node_modules on first run
set -euo pipefail

usage() {
  cat <<EOF
Usage: $(basename "$0") [-h|--help]

Prepare pi/ for type-checking its extensions (\`npm run check\` runs this
first). Not needed to run pi; ../setup.sh does the actual wiring.

  - links pi/.pi-sdk to the installed pi release's node_modules
    (\${PI_CODING_AGENT_DIR:-~/.pi/agent}/install/releases/<version>), or
    for a Homebrew pi makes it a directory of links with the same layout
  - runs npm install (typescript, @types/node) if pi/node_modules is missing

Safe to re-run; re-run after upgrading pi to repoint .pi-sdk.
EOF
}

case "${1:-}" in
  "")        ;;
  -h|--help) usage; exit 0 ;;
  *)         usage >&2; exit 2 ;;
esac

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AGENT_DIR="${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}"

SDK="$HERE/.pi-sdk"

# link_nested PACKAGE_DIR: npm's global layout (Homebrew) keeps pi's
# dependencies inside its own package. Rebuild the side-by-side layout of
# pi's installer out of links, so tsconfig.json and the docs paths fit both.
link_nested() {
  local pkg="$1" dep
  mkdir -p "$SDK/@earendil-works"
  for dep in "$pkg"/node_modules/* "$pkg"/node_modules/@earendil-works/*; do
    case "${dep#"$pkg"/node_modules/}" in
      @earendil-works) ;;
      @earendil-works/*) ln -s "$dep" "$SDK/@earendil-works/" ;;
      *) ln -s "$dep" "$SDK/" ;;
    esac
  done
  ln -s "$pkg" "$SDK/@earendil-works/pi-coding-agent"
}

version_file="$AGENT_DIR/install/current-version"
brew_pkg=""
if command -v brew >/dev/null 2>&1; then
  brew_pkg="$(brew --prefix)/opt/pi-coding-agent/libexec/lib/node_modules/@earendil-works/pi-coding-agent"
fi
if [ -r "$version_file" ]; then
  rm -rf "$SDK"
  ln -s "$AGENT_DIR/install/releases/$(cat "$version_file")/node_modules" "$SDK"
elif [ -n "$brew_pkg" ] && [ -d "$brew_pkg" ]; then
  rm -rf "$SDK"
  link_nested "$brew_pkg"
else
  echo "warning: no pi found in $AGENT_DIR/install or Homebrew; .pi-sdk not linked (is pi installed?)" >&2
fi

if [ ! -d "$HERE/node_modules" ]; then
  (cd "$HERE" && npm install --silent --no-audit --no-fund)
fi

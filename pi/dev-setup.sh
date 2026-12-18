#!/usr/bin/env bash
# dev-setup.sh — type-checking support for pi/extensions. Not needed to run pi.
#   - points .pi-sdk at the installed pi's node_modules (types + docs): the
#     Nix package when `pi` on PATH is one, else pi's own managed install,
#     else a Homebrew pi
#   - installs typescript/@types/node into node_modules on first run
set -euo pipefail

usage() {
  cat <<EOF
Usage: $(basename "$0") [-h|--help]

Prepare pi/ for type-checking its extensions (\`npm run check\` runs this
first). Not needed to run pi; ../setup.sh does the actual wiring.

  - points pi/.pi-sdk at the installed pi's node_modules: the Nix package
    when \`pi\` on PATH resolves into /nix/store (NixOS), else pi's managed
    install (\${PI_CODING_AGENT_DIR:-~/.pi/agent}/install/releases/<version>),
    else a Homebrew pi; for Nix and Homebrew it's a directory of links with
    the managed install's layout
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

# link_nested PACKAGE_DIR: npm's global layout (Homebrew, Nix) keeps pi's
# dependencies inside its own package. Rebuild the side-by-side layout of
# pi's installer out of links, so tsconfig.json and the docs paths fit all.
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

# nix_pkg_root: when `pi` on PATH is a Nix package, print its
# pi-coding-agent dir (lib/node_modules/<dir>, deps nested inside it).
nix_pkg_root() {
  local bin pkg
  bin="$(command -v pi 2>/dev/null)" || return 1
  bin="$(readlink -f "$bin" 2>/dev/null)" || return 1
  case "$bin" in /nix/store/*) ;; *) return 1 ;; esac
  for pkg in "${bin%/bin/*}"/lib/node_modules/*/package.json; do
    if grep -q '"name": *"@earendil-works/pi-coding-agent"' "$pkg" 2>/dev/null; then
      dirname "$pkg"
      return 0
    fi
  done
  return 1
}

version_file="$AGENT_DIR/install/current-version"
brew_pkg=""
if command -v brew >/dev/null 2>&1; then
  brew_pkg="$(brew --prefix)/opt/pi-coding-agent/libexec/lib/node_modules/@earendil-works/pi-coding-agent"
fi
if nix_pkg="$(nix_pkg_root)"; then
  rm -rf "$SDK"
  link_nested "$nix_pkg"
elif [ -r "$version_file" ]; then
  rm -rf "$SDK"
  ln -s "$AGENT_DIR/install/releases/$(cat "$version_file")/node_modules" "$SDK"
elif [ -n "$brew_pkg" ] && [ -d "$brew_pkg" ]; then
  rm -rf "$SDK"
  link_nested "$brew_pkg"
else
  echo "warning: no pi found on PATH (Nix), in $AGENT_DIR/install or Homebrew; .pi-sdk not linked (is pi installed?)" >&2
fi

if [ ! -d "$HERE/node_modules" ]; then
  (cd "$HERE" && npm install --silent --no-audit --no-fund)
fi

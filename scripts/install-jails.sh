#!/usr/bin/env bash
# Build Jails, the Jai language server, from source with the local Jai
# compiler. patches/jails-jai-0.3.patch ports it to beta 0.3 (removed
# backticked defer) and teaches its parser the new scope syntax. It also makes
# Jails check the program a saved file belongs to when jails.json names no
# build_root, and adds "standalone_files": true for folders of separate programs.
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
. "$DOTFILES/lib/os.sh"

URL=https://github.com/SogoCZE/Jails
# To upgrade, set a newer commit, and refresh or drop the patch.
REV=42fa76c816ad34c9f24a4bde586d145c992dc860
PATCH="$DOTFILES/scripts/patches/jails-jai-0.3.patch"
DEST="${XDG_DATA_HOME:-$HOME/.local/share}/jails"
BIN="$HOME/.local/bin/jails"

usage() {
  cat <<EOF
Usage: $(basename "$0") [--check] [-h|--help]

Build Jails at commit ${REV:0:7} into $DEST, with a launcher at
$BIN. The Jai compiler must be on PATH or in ~/dev/jai/bin.
setup.sh runs this as one of its steps on machines that have the compiler.
Needs git and patch.

  --check   Change nothing; exit 0 if this version is installed (or there is
            no Jai compiler to build it with), 1 if not.
EOF
}

if is_macos; then exe=jai-macos; else exe=jai-linux; fi
jai="$(command -v "$exe" || true)"
if [[ -z $jai && -x $HOME/dev/jai/bin/$exe ]]; then jai="$HOME/dev/jai/bin/$exe"; fi

stamp="$REV $(cksum < "$PATCH")"
case "${1:-}" in
  "")        ;;
  --check)
    [[ -n $jai ]] || exit 0
    if [[ -x $BIN && -x $DEST/jails && "$(cat "$DEST/version" 2>/dev/null)" == "$stamp" ]]; then exit 0; fi
    echo "not installed: jails ${REV:0:7}"; exit 1 ;;
  -h|--help) usage; exit 0 ;;
  *)         usage >&2; exit 2 ;;
esac
[[ -n $jai ]] || { echo "no Jai compiler ($exe) found" >&2; exit 1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
git clone -q "$URL" "$tmp/src"
cd "$tmp/src"
git checkout -q "$REV"
git submodule update -q --init --recursive
patch -s -p1 < "$PATCH"
if ! "$jai" build.jai - -release > "$tmp/log" 2>&1 || [[ ! -x bin/jails ]]; then
  cat "$tmp/log" >&2; exit 1
fi

# Jails writes its metaprogram/ next to the executable it was started as, so
# it gets its own directory and a launcher rather than a symlink.
mkdir -p "$DEST" "$(dirname "$BIN")"
mv -f bin/jails "$DEST/jails"
printf '#!/bin/sh\nexec "%s" "$@"\n' "$DEST/jails" > "$BIN"
chmod +x "$BIN"
echo "$stamp" > "$DEST/version"
echo "installed jails ${REV:0:7}"

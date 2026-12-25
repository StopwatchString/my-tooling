#!/usr/bin/env bash
# Build Jails, the Jai language server, from source with the local Jai
# compiler. This is hgranthorner's fork: it supports beta 0.3 and adds hover,
# references, rename and more to SogoCZE's original.
# patches/jails-saved-file.patch makes it check the program a saved file belongs
# to when jails.json names no build_root, and adds "standalone_files": true for
# folders of separate programs.
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
. "$DOTFILES/lib/os.sh"

URL=https://github.com/hgranthorner/Jails
# To upgrade, review what changed, set a newer commit, and refresh the patch.
REV=b229960ea158b12db78e96bd92f292f3f53feb7a
PATCH="$DOTFILES/scripts/patches/jails-saved-file.patch"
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
# NixOS: a wrapper called jai, with the modules in share/ (nixos-config's modules/x86_64/jai).
if [[ -z $jai ]]; then jai="$(command -v jai || true)"; fi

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
git submodule update -q --init modules
patch -s -p1 < "$PATCH"
if ! "$jai" build.jai - -release > "$tmp/log" 2>&1 || [[ ! -x dist/jails ]]; then
  cat "$tmp/log" >&2; exit 1
fi

# Jails writes its metaprogram/ next to the executable it was started as, so
# it gets its own directory and a launcher rather than a symlink.
mkdir -p "$DEST" "$(dirname "$BIN")"
mv -f dist/jails "$DEST/jails"

# It wants the compiler's folder, with bin/ and modules/ in it. Where those are
# apart, make one of links; they follow the installed Jai version.
root="$(dirname "$(dirname "$jai")")"
if [[ ! -d $root/modules ]]; then
  [[ -d $root/share/jai/modules ]] || { echo "no Jai modules found for $jai" >&2; exit 1; }
  mkdir -p "$DEST/jai/bin"
  ln -sfn "$root/share/jai/modules" "$DEST/jai/modules"
  ln -sfn "$jai" "$DEST/jai/bin/$exe"
  root="$DEST/jai"
fi
printf '#!/bin/sh\nexec "%s" -jai_path "%s" "$@"\n' "$DEST/jails" "$root" > "$BIN"
chmod +x "$BIN"
echo "$stamp" > "$DEST/version"
echo "installed jails ${REV:0:7}"

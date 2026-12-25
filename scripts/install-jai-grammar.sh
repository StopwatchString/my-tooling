#!/usr/bin/env bash
# Build tree-sitter-jai for Neovim and Zed. Zed's published Jai
# extension ships a grammar from 2025, so this swaps the new one into a local
# copy of it, linked into Zed as a dev extension (which Zed never updates).
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
. "$DOTFILES/lib/os.sh"

GRAMMAR_URL=https://github.com/cpoile/tree-sitter-jai
# nvim/queries/jai are this commit's queries: update them together, and the pin
# in nixos-config's modules/common/nvim-parsers.nix.
GRAMMAR_REV=f17ef38ed1397dab8ca77f8c729337e2c4e9fee7
# https://github.com/seg4lt/zed-jai as published in Zed's extension registry.
ZED_JAI_VERSION=0.1.3
ZED_JAI_SHA256=bf84b6adaa8ae748ee9ad490c765d836ab23ce7e988abbfef55def993de12a2a
# The version Zed's own extension builder uses (extension_builder.rs).
WASI_SDK=34

DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/wasi-sdk-$WASI_SDK"
PARSER="$DATA/nvim/site/parser/jai.so"
EXT="$DATA/zed-jai"
if is_macos; then
  ZED_DATA="$HOME/Library/Application Support/Zed"
else
  ZED_DATA="$DATA/zed"
fi
ZED_LINK="$ZED_DATA/extensions/installed/jai"

usage() {
  cat <<EOF
Usage: $(basename "$0") [--check] [-h|--help]

Fetch $GRAMMAR_URL at ${GRAMMAR_REV:0:7} and build it:
  Neovim  $PARSER
  Zed     $EXT, linked into Zed's extensions
          (only when Zed has been run; downloads wasi-sdk $WASI_SDK, ~180 MB,
          to $CACHE)
Re-run after changing GRAMMAR_REV. setup.sh runs this as one of its steps when either is
missing. Needs git, curl, jq and a C compiler.

  --check   Change nothing; exit 0 if everything is in place, 1 if not.
EOF
}

want_zed() { [[ -d $ZED_DATA ]]; }

case "${1:-}" in
  "")        ;;
  --check)
    missing=0
    [[ -f $PARSER ]] || { echo "not installed: Neovim jai parser"; missing=1; }
    if want_zed && [[ ! -f $ZED_LINK/grammars/jai.wasm || ! -L $ZED_LINK ]]; then
      echo "not installed: Zed jai extension"; missing=1
    fi
    exit "$missing" ;;
  -h|--help) usage; exit 0 ;;
  *)         usage >&2; exit 2 ;;
esac

# verify FILE SHA256
verify() {
  local sum
  if has_cmd sha256sum; then sum="$(sha256sum "$1")"; else sum="$(shasum -a 256 "$1")"; fi
  if [[ "${sum%% *}" != "$2" ]]; then echo "checksum mismatch for $1" >&2; exit 1; fi
}

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
git clone -q "$GRAMMAR_URL" "$tmp/grammar"
git -C "$tmp/grammar" checkout -q "$GRAMMAR_REV"
src="$tmp/grammar/src"
rev="$GRAMMAR_REV"

mkdir -p "$(dirname "$PARSER")"
cc -O2 -fPIC -shared -I "$src" "$src/parser.c" "$src/scanner.c" -o "$tmp/jai.so"
mv -f "$tmp/jai.so" "$PARSER"
echo "installed the Neovim jai parser (${rev:0:7})"

want_zed || exit 0

if [[ ! -x $CACHE/bin/clang ]]; then
  arch="$(uname -m)"
  if [[ $arch == aarch64 ]]; then arch=arm64; fi
  if is_macos; then os=macos; else os=linux; fi
  name="wasi-sdk-$WASI_SDK.0-$arch-$os.tar.gz"
  read -r url digest < <(
    curl -fsSL "https://api.github.com/repos/WebAssembly/wasi-sdk/releases/tags/wasi-sdk-$WASI_SDK" |
      jq -r --arg n "$name" '.assets[] | select(.name == $n) | "\(.browser_download_url) \(.digest)"'
  ) || { echo "no $name" >&2; exit 1; }
  curl -fsSL "$url" -o "$tmp/wasi.tar.gz"
  verify "$tmp/wasi.tar.gz" "${digest#sha256:}"
  mkdir -p "$tmp/wasi"
  tar -xzf "$tmp/wasi.tar.gz" -C "$tmp/wasi" --strip-components 1
  mkdir -p "$(dirname "$CACHE")"
  rm -rf "$CACHE"
  mv "$tmp/wasi" "$CACHE"
fi

curl -fsSL "https://api.zed.dev/extensions/jai/$ZED_JAI_VERSION/download" -o "$tmp/ext.tar.gz"
verify "$tmp/ext.tar.gz" "$ZED_JAI_SHA256"
mkdir "$tmp/ext"
tar -xzf "$tmp/ext.tar.gz" -C "$tmp/ext"
"$CACHE/bin/clang" -fPIC -shared -Os -Wl,--export=tree_sitter_jai \
  -Wl,--max-memory=4294967296 -o "$tmp/ext/grammars/jai.wasm" \
  -I "$src" "$src/parser.c" "$src/scanner.c"
sed -e "s|^repository = .*/tree-sitter-jai\"|repository = \"$GRAMMAR_URL\"|" \
    -e "s|^rev = .*|rev = \"$rev\"|" "$tmp/ext/extension.toml" > "$tmp/extension.toml"
mv "$tmp/extension.toml" "$tmp/ext/extension.toml"
# The published queries are for the old grammar's node types.
cp "$DOTFILES/nvim/queries/jai/highlights.scm" "$tmp/ext/languages/jai/highlights.scm"
cat > "$tmp/ext/languages/jai/indents.scm" <<'EOF'
(_ "{" @start "}" @end) @indent
(_ "(" @start ")" @end) @indent
(_ "[" @start "]" @end) @indent
EOF
cat > "$tmp/ext/languages/jai/outline.scm" <<'EOF'
(procedure_declaration name: (identifier) @name) @item
(struct_declaration name: (identifier) @name) @item
(enum_declaration name: (identifier) @name) @item
(const_declaration name: (identifier) @name) @item
EOF

rm -rf "$EXT"
mv "$tmp/ext" "$EXT"
mkdir -p "$(dirname "$ZED_LINK")"
# A registry install is a real directory; this replaces it.
rm -rf "$ZED_LINK"
ln -s "$EXT" "$ZED_LINK"
echo "installed the Zed jai extension (${rev:0:7})"

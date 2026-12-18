#!/usr/bin/env bash
# Install clice, the C/C++ language server Zed and Neovim use instead of
# clangd, from its newest stable GitHub release.
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
. "$DOTFILES/lib/os.sh"

REPO=clice-io/clice
DEST="${XDG_DATA_HOME:-$HOME/.local/share}/clice"
LINK="$HOME/.local/bin/clice"

usage() {
  cat <<EOF
Usage: $(basename "$0") [--check] [-h|--help]

Download the newest stable clice release, verify its checksum, unpack it into
$DEST and link $LINK to it.
Re-run to upgrade. setup.sh runs this as one of its steps when clice is
missing. Needs curl and jq.

  --check   Change nothing; exit 0 if clice is installed, 1 if not.
EOF
}

case "${1:-}" in
  "")        ;;
  --check)   [[ -x $LINK ]] || { echo "not installed: clice"; exit 1; }; exit 0 ;;
  -h|--help) usage; exit 0 ;;
  *)         usage >&2; exit 2 ;;
esac

case "$(uname -m)" in
  arm64|aarch64) arch=aarch64 ;;
  x86_64)        arch=x86_64 ;;
  *) echo "clice has no build for $(uname -m)" >&2; exit 1 ;;
esac
if is_macos; then platform="$arch-apple-darwin"; else platform="$arch-unknown-linux-gnu"; fi

release="$(curl -fsSL "https://api.github.com/repos/$REPO/releases/latest")"
version="$(jq -r '.tag_name | ltrimstr("v")' <<<"$release")"
name="clice-$version.$platform.tar.gz"
read -r url digest < <(jq -r --arg n "$name" \
  '.assets[] | select(.name == $n) | "\(.browser_download_url) \(.digest)"' <<<"$release") ||
  { echo "clice $version ships no $name" >&2; exit 1; }

# The server finds its clang headers next to the binary, so the whole tree
# stays together.
if [[ ! -x $DEST/$version/bin/clice ]]; then
  mkdir -p "$DEST"
  tmp="$(mktemp -d "$DEST/.download.XXXXXX")"
  trap 'rm -rf "$tmp"' EXIT
  curl -fsSL "$url" -o "$tmp/clice.tar.gz"
  if has_cmd sha256sum; then
    sum="$(sha256sum "$tmp/clice.tar.gz")"
  else
    sum="$(shasum -a 256 "$tmp/clice.tar.gz")"
  fi
  if [[ "sha256:${sum%% *}" != "$digest" ]]; then
    echo "checksum mismatch for $name" >&2; exit 1
  fi
  tar -xzf "$tmp/clice.tar.gz" -C "$tmp"
  rm -rf "${DEST:?}/$version"
  mv "$tmp/clice" "$DEST/$version"
fi
mkdir -p "$(dirname "$LINK")"
ln -sfn "$DEST/$version/bin/clice" "$LINK"
echo "installed clice $version"

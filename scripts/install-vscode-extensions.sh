#!/usr/bin/env bash
# Install the VS Code extensions that the given lists name and are missing, plus
# vscode/jai (Jai highlighting). Never updates (VS Code does) or removes any.
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
. "$DOTFILES/lib/os.sh"

usage() {
  cat <<EOF
Usage: $(basename "$0") [--check] [-h|--help] [LIST...]

LIST is a file with one extension ID per line and # comments; the default is
vscode/extensions.txt. setup.sh passes every layer's. Does nothing without
VS Code.

  --check   Change nothing; exit 0 if everything is in place, 1 if not.
EOF
}

check=0
case "${1:-}" in
  --check)   check=1; shift ;;
  -h|--help) usage; exit 0 ;;
  -*)        usage >&2; exit 2 ;;
esac
if [[ $# == 0 ]]; then set -- "$DOTFILES/vscode/extensions.txt"; fi

code="$(command -v code || true)"
app="/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code"
if [[ -z $code && -x $app ]]; then code="$app"; fi
[[ -n $code ]] || exit 0

lower() { tr '[:upper:]' '[:lower:]'; }
installed="$("$code" --list-extensions --show-versions 2>/dev/null | lower)"
missing=()
while IFS= read -r id; do
  grep -q "^$id@" <<< "$installed" || missing+=("$id")
done < <(sed -e 's/#.*//' -e 's/[[:space:]]//g' -e '/^$/d' "$@" | lower | sort -u)

jai_version="$(sed -n 's/.*"version": "\(.*\)".*/\1/p' "$DOTFILES/vscode/jai/package.json")"
jai=0
grep -qx "dotfiles.jai-syntax@$jai_version" <<< "$installed" || jai=1

if [[ $check == 1 ]]; then
  if [[ ${#missing[@]} == 0 && $jai == 0 ]]; then exit 0; fi
  echo "not installed: ${missing[*]:-}$([[ $jai == 0 ]] || echo " dotfiles.jai-syntax")"
  exit 1
fi

failed=0
if [[ ${#missing[@]} -gt 0 ]]; then
  for id in "${missing[@]}"; do
    if "$code" --install-extension "$id" > /dev/null 2>&1; then echo "installed $id"
    else echo "could not install $id" >&2; failed=1; fi
  done
fi

if [[ $jai == 1 ]]; then
  # A .vsix is a zip with a manifest next to the extension.
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT
  mkdir "$tmp/v"
  cp -R "$DOTFILES/vscode/jai" "$tmp/v/extension"
  cat > "$tmp/v/[Content_Types].xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension=".json" ContentType="application/json"/><Default Extension=".vsixmanifest" ContentType="text/xml"/></Types>
EOF
  cat > "$tmp/v/extension.vsixmanifest" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<PackageManifest Version="2.0.0" xmlns="http://schemas.microsoft.com/developer/vsx-schema/2011">
  <Metadata><Identity Language="en-US" Id="jai-syntax" Version="$jai_version" Publisher="dotfiles"/><DisplayName>Jai syntax</DisplayName></Metadata>
  <Installation><InstallationTarget Id="Microsoft.VisualStudio.Code"/></Installation>
  <Assets><Asset Type="Microsoft.VisualStudio.Code.Manifest" Path="extension/package.json" Addressable="true"/></Assets>
</PackageManifest>
EOF
  if has_cmd zip; then (cd "$tmp/v" && zip -qr ../jai.vsix .)
  else (cd "$tmp/v" && python3 -m zipfile -c ../jai.vsix *); fi
  if "$code" --install-extension "$tmp/jai.vsix" --force > /dev/null 2>&1; then echo "installed dotfiles.jai-syntax"
  else echo "could not install dotfiles.jai-syntax" >&2; failed=1; fi
fi
exit "$failed"

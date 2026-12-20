#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
archive="${1:?Pass the path to an npm tarball}"
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
export HOME="$temp/home"
mkdir -p "$HOME"
npm install --offline --ignore-scripts --no-audit --no-fund --prefix "$temp" "$archive"
cli="$temp/node_modules/.bin/livewall"
"$cli" --version
"$cli" install
app="$HOME/Applications/LiveWall.app"
codesign --verify --deep --strict "$app"
archs=$(lipo -archs "$app/Contents/MacOS/LiveWall")
[[ " $archs " == *" arm64 "* && " $archs " == *" x86_64 "* ]]
if "$cli" install 2>"$temp/error"; then exit 1; fi
grep -q 'already exists' "$temp/error"
echo 'Offline installation, signature, universal binary and overwrite protection passed.'

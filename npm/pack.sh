#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(node -p "require('./npm/package.json').version")
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
mkdir -p build
cp npm/{package.json,livewall.cjs,README.md} LICENSE "$stage/"
case ${1:-} in
  --local|--ad-hoc)
    xcodebuild -quiet -scheme LiveWall -configuration Release -destination 'generic/platform=macOS' \
      -derivedDataPath "$PWD/build/npm-derived" ONLY_ACTIVE_ARCH=NO ARCHS="arm64 x86_64" CODE_SIGN_IDENTITY=- build
    app="$PWD/build/npm-derived/Build/Products/Release/LiveWall.app"
    dest=build/local
    if [[ "$1" == --ad-hoc ]]; then
      (cd "$stage" && npm pkg delete private)
      dest=build/ad-hoc
    fi
    ;;
  --release)
    app=${2:?Supply the path to a signed and stapled LiveWall.app}
    xcrun stapler validate "$app"
    /usr/sbin/spctl --assess --type execute --verbose "$app"
    (cd "$stage" && npm pkg delete private)
    dest=build/release
    ;;
  *) echo "Usage: bash npm/pack.sh --local | --ad-hoc | --release /path/to/LiveWall.app" >&2; exit 2 ;;
esac
[[ $(basename "$app") == LiveWall.app ]]
codesign --verify --deep --strict "$app"
archs=$(lipo -archs "$app/Contents/MacOS/LiveWall")
[[ " $archs " == *" arm64 "* && " $archs " == *" x86_64 "* ]]
plist="$app/Contents/Info.plist"
[[ $(plutil -extract CFBundleIdentifier raw "$plist") == com.livewall.app ]]
native=$(plutil -extract CFBundleShortVersionString raw "$plist")
if [[ "$version" != "$native" && "$version" != "$native.0" ]]; then
  echo "App version $native does not match npm version $version" >&2
  exit 1
fi
ditto -c -k --keepParent "$app" "$stage/LiveWall.zip"
mkdir -p "$dest"
npm pack "$stage" --ignore-scripts --pack-destination "$dest"

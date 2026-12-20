#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
if [[ ${1:-} == --graphics ]]; then
    xcodebuild -quiet -scheme LiveWall -configuration Debug -derivedDataPath "$work/build" CODE_SIGNING_ALLOWED=NO build
    cp "$work/build/Build/Products/Debug/LiveWall.app/Contents/Resources/default.metallib" "$work/"
fi
xcrun swiftc -swift-version 6 -module-cache-path "$work/modules" LiveWall/{App,Managers,Models,Renderers,Utilities,Views,Views/Components}/*.swift Tests/Checks.swift -o "$work/check"
MTL_DEBUG_LAYER=1 "$work/check" -isEnabled NO -hasCompletedOnboarding NO "$@"

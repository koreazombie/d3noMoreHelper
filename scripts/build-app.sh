#!/bin/bash
# Builds build/D3NoMoreHelper.app for Apple silicon.
#
# SIGN_IDENTITY: code signing identity. The default is an ad-hoc signature;
# macOS then asks for Accessibility access again after every rebuild.
set -euo pipefail
cd "$(dirname "$0")/.."

app=build/D3NoMoreHelper.app
swift build -c release --arch arm64 --product D3NoMoreHelper
binary="$(swift build -c release --arch arm64 --show-bin-path)/D3NoMoreHelper"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$binary" "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"
cp Resources/AppIcon.icns "$app/Contents/Resources/"
codesign --force --options runtime --sign "${SIGN_IDENTITY:--}" "$app"
codesign --verify --strict "$app"
echo "Built $app"

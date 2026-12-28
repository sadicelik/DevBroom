#!/bin/bash
# Builds a universal, ad-hoc signed dist/DevBroom.app and dist/DevBroom.zip.
# Stops without a zip if a test or the panel check fails.
set -euo pipefail
cd "$(dirname "$0")/.."

rm -rf dist  # first, so a failed run never leaves an older zip to publish
swift test

swift build -c release --arch arm64 --arch x86_64
BIN="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path 2>/dev/null)/DevBroom"

mkdir -p dist/DevBroom.app/Contents/MacOS dist/DevBroom.app/Contents/Resources
cp "$BIN" dist/DevBroom.app/Contents/MacOS/DevBroom
cp Resources/Info.plist dist/DevBroom.app/Contents/Info.plist
cp Resources/AppIcon.icns dist/DevBroom.app/Contents/Resources/AppIcon.icns

codesign --force --deep --sign - dist/DevBroom.app
dist/DevBroom.app/Contents/MacOS/DevBroom --self-check  # opens the panel for a few seconds
ditto -c -k --keepParent dist/DevBroom.app dist/DevBroom.zip
echo "Built dist/DevBroom.app and dist/DevBroom.zip"

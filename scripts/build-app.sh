#!/bin/bash
# Builds "build/Lynx Studio.app". It uses the Python engine of this folder, so keep the folder where it is.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
app="$root/build/Lynx Studio.app"
plist="$app/Contents/Info.plist"

swift build --package-path "$root/app" --configuration release
binaries="$(swift build --package-path "$root/app" --configuration release --show-bin-path)"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$binaries/LynxStudio" "$app/Contents/MacOS/"
cp "$root/app/Sources/LynxStudio/Syntax/language.json" "$app/Contents/Resources/"
cp "$root/app/Info.plist" "$plist"
plutil -insert LynxEngineDirectory -string "$root/engine" "$plist"
codesign --force --sign - "$app"
echo "Built $app"

#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

identity=$(security find-identity -v -p codesigning | awk '/Apple Development/ && !found { print $2; found = 1 }')
if [[ -z "$identity" ]]; then
  echo "No Apple Development certificate found, so macOS will ask for the Accessibility permission again after each build."
  identity="-"
fi

configuration="${1:-release}"
swift build -c "$configuration"
app="build/Floatsy.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$(swift build -c "$configuration" --show-bin-path)/FloatingShelf" "$app/Contents/MacOS/"
strip -x "$app/Contents/MacOS/FloatingShelf"
cp Resources/Info.plist "$app/Contents/"
cp Resources/AppIcon.icns Resources/MenuIcon.pdf "$app/Contents/Resources/"
codesign --force --options runtime --sign "$identity" "$app"
echo "Built $app"

#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

identity=$(security find-identity -v -p codesigning | awk '/Apple Development/ && !found { print $2; found = 1 }')
if [[ -z "$identity" ]]; then
  echo "No Apple Development signing certificate found." >&2
  exit 1
fi

configuration="${1:-release}"
swift build -c "$configuration"
app="build/Floating Shelf.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$(swift build -c "$configuration" --show-bin-path)/FloatingShelf" "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"
codesign --force --options runtime --sign "$identity" "$app"
echo "Built $app"

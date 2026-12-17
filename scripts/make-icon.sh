#!/bin/bash
# Compiles Design/AppIcon.icon (edit it in Icon Composer) into Resources. Needs Xcode 26 or later.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=$(mktemp -d)
xcrun actool Design/AppIcon.icon Design/Colours.xcassets --accent-color AccentColor --compile "$OUT" --app-icon AppIcon --platform macosx --target-device mac \
  --minimum-deployment-target 26.0 --output-partial-info-plist "$OUT/icon.plist" --errors --warnings > "$OUT/log" || { cat "$OUT/log"; exit 1; }
cp "$OUT/Assets.car" "$OUT/AppIcon.icns" Resources/
TOOL="$(xcode-select -p)/../Applications/Icon Composer.app/Contents/Executables/ictool"
"$TOOL" Design/AppIcon.icon --export-image --output-file Design/AppIcon.png --platform macOS --rendition Default --width 1024 --height 1024 --scale 1 > /dev/null
"$TOOL" Design/AppIcon.icon --export-image --output-file Design/AppIcon-Dark.png --platform macOS --rendition Dark --width 1024 --height 1024 --scale 1 > /dev/null
echo "Wrote Resources/Assets.car, Resources/AppIcon.icns and the pictures in Design"

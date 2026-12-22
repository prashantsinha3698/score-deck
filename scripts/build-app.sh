#!/bin/bash
# Builds build/ScoreDeck.app with its widgets inside. Needs Xcode, for the tool that describes the widget's settings to macOS.
# With RELEASE=1 it builds build/release/ScoreDeck.app to share: signed anonymously, without your name or folders in it. See scripts/release.sh.
set -euo pipefail
cd "$(dirname "$0")/.."
CONFIG=${CONFIG:-release}
VERSION=2.5.0
BUILD=31
PROCESSOR=$(xcrun --find appintentsmetadataprocessor 2>/dev/null) || { echo "Building needs Xcode from the App Store. If you have it, run: sudo xcode-select -s /Applications/Xcode.app" >&2; exit 1; }
RELEASE=${RELEASE:-}
APP=build/ScoreDeck.app
SCRATCH=$PWD/.build
FLAGS=()
if [ -n "$RELEASE" ]; then
  APP=build/release/ScoreDeck.app
  SCRATCH=$PWD/.build/release-copy
  FLAGS=(-Xswiftc -gnone)
fi
swift build -c "$CONFIG" --scratch-path "$SCRATCH" ${FLAGS[@]+"${FLAGS[@]}"}
BIN=$(swift build -c "$CONFIG" --scratch-path "$SCRATCH" ${FLAGS[@]+"${FLAGS[@]}"} --show-bin-path)
WIDGET=$APP/Contents/PlugIns/ScoreDeckWidget.appex
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$WIDGET/Contents/MacOS" "$WIDGET/Contents/Resources"
cp Resources/AppIcon.icns Resources/Assets.car "$APP/Contents/Resources/"
cp NOTICE.md "$APP/Contents/Resources/Notices.txt"
cp "$BIN/ScoreDeck" "$APP/Contents/MacOS/"
# swift build marks the widget as made for macOS 15, whatever it was really built with, and macOS then draws it the old way.
vtool -set-build-version macos 15.0 "$(xcrun --show-sdk-version)" -replace -output "$WIDGET/Contents/MacOS/ScoreDeckWidget" "$BIN/ScoreDeckWidget" 2>/dev/null || { echo "The widget could not be marked with the version of macOS it was built with." >&2; exit 1; }
# Xcode normally does this: it reads the settings out of the compiled widget, so that Edit can list them.
ARCH=$(uname -m)
LISTS=$(mktemp -d)
trap 'rm -rf "$LISTS"' EXIT
NAMED=$(echo "$CONFIG" | awk '{ print toupper(substr($0, 1, 1)) substr($0, 2) }')
find "$SCRATCH/out/Intermediates.noindex/ScoreDeck.build/$NAMED/ScoreDeckWidget-p.build/Objects-normal/$ARCH" -name '*.swiftconstvalues' > "$LISTS/values"
find "$PWD/Sources/ScoreDeckWidget" -name '*.swift' > "$LISTS/sources"
"$PROCESSOR" --output "$WIDGET/Contents/Resources" --toolchain-dir "${PROCESSOR%/usr/bin/*}" --module-name ScoreDeckWidget --sdk-root "$(xcrun --show-sdk-path)" \
  --xcode-version "$(xcodebuild -version | awk '/Build/ { print $3 }')" --platform-family macOS --deployment-target 15.0 --target-triple "$ARCH-apple-macos15.0" \
  --source-file-list "$LISTS/sources" --swift-const-vals-list "$LISTS/values" --force > "$LISTS/log" 2>&1 || true
for SETTINGS in ChooseScores ChooseTeam ChooseCountdown ChooseRankings; do grep -q $SETTINGS "$WIDGET/Contents/Resources/Metadata.appintents/extract.actionsdata" 2>/dev/null || { cat "$LISTS/log" >&2; echo "The widget's settings could not be read, so the build stopped." >&2; exit 1; }; done
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>app.scoredeck.mac</string>
  <key>CFBundleName</key><string>ScoreDeck</string>
  <key>CFBundleExecutable</key><string>ScoreDeck</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleIconName</key><string>AppIcon</string>
  <key>NSAccentColorName</key><string>AccentColor</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$BUILD</string>
  <key>LSMinimumSystemVersion</key><string>15.0</string>
  <key>NSCalendarsWriteOnlyAccessUsageDescription</key><string>ScoreDeck adds the matches you choose to your calendar.</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.sports</string>
</dict></plist>
PLIST
cat > "$WIDGET/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>app.scoredeck.mac.widget</string>
  <key>CFBundleName</key><string>ScoreDeckWidget</string>
  <key>CFBundleDisplayName</key><string>ScoreDeck</string>
  <key>CFBundleExecutable</key><string>ScoreDeckWidget</string>
  <key>CFBundlePackageType</key><string>XPC!</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$BUILD</string>
  <key>LSMinimumSystemVersion</key><string>15.0</string>
  <key>NSExtension</key><dict><key>NSExtensionPointIdentifier</key><string>com.apple.widgetkit-extension</string></dict>
</dict></plist>
PLIST
# Sign with an Apple Development certificate if there is a valid one (Xcode, Settings, Accounts, Manage Certificates; a free account is enough).
# The Keychain then remembers permission for the team instead of one exact build: see docs/DESIGN.md.
if [ -n "$RELEASE" ]; then
  # An Apple Development certificate only helps on your own Mac, and it would show everyone your email address.
  strip -S -x "$APP/Contents/MacOS/ScoreDeck" "$WIDGET/Contents/MacOS/ScoreDeckWidget"
  codesign --force --sign - --entitlements Resources/ScoreDeckWidget.entitlements "$WIDGET"
  codesign --force --sign - "$APP"
  echo "Built $APP"
  exit 0
fi
IDENTITY=$(security find-identity -v -p codesigning | awk '/"Apple Development: / { print $2; exit }')
[ -n "$IDENTITY" ] || IDENTITY=$(security find-identity -p codesigning | awk '/"ScoreDeck Local Signing"/ { print $2; exit }')
IDENTITY=${IDENTITY:--}
# The widget first, because signing the app seals what is inside it.
codesign --force --sign "$IDENTITY" --entitlements Resources/ScoreDeckWidget.entitlements "$WIDGET"
codesign --force --sign "$IDENTITY" "$APP"
# The old widget helper may still be running, and macOS refuses what it draws once the version has changed.
pkill -x -U "$(id -u)" ScoreDeckWidget || true
# A rebuild makes macOS forget the widget, and for a second or two it ignores the new one. Keep trying until it is listed.
for _ in 1 2 3 4 5 6 7 8 9 10; do
  pluginkit -a "$WIDGET" || true
  sleep 1
  LISTED=$(pluginkit -m -i app.scoredeck.mac.widget || true)
  case "$LISTED" in *app.scoredeck.mac.widget*) break ;; esac
done
case "$LISTED" in *app.scoredeck.mac.widget*) ;; *) echo "macOS has not listed the widget yet. Opening the app may fix it." ;; esac
echo "Built $APP"

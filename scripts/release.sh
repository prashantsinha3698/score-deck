#!/bin/bash
# Makes the files to upload to GitHub Releases: a .dmg, a .zip and their checksums, in build/release.
# It uploads nothing. The steps are in docs/RELEASING.md.
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION=$(awk -F= '/^VERSION=/ { print $2; exit }' scripts/build-app.sh)
OUT=build/release
APP=$OUT/ScoreDeck.app
NAME=ScoreDeck-$VERSION
[ -z "$(git status --porcelain 2>/dev/null)" ] || echo "Note: there are changes that are not committed, and they will be in this release." >&2

swift test
rm -rf "$OUT"
RELEASE=1 ./scripts/build-app.sh

# Stop if anything private got in.
codesign --verify --deep --strict "$APP"
if codesign -dvv "$APP" 2>&1 | grep -q '^Authority='; then echo "The app is signed with a personal certificate, so the release stopped." >&2; exit 1; fi
PRIVATE=$(echo "$HOME"; git config --get-all user.email || true)
if LC_ALL=C grep -rlaF -e "$PRIVATE" "$APP"; then echo "The files above contain your home folder or email address, so the release stopped." >&2; exit 1; fi

STAGE=$(mktemp -d) MOUNT=$(mktemp -d)
trap 'hdiutil detach -quiet "$MOUNT" 2>/dev/null || true; rm -rf "$STAGE" "$MOUNT" "$OUT/draft.dmg"' EXIT
ditto "$APP" "$STAGE/ScoreDeck.app"
ln -s /Applications "$STAGE/Applications"
cp LICENSE "$STAGE/License.txt"
# The opened disk shows ScoreDeck's icon. The .dmg file itself always looks like a disk image once downloaded,
# because a custom icon on a file is lost on the way.
cp Resources/AppIcon.icns "$STAGE/.VolumeIcon.icns"
hdiutil create -quiet -volname "ScoreDeck $VERSION" -srcfolder "$STAGE" -fs HFS+ -format UDRW -ov "$OUT/draft.dmg"
hdiutil attach -quiet -nobrowse -noautoopen -mountpoint "$MOUNT" "$OUT/draft.dmg"
SetFile -a C "$MOUNT"
SetFile -a V "$MOUNT/.VolumeIcon.icns"
hdiutil detach -quiet "$MOUNT"
hdiutil convert -quiet "$OUT/draft.dmg" -format UDZO -o "$OUT/$NAME.dmg" -ov
rm "$OUT/draft.dmg"
hdiutil verify -quiet "$OUT/$NAME.dmg"
ditto -c -k --keepParent "$APP" "$OUT/$NAME.zip"
(cd "$OUT" && shasum -a 256 "$NAME.dmg" "$NAME.zip" > "$NAME-checksums.txt")
# The app is inside both files. Left here, it would show up in Spotlight as a second ScoreDeck.
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u "$PWD/$APP" 2>/dev/null || true
rm -rf "$APP"
echo "Ready to upload:"
ls -lh "$OUT/$NAME".dmg "$OUT/$NAME".zip "$OUT/$NAME-checksums.txt" | awk '{ print "  " $9 " (" $5 ")" }'

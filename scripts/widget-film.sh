#!/bin/zsh
# Draws docs/images/widgets.gif: the My team, Countdown and ICC rankings widgets in every style, by day and by night.
# It reads the app's saved scores and flags, changes nothing, and uses no internet. It is not a copy of the app.
# Follow India (cricket) and Germany (football) in ScoreDeck first, because the film shows them.
set -euo pipefail
cd "$(dirname "$0")/.."
work="$PWD/build/widget-film"
mkdir -p "$work/Sources/Film"
ln -sfn "$PWD/Sources/ScoreDeckCore" "$work/Sources/ScoreDeckCore"
ln -sfn "$PWD/Sources/ScoreDeckUI" "$work/Sources/ScoreDeckUI"
# A widget's size can only be set by macOS, so the copied views read our own setting instead.
for file in Sources/ScoreDeckWidget/*.swift; do
    sed -e 's/^@main$//' -e 's/@Environment(\\.widgetFamily)/@Environment(\\.drawnFamily)/' -e 's/private func entr/func entr/' "$file" > "$work/Sources/Film/${file:t}"
done
cp scripts/widget-film.swift "$work/Sources/Film/main.swift"
cat > "$work/Package.swift" <<'P'
// swift-tools-version: 6.2
import PackageDescription
let package = Package(name: "Film", platforms: [.macOS(.v15)], targets: [
    .target(name: "ScoreDeckCore"), .target(name: "ScoreDeckUI", dependencies: ["ScoreDeckCore"]),
    .executableTarget(name: "Film", dependencies: ["ScoreDeckCore", "ScoreDeckUI"]),
])
P
swift run --package-path "$work" Film docs/images/widgets.gif
ls -lh docs/images/widgets.gif

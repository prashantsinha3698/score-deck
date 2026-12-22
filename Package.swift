// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "ScoreDeck",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "ScoreDeckCore"),
        // The theme, the umpire and the badges, shared by the app and its widgets.
        .target(name: "ScoreDeckUI", dependencies: ["ScoreDeckCore"]),
        // What the widgets and the desktop card draw.
        .target(name: "ScoreDeckBoards", dependencies: ["ScoreDeckCore", "ScoreDeckUI"]),
        .executableTarget(name: "ScoreDeck", dependencies: ["ScoreDeckCore", "ScoreDeckUI", "ScoreDeckBoards"]),
        // scripts/build-app.sh wraps this in an .appex. Extensions start in NSExtensionMain instead of main.
        .executableTarget(name: "ScoreDeckWidget", dependencies: ["ScoreDeckCore", "ScoreDeckUI", "ScoreDeckBoards"],
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-e", "-Xlinker", "_NSExtensionMain"])]),
        .testTarget(name: "ScoreDeckCoreTests", dependencies: ["ScoreDeckCore"], resources: [.copy("Fixtures")]),
    ]
)

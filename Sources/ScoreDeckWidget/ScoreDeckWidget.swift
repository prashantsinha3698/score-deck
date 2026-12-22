import AppIntents
import AppKit
import ScoreDeckBoards
import ScoreDeckCore
import ScoreDeckUI
import SwiftUI
import WidgetKit

@main
struct ScoreDeckWidgets: WidgetBundle {
    var body: some Widget { ScoresWidget(); TeamWidget(); CountdownWidget(); RankingsWidget() }
}

struct ScoresWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "scores", intent: ChooseScores.self, provider: Scores()) { entry in
            WidgetBoardView(.scores, entry: entry)
        }
        .configurationDisplayName("Scores")
        .description("The teams and leagues you follow. Right-click it and choose Edit to pick a sport, teams, a table and a style.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge]).contentMarginsDisabled()
    }
}

/// Reads the app's saved scores. It never uses the network, so widgets cost none of the daily requests.
struct Scores: AppIntentTimelineProvider {
    /// The sandbox gives this extension its own home. Its entitlements allow reading two folders in the real one.
    private static let home = URL(filePath: getpwuid(getuid()).flatMap { String(validatingCString: $0.pointee.pw_dir) } ?? NSHomeDirectory())
    static let pictures = home.appending(path: "Library/Caches/\(ImageFiles.folder)")
    static func read() -> AppData { DiskCache(folder: home.appending(path: "Library/Application Support/ScoreDeck")).load() }

    private func entries(_ data: AppData, _ settings: ChooseScores, at dates: [Date]) -> [ScoresEntry] {
        ScoresEntry.scores(data, settings.choice, at: dates, look: Skin(settings.style, settings.theme, settings.clear), pictures: Self.pictures)
    }
    func placeholder(in context: Context) -> ScoresEntry { ScoresEntry() }
    func snapshot(for settings: ChooseScores, in context: Context) async -> ScoresEntry {
        entries(Self.read(), settings, at: [.now]).first ?? placeholder(in: context)
    }
    func timeline(for settings: ChooseScores, in context: Context) async -> Timeline<ScoresEntry> {
        let data = Self.read(), now = Date.now, choice = settings.choice
        return Timeline(entries: entries(data, settings, at: WidgetBoard.moments(data, from: now, choice: choice)), policy: .after(WidgetBoard.nextReading(data, from: now, choice: choice)))
    }
}

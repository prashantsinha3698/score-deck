import AppIntents
import AppKit
import ScoreDeckCore
import ScoreDeckUI
import SwiftUI
import WidgetKit

@main
struct ScoreDeckWidgets: WidgetBundle {
    var body: some Widget { ScoresWidget() }
}

struct ScoresWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "scores", intent: ChooseScores.self, provider: Scores()) { entry in
            ScoresView(entry: entry).containerBackground(Theme.background, for: .widget)
        }
        .configurationDisplayName("Scores")
        .description("The teams and leagues you follow. Right-click it and choose Edit to pick a sport, teams or a table.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct ScoresEntry: TimelineEntry {
    let date: Date
    let board: WidgetBoard
    let pictures: Pictures
}

/// Reads the app's saved scores. It never uses the network, so widgets cost none of the daily requests.
struct Scores: AppIntentTimelineProvider {
    /// The sandbox gives this extension its own home. Its entitlements allow reading two folders in the real one.
    private static let home = URL(filePath: getpwuid(getuid()).flatMap { String(validatingCString: $0.pointee.pw_dir) } ?? NSHomeDirectory())
    static func read() -> AppData { DiskCache(folder: home.appending(path: "Library/Application Support/ScoreDeck")).load() }

    private func entries(_ data: AppData, _ choice: WidgetChoice, at dates: [Date]) -> [ScoresEntry] {
        guard let first = dates.first else { return [] }
        let boards = dates.map { WidgetBoard(data, now: $0, readAt: first, choice: choice) }
        let pictures = Pictures(data, boards, folder: Self.home.appending(path: "Library/Caches/\(ImageFiles.folder)"))
        return boards.map { ScoresEntry(date: $0.now, board: $0, pictures: pictures) }
    }
    func placeholder(in context: Context) -> ScoresEntry { ScoresEntry(date: .now, board: WidgetBoard(AppData(), now: .now), pictures: Pictures()) }
    func snapshot(for settings: ChooseScores, in context: Context) async -> ScoresEntry {
        entries(Self.read(), settings.choice, at: [.now]).first ?? placeholder(in: context)
    }
    func timeline(for settings: ChooseScores, in context: Context) async -> Timeline<ScoresEntry> {
        let data = Self.read(), now = Date.now, choice = settings.choice
        return Timeline(entries: entries(data, choice, at: WidgetBoard.moments(data, from: now, choice: choice)), policy: .after(WidgetBoard.nextReading(data, from: now, choice: choice)))
    }
}

/// The badges the app has already downloaded, drawn small because macOS limits a widget's memory.
struct Pictures {
    private var badges: [String: Badge] = [:]
    private var images: [URL: NSImage] = [:]

    init() {}
    init(_ data: AppData, _ boards: [WidgetBoard], folder: URL) {
        for board in boards {
            for item in board.on + board.next + board.results + (board.session.map { [.session($0)] } ?? []) {
                switch item {
                case .cricket(let match): for team in match.teams where badges[team.name] == nil { badges[team.name] = Badge(team) }
                case .football(let score): for team in [score.match.home, score.match.away] where badges[team.name] == nil { badges[team.name] = Badge(team) }
                case .game(let score): for side in [score.game.home, score.game.away] where badges[side.name] == nil { badges[side.name] = Badge(side) }
                case .session(let session): if badges[session.country] == nil { badges[session.country] = Badge(country: session.country) }
                }
            }
            for row in board.table?.rows ?? [] {
                badges[row.name] = switch row.picture { case .cricket(let team): Badge(team); case .football(let team): Badge(team); case .team(let id): Badge(team: id); case .driver(let team): F1Team(team)?.badge ?? Badge.none }
            }
        }
        for url in Set(badges.values.compactMap(\.url)) {
            if let image = NSImage(contentsOf: folder.appending(path: ImageFiles.name(url))) { images[url] = Self.small(image) }
        }
    }
    func badge(_ name: String) -> (badge: Badge, image: NSImage?) {
        let badge = badges[name] ?? .none
        return (badge, badge.url.flatMap { images[$0] })
    }
    private static func small(_ image: NSImage) -> NSImage? {
        let scale = 60 / max(image.size.width, image.size.height, 1), size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: max(1, Int(size.width)), pixelsHigh: max(1, Int(size.height)), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        image.draw(in: CGRect(origin: .zero, size: size))
        let result = NSImage(size: size)
        result.addRepresentation(bitmap)
        return result
    }
}

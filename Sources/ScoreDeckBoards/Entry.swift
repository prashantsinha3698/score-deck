import AppKit
import ScoreDeckCore
import ScoreDeckUI
import SwiftUI
import WidgetKit

/// One moment of any of the boards. Each fills in only what it shows.
package struct ScoresEntry: TimelineEntry {
    package var date = Date.now
    var board = WidgetBoard(AppData(), now: .now)
    var pictures = Pictures()
    package var look = Skin()
    var facts: TeamFacts?
    var countdown: CountdownBoard?
    var ranking: Ranking?
    var hasNoFollows = false
    package init() {}
    init(date: Date, board: WidgetBoard = WidgetBoard(AppData(), now: .now), pictures: Pictures, look: Skin, facts: TeamFacts? = nil, countdown: CountdownBoard? = nil, ranking: Ranking? = nil, hasNoFollows: Bool = false) {
        self.date = date; self.board = board; self.pictures = pictures; self.look = look; self.facts = facts; self.countdown = countdown; self.ranking = ranking; self.hasNoFollows = hasNoFollows
    }
}

// Each takes the saved scores and the folder of downloaded badges, and never uses the network.
extension ScoresEntry {
    package static func scores(_ data: AppData, _ choice: WidgetChoice = WidgetChoice(), at dates: [Date], look: Skin, pictures folder: URL) -> [ScoresEntry] {
        guard let first = dates.first else { return [] }
        let boards = dates.map { WidgetBoard(data, now: $0, readAt: first, choice: choice) }, pictures = Pictures(data, boards, folder: folder)
        return boards.map { ScoresEntry(date: $0.now, board: $0, pictures: pictures, look: look) }
    }
    package static func team(_ data: AppData, _ id: String?, at dates: [Date], look: Skin, pictures folder: URL) -> [ScoresEntry] {
        let first = dates.first ?? .now, facts = TeamFacts(data, id: id, now: first), choice = WidgetChoice(only: [facts?.entry.id ?? ""])
        let boards = dates.map { WidgetBoard(data, now: $0, readAt: first, choice: choice) }
        let pictures = Pictures(data, boards, items: facts?.next ?? [], teams: [facts?.entry].compactMap { $0 }, folder: folder)
        return boards.map { ScoresEntry(date: $0.now, board: $0, pictures: pictures, look: look, facts: facts) }
    }
    /// Without dates, every moment its numbers change.
    package static func countdown(_ data: AppData, to goal: CountdownBoard.Goal, _ id: String?, at dates: [Date]? = nil, look: Skin, pictures folder: URL) -> [ScoresEntry] {
        func board(_ now: Date) -> CountdownBoard { CountdownBoard(data, now: now, goal: goal, only: id) }
        let boards = (dates ?? CountdownBoard.moments(board(.now))).map(board), teams = data.following.map(\.entry).filter { id == nil || $0.id == id }
        let pictures = Pictures(data, [], items: boards.compactMap(\.item), teams: boards.first?.country.map { [$0] } ?? [], folder: folder)
        return boards.map { ScoresEntry(date: $0.now, pictures: pictures, look: look, countdown: $0, hasNoFollows: teams.isEmpty) }
    }
    package static func rankings(_ data: AppData, _ kind: RankKind, look: Skin, pictures folder: URL) -> ScoresEntry {
        let nations = data.following.map(\.entry).filter(\.isNation)
        let ranking = Ranking(kind: kind, table: data.rankings?.value[kind], mine: Set(nations.filter { $0.isWomen == kind.isWomens }.map(\.country)))
        return ScoresEntry(date: .now, pictures: Pictures(data, [], cricketers: ranking.rows(10).map(\.team), folder: folder), look: look, ranking: ranking, hasNoFollows: nations.isEmpty)
    }
}

/// The badges the app has already downloaded, drawn small because macOS limits a widget's memory.
struct Pictures {
    private var badges: [String: Badge] = [:]
    private var images: [URL: NSImage] = [:]

    init() {}
    init(_ data: AppData, _ boards: [WidgetBoard], items: [BoardItem] = [], teams: [CatalogueEntry] = [], cricketers: [String] = [], folder: URL) {
        for team in teams { badges[team.name] = Badge(team) }
        for name in cricketers { badges[name] = Badge(cricketer: name) }
        for item in items + boards.flatMap({ board in board.on + board.next + board.results + (board.session.map { [.session($0)] } ?? []) }) {
                switch item {
                case .cricket(let match): for team in match.teams where badges[team.name] == nil { badges[team.name] = Badge(team) }
                case .football(let score): for team in [score.match.home, score.match.away] where badges[team.name] == nil { badges[team.name] = Badge(team) }
                case .game(let score): for side in [score.game.home, score.game.away] where badges[side.name] == nil { badges[side.name] = Badge(side) }
                case .session(let session): if badges[session.country] == nil { badges[session.country] = Badge(country: session.country) }
                }
        }
        for board in boards {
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

import ScoreDeckCore
import ScoreDeckUI
import SwiftUI
import WidgetKit

struct ScoresView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ScoresEntry
    var body: some View {
        if entry.board.isEmpty { EmptyBoard(isOpenNeeded: !entry.board.hasNoFollows) } else {
            switch family {
            case .systemSmall: SmallBoard(entry: entry)
            case .systemMedium: MediumBoard(entry: entry)
            default: LargeBoard(entry: entry)
            }
        }
    }
}

struct EmptyBoard: View {
    let isOpenNeeded: Bool
    var words: String?
    var body: some View {
        VStack(spacing: 8) {
            ViewThatFits(in: .horizontal) { officials([.football, .cricket, .basketball, .formula1]); officials([.football, .cricket]) }
            Text(words ?? (isOpenNeeded ? "Open ScoreDeck to load the scores" : "Follow this in ScoreDeck, or right-click and choose Edit")).font(.caption).multilineTextAlignment(.center).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    private func officials(_ sports: [Sport]) -> some View { HStack(spacing: 5) { ForEach(sports, id: \.self) { Official($0, height: 26) } } }
}

// MARK: Sizes

struct SmallBoard: View {
    @Environment(\.skin) private var skin
    let entry: ScoresEntry
    var body: some View {
        let board = entry.board
        if let item = board.on.first { playing(item) }
        else if board.choice.idle == .table, let table = board.table { TableBoard(table: table, entry: entry, rows: 5, isSmall: true) }
        else if board.choice.idle == .result, let item = board.latest { result(item) }
        else if let item = board.lead { fixture(item) }
        else if let item = board.latest { result(item) }
    }
    private func result(_ item: BoardItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Heading("Latest result")
            Spacer(minLength: 0)
            Lines(item: item, entry: entry, size: 24, short: true)
            Spacer(minLength: 0)
            Text(item.note).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
    private func playing(_ item: BoardItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Age(item: item, board: entry.board)
            Spacer(minLength: 0)
            if case .session(let session) = item {
                TeamPicture(name: session.country, short: session.country, entry: entry, size: 28)
                Text(session.meetingName).font(.headline).lineLimit(2)
                if let card = entry.board.positions(session)?.value {
                    VStack(alignment: .leading, spacing: 1) { ForEach(Array(card.order.prefix(3).enumerated()), id: \.offset) { Text("\($0 + 1)  \(card.surname($1))").font(.caption.weight($0 == 0 ? .bold : .regular)).lineLimit(1) } }
                    if session.hasLaps, card.lap > 0 { Text("Lap \(card.lap)").font(.caption2).foregroundStyle(.secondary) }
                } else { Text("\(session.name), due to finish at \(When.time(session.end))").font(.caption).foregroundStyle(.secondary) }
            } else {
                Lines(item: item, entry: entry, size: 24, short: true)
                Spacer(minLength: 0)
                Text(item.note).font(.caption2).foregroundStyle(.secondary).lineLimit(entry.board.on.count > 1 ? 1 : 2)
            }
            More(count: entry.board.on.count - 1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
    private func fixture(_ item: BoardItem) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Heading("Next up")
            Spacer(minLength: 0)
            if skin.showsBadges { HStack(spacing: 6) { ForEach(item.sides, id: \.name) { TeamPicture(name: $0.name, short: $0.short, entry: entry, size: 30) } } }
            Text(item.title).font(.callout.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.8).fixedSize(horizontal: false, vertical: true)
            Text(item.competition).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            Spacer(minLength: 0)
            Text(item.start(entry.date)).font(.caption.weight(.semibold)).foregroundStyle(skin.colour(item.sport)).lineLimit(1).minimumScaleFactor(0.8).widgetAccentable()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

/// With two matches in progress there is no room for the line about the state of play.
struct MediumBoard: View {
    let entry: ScoresEntry
    var body: some View {
        let board = entry.board
        if board.on.isEmpty, board.choice.idle == .table, let table = board.table { TableBoard(table: table, entry: entry, rows: 5) }
        else { ViewThatFits(in: .vertical) { matches(notes: true); matches(notes: false) } }
    }
    private func matches(notes: Bool) -> some View {
        let board = entry.board, playing = board.on.count
        // A match in progress needs a taller row, so two fit. Three fixtures or results fit.
        let idle = board.choice.idle == .result && !board.results.isEmpty ? Array(board.results.prefix(3)) : board.matches(3)
        let items = playing > 0 ? board.matches(2) : idle
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if index > 0 { Spacer(minLength: 4); Rule(); Spacer(minLength: 4) }
                if index < playing { PlayingRow(item: item, entry: entry, notes: notes, more: index == items.count - 1 ? playing - items.count : 0) } else { Row(item: item, entry: entry) }
            }
            if items.count < 3 { Spacer(minLength: 0) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct LargeBoard: View {
    let entry: ScoresEntry
    var body: some View { ViewThatFits(in: .vertical) { board(notes: true); board(notes: false) } }
    private func board(notes: Bool) -> some View {
        let board = entry.board, on = board.on.prefix(3), idle = on.isEmpty ? board.choice.idle : .next
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(on) { PlayingRow(item: $0, entry: entry, notes: notes && on.count < 3, more: $0.id == on.last?.id ? board.on.count - on.count : 0).padding(.bottom, 8) }
            if idle == .table, let table = board.table {
                TableBoard(table: table, entry: entry, rows: 9)
                if let item = board.lead { Spacer(minLength: 6); group("Next up", [item]) }
            } else if idle == .result, !board.results.isEmpty {
                group("Latest results", Array(board.results.prefix(5)))
                if let item = board.lead { Spacer(minLength: 4); group("Next up", [item]) }
            } else {
                let next = Array(board.next.prefix(on.count == 2 ? 1 : !on.isEmpty ? 2 : board.session == nil && board.latest == nil ? 6 : 4))
                if !next.isEmpty { group("Next up", next) }
                if on.count < 3, let latest = board.latest { Spacer(minLength: 4); group("Latest result", [latest]) }
                if on.count < 3, let session = board.session { Spacer(minLength: 4); group("Formula 1", [.session(session)]) }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
    private func group(_ title: String, _ items: [BoardItem]) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Heading(title)
            ForEach(items) { Row(item: $0, entry: entry) }
        }
    }
}

/// The top of a table, or the part around the followed team.
struct TableBoard: View {
    @Environment(\.skin) private var skin
    let table: WidgetTable
    let entry: ScoresEntry
    let rows: Int
    var isSmall = false
    var body: some View {
        VStack(alignment: .leading, spacing: isSmall ? 3 : 4) {
            HStack { Heading(table.title).lineLimit(1); Spacer(minLength: 4); if !isSmall { Text(table.rows.contains { $0.points.contains("-") } ? "Won-Lost" : "Pts").font(.caption2).foregroundStyle(.secondary) } }
            ForEach(table.top(rows)) { row in
                HStack(spacing: 6) {
                    Text("\(row.position)").font(.caption2).foregroundStyle(.secondary).frame(width: 15, alignment: .trailing)
                    TeamPicture(name: row.name, short: row.short, entry: entry, size: 17)
                    Text(isSmall ? row.short : row.name).lineLimit(1)
                    Spacer(minLength: 4)
                    Text(row.points).fontWeight(.semibold)
                }
                .font(isSmall ? .caption : .callout).fontWeight(row.isMine ? .bold : nil).foregroundStyle(row.isMine && skin.hasPlates ? skin.accent : skin.ink).monospacedDigit().widgetAccentable(row.isMine).accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: isSmall ? .infinity : nil, alignment: .topLeading)
    }
}

// MARK: Parts

struct Heading: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).font(.caption.weight(.semibold)).foregroundStyle(.secondary).accessibilityAddTraits(.isHeader) }
}

/// "+2 more on", when there is no room for every match in progress.
struct More: View {
    @Environment(\.skin) private var skin
    let count: Int
    var body: some View { if count > 0 { Text("+\(count) more on").font(.caption2.weight(.semibold)).foregroundStyle(skin.accent).fixedSize().widgetAccentable() } }
}

/// LIVE for a fresh score, and always how old the score is.
struct Age: View {
    @Environment(\.skin) private var skin
    @Environment(\.widgetRenderingMode) private var mode
    let item: BoardItem
    let board: WidgetBoard
    var body: some View {
        HStack(spacing: 5) {
            switch board.freshness(item) {
            case .live: tag("LIVE", "circle.fill", skin.live, filled: true)
            case .delayed: tag("DELAYED", "clock", skin.waiting, filled: false)
            case .old: if case .session = item { tag("UNDER WAY", "flag.checkered", skin.waiting, filled: false) }
            }
            if let updated = board.updated(item) {
                let age = When.ago(updated, now: board.now)
                ViewThatFits(in: .horizontal) { Text(age); Text(age.replacing("Updated ", with: "")) }.lineLimit(1).font(.caption2).foregroundStyle(.secondary)
            }
        }
    }
    /// On a busy desktop macOS draws widgets in one colour, where a filled tag would hide its own words.
    private func tag(_ text: String, _ symbol: String, _ colour: Color, filled: Bool) -> some View {
        let solid = filled && mode == .fullColor && skin.style != .minimal, isBare = skin.style == .minimal
        return HStack(spacing: 3) { Image(systemName: symbol).font(.system(size: filled ? 5 : 8)); Text(text).font(.system(size: 10, weight: .bold)) }
            .foregroundStyle(solid ? .white : colour).fixedSize()
            .padding(.horizontal, isBare ? 0 : 6).padding(.vertical, 2)
            .background(isBare ? .clear : solid ? colour : colour.opacity(0.16), in: .rect(cornerRadius: skin.hasPlates ? 3 : 9)).widgetAccentable()
    }
}

struct TeamPicture: View {
    @Environment(\.skin) private var skin
    let name: String
    let short: String
    let entry: ScoresEntry
    var size: CGFloat = 22
    var body: some View {
        let (badge, image) = entry.pictures.badge(name)
        if skin.showsBadges { Group {
            if let image {
                if case .flag = badge {
                    Image(nsImage: image).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFill().frame(width: size, height: size * 0.74)
                        .clipShape(.rect(cornerRadius: size * 0.14))
                        .overlay { RoundedRectangle(cornerRadius: size * 0.14).strokeBorder(.primary.opacity(0.14), lineWidth: 0.5) }
                } else if case .tile(_, let colour) = badge {
                    Image(nsImage: image).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFit().padding(size * 0.14).frame(width: size, height: size)
                        .background(Color(hex: colour), in: .rect(cornerRadius: size * 0.26))
                } else { Image(nsImage: image).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFit().clipShape(.rect(cornerRadius: badge.url.map(Catalogue.isSquare) == true ? size * 0.26 : 0)) }
            } else { Shield(short, size: size) }
        }
        .frame(width: size, height: size).accessibilityHidden(true) }
    }
}

/// One line per side, with the batting side or a followed club in bold.
struct Lines: View {
    @Environment(\.skin) private var skin
    let item: BoardItem
    let entry: ScoresEntry
    var size: CGFloat = 18
    var short = false
    /// How the scores are written. Both sides always use the same one.
    private enum Look { case plates(CGFloat), light(CGFloat), text }
    var body: some View {
        if !short { rows(skin.hasPlates ? .plates(14) : skin.style == .minimal ? .light(19) : .text) }
        else if skin.hasPlates { ViewThatFits(in: .horizontal) { rows(.plates(19)); rows(.plates(14)); rows(.plates(12)); rows(.text) } }
        else if skin.style == .minimal { ViewThatFits(in: .horizontal) { rows(.light(32)); rows(.light(23)); rows(.text) } }
        else { rows(.text) }
    }
    private func rows(_ look: Look) -> some View {
        VStack(spacing: short ? 5 : 2) {
            ForEach(item.sides, id: \.name) { side in
                HStack(spacing: 7) {
                    TeamPicture(name: side.name, short: side.short, entry: entry, size: size)
                    Text(short ? side.short : side.name).fontWeight(side.strong ? .semibold : .regular).lineLimit(1).fixedSize(horizontal: short, vertical: false)
                    Spacer(minLength: 4)
                    if !short, let detail = side.detail { Text(detail).font(.caption).foregroundStyle(.secondary) }
                    written(side, look).layoutPriority(1)
                }
                .font(short ? .title3 : .callout).monospacedDigit()
                .accessibilityElement(children: .combine)
            }
        }
    }
    @ViewBuilder private func written(_ side: Side, _ look: Look) -> some View {
        switch look {
        case .plates(let size): if let text = side.score { Plates(text, size: size) }
        case .light(let size): score(side).font(.system(size: size, weight: side.strong ? .regular : .light))
        // Two innings of a Test can be too wide for the small size.
        case .text: ViewThatFits(in: .horizontal) { score(side); score(side).font(.callout); score(side).font(.caption2).minimumScaleFactor(0.7) }
        }
    }
    private func score(_ side: Side) -> some View { Text(side.score ?? "").fontWeight(skin.style == .minimal ? nil : side.strong ? .bold : .medium).lineLimit(1) }
}

struct PlayingRow: View {
    let item: BoardItem
    let entry: ScoresEntry
    let notes: Bool
    /// Matches in progress that did not fit.
    var more = 0
    /// Beside a team's name there is only room for short names.
    var isCompact = false
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(item.competition).font(.caption.weight(.medium)).lineLimit(1)
                More(count: more)
                Spacer(minLength: 4)
                Age(item: item, board: entry.board)
            }
            if case .session(let session) = item {
                let card = entry.board.positions(session)?.value
                Row(item: item, entry: entry, trailing: card.flatMap { session.hasLaps && $0.lap > 0 ? "Lap \($0.lap)" : nil } ?? "Due to finish\n\(When.time(session.end))")
                if let card { Text(card.order.prefix(3).enumerated().map { "\($0 + 1) \(card.surname($1))" }.joined(separator: "   ")).font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8) }
            } else {
                Lines(item: item, entry: entry, size: isCompact ? 20 : 18, short: isCompact)
                if notes, !item.note.isEmpty { Text(item.note).font(.caption2).foregroundStyle(.secondary).lineLimit(1) }
            }
        }
    }
}

/// A fixture or a result on two lines.
struct Row: View {
    @Environment(\.skin) private var skin
    let item: BoardItem
    let entry: ScoresEntry
    var trailing: String?
    var body: some View {
        HStack(spacing: 8) {
            if skin.showsBadges { HStack(spacing: 3) { ForEach(item.sides, id: \.name) { TeamPicture(name: $0.name, short: $0.short, entry: entry, size: 20) } }.frame(width: 43, alignment: .leading) }
            // Without badges, a thin bar in the sport's colour tells the sports apart.
            else { Capsule().fill(skin.colour(item.sport)).frame(width: 2.5, height: 26).widgetAccentable() }
            VStack(alignment: .leading, spacing: 1) {
                ViewThatFits(in: .horizontal) { Text(item.title).lineLimit(1); Text(item.shortTitle).lineLimit(1) }.font(.callout)
                Text(item.isResult ? item.note : item.competition).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 4)
            Text(trailing ?? (item.isResult ? item.sides.map { "\($0.short) \($0.score ?? "")" }.joined(separator: "\n") : item.start(entry.date).replacing(", ", with: "\n")))
                .font(.caption2).monospacedDigit().multilineTextAlignment(.trailing).foregroundStyle(item.isResult ? .primary : .secondary).fixedSize()
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: Words

struct Side { var name: String, short: String, score: String?, detail: String?, strong: Bool }

extension F1Card {
    func surname(_ name: String) -> String { name.split(separator: " ").last.map(String.init) ?? name }
}

extension BoardItem {
    var sides: [Side] {
        switch self {
        case .cricket(let match):
            match.teams.indices.map { index in
                let innings = match.innings(of: index), batting = match.batting?.teamIndex == index && !match.ended
                return Side(name: match.teams[index].name, short: match.teams[index].short, score: innings.isEmpty ? nil : innings.map(\.score).joined(separator: " & "),
                            detail: innings.isEmpty ? (match.started ? "Yet to bat" : nil) : batting ? innings.last.map { "\($0.oversText) ov" } : nil, strong: batting)
            }
        case .football(let score):
            [(score.match.home, score.home, score.homeIsMine), (score.match.away, score.away, score.awayIsMine)].map { Side(name: $0.name, short: $0.short, score: $1.map(String.init), detail: nil, strong: $2) }
        case .game(let score): [(score.game.home, score.homeIsMine), (score.game.away, score.awayIsMine)].map { Side(name: $0.name, short: $0.short, score: $0.score.map(String.init), detail: nil, strong: $1) }
        case .session(let session): [Side(name: session.country, short: session.country, score: nil, detail: nil, strong: false)]
        }
    }
    var isResult: Bool { switch self { case .cricket(let match): match.ended; case .football(let score): score.isFinished; case .game(let score): score.isFinished; case .session: false } }
    var shortTitle: String { if case .game(let score) = self { "\(score.game.home.nick) v \(score.game.away.nick)" } else { title } }
    var codes: String { if case .session = self { title } else { sides.map(\.short).joined(separator: " v ") } }
    var title: String { if case .session(let session) = self { session.meetingName } else { sides.map(\.name).joined(separator: " v ") } }
    var competition: String {
        switch self {
        case .cricket(let match): match.title + (match.isWomen ? ", women" : "") + (match.league.flatMap(Catalogue.entry).map { " · \($0.short)" } ?? "")
        case .football(let score): score.match.competition
        case .game(let score): score.game.note.isEmpty ? Catalogue.entry(score.game.league)?.name ?? "" : score.game.note
        case .session(let session): "\(session.name) · \(session.circuit)"
        }
    }
    /// The state of play, or the result.
    var note: String {
        switch self {
        case .cricket(let match): match.status
        case .football(let score): score.isFinished ? "\(score.match.competition) · Full time" : [score.clock, score.note].compactMap { $0 }.joined(separator: " · ")
        case .game(let score): score.isFinished ? "\(competition) · \(score.game.clockText)" : [score.game.clockText, score.isFromSlowSource || score.game.phase != .playing ? score.note : nil].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
        case .session: ""
        }
    }
    func start(_ now: Date) -> String {
        let isKnown = switch self { case .football(let score): score.match.timeConfirmed; case .game(let score): score.game.timeConfirmed; default: true }
        if !isKnown { return "\(When.day(date, now: now)), time TBC" }
        return date <= now ? "Due to start, \(When.time(date))" : When.full(date, now: now)
    }
}

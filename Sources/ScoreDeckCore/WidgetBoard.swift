import Foundation

extension AppData {
    /// Leaves out ESPN's scores for unfinished matches when the owner has turned ESPN off.
    public var allowingForESPNSwitch: AppData {
        guard usesESPN == false else { return self }
        var data = self
        data.cricketCards = cricketCards?.filter { $0.value.value.state == .over }
        data.footballCards = footballCards?.filter { $0.value.value.state == .over }
        data.f1Live = nil
        data.forgetESPNGameScores()
        return data
    }
}

/// What one copy of the widget was set to show.
public struct WidgetChoice: Hashable, Sendable {
    public enum Order: String, Sendable { case mine, closest, latest }
    public enum Idle: String, Sendable { case next, result, table }
    /// One sport, or nil for all of them.
    public var sport: Sport?
    /// Only these follows, by id. Nil for all of them. Being chosen here also overrides being kept off Overview.
    public var only: Set<String>?
    public var order: Order
    public var idle: Idle
    public init(sport: Sport? = nil, only: Set<String>? = nil, order: Order = .mine, idle: Idle = .next) { self.sport = sport; self.only = only; self.order = order; self.idle = idle }

    /// The same scores, as if only the chosen things were followed.
    func applied(to data: AppData) -> AppData {
        guard sport != nil || only != nil else { return data }
        var data = data
        let kept = data.following.filter { (sport == nil || $0.entry.sport == sport) && (only?.contains($0.id) ?? true) }
        data.follows = kept.map { following in
            var follow = following.follow
            if only != nil { follow.overview = true }
            return follow
        }
        // A sport that is followed but kept off Overview would leave an empty widget.
        if sport != nil, !data.follows.contains(where: \.overview) { for index in data.follows.indices { data.follows[index].overview = true } }
        return data
    }
}

/// The top of a league or championship, for a widget with nothing live.
public struct WidgetTable: Sendable {
    public struct Row: Sendable, Identifiable {
        public var id: Int { position }
        public var position: Int, name: String, short: String, points: String
        public var isMine: Bool
        public var picture: Picture
    }
    public enum Picture: Sendable { case cricket(CricketTeam), football(FootballTeam), team(String), driver(team: String) }
    public var title: String
    public var rows: [Row]

    /// The table of the first follow that has one.
    init?(_ data: AppData) {
        for entry in data.following.map(\.entry) {
            let league = entry.kind == .league ? entry : entry.league.flatMap(Catalogue.entry)
            if entry.sport == .formula1, entry.kind == .team, let standings = data.f1Season?.value.constructors, !standings.rows.isEmpty {
                title = "\(standings.season) teams"
                rows = standings.rows.map { Row(position: $0.position, name: $0.name, short: $0.name, points: $0.points, isMine: data.isMine(racing: $0.name), picture: .driver(team: $0.name)) }
                return
            }
            if entry.sport == .formula1, let standings = data.f1Season?.value.drivers, !standings.rows.isEmpty {
                title = "\(standings.season) drivers"
                rows = standings.rows.map { Row(position: $0.position, name: $0.name, short: $0.name.split(separator: " ").last.map(String.init) ?? $0.name, points: $0.points, isMine: data.isMine(racing: $0.detail), picture: .driver(team: $0.detail)) }
                return
            }
            if let league, let table = data.gameTables?[league.id]?.value, !table.isEmpty {
                // Each half of the league has its own order, so show the half the team is in.
                let group = entry.group ?? table[0].group
                title = "\(league.name) \(group.replacing("ern", with: ""))"
                rows = table.filter { $0.group == group }.map { row in Row(position: row.seed, name: row.name, short: row.short, points: "\(row.won)-\(row.lost)", isMine: data.follows.contains { $0.id == row.team }, picture: .team(row.team)) }
                return
            }
            if let league, let code = league.code, let table = data.footballTables[code]?.value, !table.isEmpty {
                title = league.name
                rows = table.map { Row(position: $0.position, name: $0.team.name, short: $0.team.short, points: "\($0.points)", isMine: data.isMine($0.team), picture: .football($0.team)) }
                return
            }
            if let league, let table = data.cricketTables[league.id]?.value.rows, !table.isEmpty {
                title = league.name
                rows = table.enumerated().map { Row(position: $0.offset + 1, name: $0.element.team, short: $0.element.short, points: "\($0.element.points)", isMine: data.isMine(cricketer: $0.element.team), picture: .cricket(CricketTeam(name: $0.element.team, short: $0.element.short, image: $0.element.image))) }
                return
            }
        }
        return nil
    }
    /// The top, or the part of the table around the followed team when it is further down.
    public func top(_ count: Int) -> [Row] {
        guard let mine = rows.firstIndex(where: \.isMine), mine >= count else { return Array(rows.prefix(count)) }
        let start = min(mine - count / 2, rows.count - count)
        return Array(rows[max(0, start)..<min(rows.count, max(0, start) + count)])
    }
}

/// What the widgets show at one moment. macOS decides when a widget may read the cache again,
/// so several of these are made from one reading and each must be honest about the score's age.
public struct WidgetBoard: Sendable {
    public enum Freshness: Sendable { case live, delayed, old }

    public let now: Date
    public let on: [BoardItem]
    public let next: [BoardItem]
    public let latest: BoardItem?
    public let session: F1Session?
    public let results: [BoardItem]
    /// Only made when this widget shows a table.
    public let table: WidgetTable?
    public let choice: WidgetChoice
    private let board: Board

    public init(_ data: AppData, now: Date, readAt: Date? = nil, choice: WidgetChoice = WidgetChoice()) {
        let data = choice.applied(to: data.allowingForESPNSwitch), board = Board(data, now: now, scoresAt: readAt)
        self.board = board
        self.choice = choice
        self.now = now
        on = switch choice.order {
        case .mine: board.onNow
        case .closest: board.onNow.map { ($0, $0.progress(now)) }.sorted { $0.1 > $1.1 }.map(\.0)
        case .latest: board.onNow.sorted { $0.date > $1.date }
        }
        // With only Formula 1 to show, its next sessions are the fixtures.
        let isF1 = !data.follows.isEmpty && data.following.allSatisfy { $0.entry.sport == .formula1 }
        next = isF1 ? board.nextSession == nil ? [] : (data.f1Sessions?.value ?? []).filter { !$0.cancelled && $0.start > now }.prefix(6).map(BoardItem.session) : Array(board.upcomingMatches.prefix(6))
        results = board.results(6)
        latest = results.first
        session = isF1 ? nil : board.nextSession
        table = choice.idle == .table ? WidgetTable(data) : nil
    }

    public var isEmpty: Bool { lead == nil && latest == nil && table == nil }
    /// Nothing that was chosen for this widget is followed any more.
    public var hasNoFollows: Bool { board.data.follows.isEmpty }
    /// The small widget: a match in progress, else whatever starts next in any sport.
    public var lead: BoardItem? { on.first ?? (next + sessionItem).min { $0.date < $1.date } }
    /// The medium widget: matches in progress, then fixtures. Formula 1 only fills a gap.
    public func matches(_ limit: Int) -> [BoardItem] { Array((on + next + sessionItem).prefix(limit)) }
    private var sessionItem: [BoardItem] { session.map { [.session($0)] } ?? [] }

    /// When the score on show was fetched.
    public func updated(_ item: BoardItem) -> Date? {
        switch item { case .cricket(let match): board.data.cricketUpdated(match); case .football(let score): score.updated; case .game(let score): score.game.hasScore ? score.updated : nil; case .session(let session): positions(session)?.fetchedAt }
    }
    /// Who is where in a Formula 1 session, from ESPN.
    public func positions(_ session: F1Session) -> Cached<F1Card>? {
        board.data.f1Live.flatMap { $0.value.session.id == session.id && $0.value.state == .playing && !$0.value.order.isEmpty ? $0 : nil }
    }
    /// LIVE needs a quick source and a score less than five minutes old at the moment on show.
    public func freshness(_ item: BoardItem) -> Freshness {
        switch item {
        case .cricket(let match):
            if board.isLive(match) { return .live }
            return board.isDelayed(match) && board.data.leadingCard(match.id) == nil ? .delayed : .old
        case .football(let score):
            if score.isFromSlowSource { return .delayed }
            return score.isLive && score.updated.map { now.timeIntervalSince($0) < 5 * 60 } == true ? .live : .old
        case .game(let score): return score.isFromSlowSource ? .delayed : score.isLive ? .live : .old
        case .session(let session): return positions(session).map { now.timeIntervalSince($0.fetchedAt) < 5 * 60 } == true ? .live : .old
        }
    }

    // MARK: Timeline

    /// The moments when the words on a widget change: each minute of a score's age, the end of LIVE, starts, finishes and midnight.
    public static func moments(_ data: AppData, from now: Date, choice: WidgetChoice = WidgetChoice()) -> [Date] {
        let board = WidgetBoard(data, now: now, choice: choice), hour = 3600.0
        var dates: [Date] = []
        let updates = board.on.prefix(3).compactMap(board.updated)
        dates += updates.map { $0.addingTimeInterval(5 * 60) } // LIVE ends exactly on time for each match
        // One set of ticks serves both matches. A widget stores a picture for every moment, so they thin out as the score ages.
        if let first = updates.min() {
            dates += (1...30).map { first.addingTimeInterval(Double($0) * 60) }
            dates += (7...12).map { first.addingTimeInterval(Double($0) * 300) }
            dates += (2...12).map { first.addingTimeInterval(Double($0) * hour) }
        }
        dates += (board.next.map(\.date) + [board.session?.start, board.session?.end].compactMap { $0 })
        for item in board.on { if case .session(let session) = item { dates.append(session.end) } }
        dates.append(Calendar.ist.startOfDay(for: now.addingTimeInterval(24 * hour)))
        return [now] + Set(dates).filter { $0 > now && $0 <= now.addingTimeInterval(24 * hour) }.sorted()
    }
    /// When to ask macOS for another reading. It may come later than this.
    public static func nextReading(_ data: AppData, from now: Date, choice: WidgetChoice = WidgetChoice()) -> Date {
        let board = WidgetBoard(data, now: now, choice: choice)
        let usual = now.addingTimeInterval(board.on.isEmpty ? 3600 : 15 * 60)
        guard let start = (board.next.map(\.date) + [board.session?.start].compactMap { $0 }).filter({ $0 > now }).min() else { return usual }
        return min(usual, max(start.addingTimeInterval(120), now.addingTimeInterval(5 * 60)))
    }
}

extension BoardItem {
    /// How much of a match has been played, from 0 to 1, so that different sports can be compared.
    func progress(_ now: Date) -> Double {
        let elapsed = max(0, now.timeIntervalSince(date))
        switch self {
        case .cricket(let match):
            let length: Double = match.format == .odi ? 50 : 20
            guard match.format != .test, let innings = match.innings.last else { return min(1, elapsed / match.format.longestSpan) }
            // A chase is nearer its end than its overs say when the wickets or the runs run out first.
            let used = max(min(1, innings.overs / length), Double(innings.wickets) / 10)
            guard match.innings.count > 1 else { return used / 2 }
            let target = Double(match.innings[0].runs + 1)
            return 0.5 + max(used, min(1, Double(innings.runs) / target)) / 2
        case .football(let score):
            if let minute = score.clock.flatMap({ Int($0.prefix { $0.isNumber }) }) { return min(1, Double(minute) / 95) }
            return score.clock == "Half-time" ? 0.5 : min(1, elapsed / (115 * 60))
        case .game(let score): return score.game.progress
        case .session(let session): return min(1, elapsed / max(1, session.end.timeIntervalSince(session.start)))
        }
    }
}

/// Decides when the app asks macOS to redraw the widgets. Goals, wickets, quarters, starts and finishes go at once.
/// Runs, baskets and the clock go once a minute while a score is live, and a slow source's scores every ten minutes.
public struct WidgetWatch: Sendable {
    private var shown: [String] = []
    private var asked = Date.distantPast
    public init() {}

    public mutating func needsRedraw(_ data: AppData, now: Date) -> Bool {
        let board = WidgetBoard(data, now: now)
        func line(_ item: BoardItem) -> String {
            switch item {
            case .cricket(let match): "\(match.id) \(match.start) \(match.atStumps) \(match.ended) \(match.innings.map(\.wickets))"
            case .football(let score): "\(score.match.id) \(score.match.kickoff) \(score.home ?? -1) \(score.away ?? -1) \(score.isFinished) \(score.clock == "Half-time")"
            case .game(let score): "\(score.id) \(score.game.start) \(score.game.phase) \(score.game.period) \(score.game.isBreak)"
            case .session(let session): "\(session.id) \(session.start) \(board.positions(session)?.value.order.prefix(3).joined() ?? "")"
            }
        }
        let new = board.on.map { "on " + line($0) } + board.next.map(line) + [board.latest.map(line) ?? "", board.session.map { line(.session($0)) } ?? "", "\(data.usesESPN ?? true)"]
        // The app looks every 15 seconds, so 55 means once a minute.
        let wait: TimeInterval = board.on.contains { board.freshness($0) == .live } ? 55 : 10 * 60
        guard new != shown || (!board.on.isEmpty && now.timeIntervalSince(asked) >= wait) else { return false }
        shown = new
        asked = now
        return true
    }
}

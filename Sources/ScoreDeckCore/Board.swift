import Foundation

public enum Sport: String, CaseIterable, Codable, Identifiable, Sendable {
    case cricket = "Cricket", football = "Football", basketball = "Basketball", formula1 = "Formula 1"
    public var id: String { rawValue }
    public var symbol: String { switch self { case .cricket: "cricket.ball"; case .football: "soccerball"; case .basketball: "basketball"; case .formula1: "flag.checkered" } }
}

/// A football match with the best score available from any source.
public struct FootballScore: Sendable, Identifiable {
    public var id: String { match.id }
    public var match: FootballMatch
    /// Whether each side is a club the user follows.
    public var homeIsMine = false
    public var awayIsMine = false
    public var home: Int?
    public var away: Int?
    public var isLive = false
    public var isFinished = false
    /// The score is from football-data.org, whose free scores run late.
    public var isFromSlowSource = false
    public var clock: String?
    public var events: [FootballEvent] = []
    public var updated: Date?
    public var note: String?
    public var hasScore: Bool { home != nil && away != nil }
    /// "4–3 on penalties"
    public var pens: String? { match.homePens.flatMap { home in match.awayPens.map { "\(home)–\($0) on penalties" } } }
}

/// A match that can be opened for its scorecard or line-ups.
public enum MatchRoute: Hashable, Sendable { case cricket(String), football(String), game(String) }

public enum BoardItem: Identifiable, Sendable {
    case cricket(CricketMatch), football(FootballScore), game(GameScore), session(F1Session)
    public var id: String { switch self { case .cricket(let m): m.id; case .football(let f): f.match.id; case .game(let g): g.id; case .session(let s): "f1-\(s.id)" } }
    public var date: Date { switch self { case .cricket(let m): m.start; case .football(let f): f.match.kickoff; case .game(let g): g.game.start; case .session(let s): s.start } }
    public var route: MatchRoute? { switch self { case .cricket(let m): .cricket(m.id); case .football(let f): .football(f.match.id); case .game(let g): .game(g.id); case .session: nil } }
    public var sport: Sport { switch self { case .cricket: .cricket; case .football: .football; case .game: .basketball; case .session: .formula1 } }
}

/// What is on, what is next and what has finished. The app and the widgets both ask here, so they always agree.
public struct Board: Sendable {
    public let data: AppData
    public let now: Date
    /// When the data was read. A widget draws future moments from one reading, and the passing of time must not swap a score for one from a slower source.
    public let scoresAt: Date
    public init(_ data: AppData, now: Date, scoresAt: Date? = nil) { self.data = data; self.now = now; self.scoresAt = scoresAt ?? now }

    // MARK: Cricket

    public var cricketMatches: [CricketMatch] { data.cricket(now) }
    public var cricketOn: [CricketMatch] {
        cricketMatches.filter { $0.inProgress(now) }.map { ($0, rank(data.covering($0))) }.sorted { ($0.1, $0.0.start) < ($1.1, $1.0.start) }.map(\.0)
    }
    /// The place of the first follow that covers a match. Follows kept off Overview come last.
    private func rank(_ covering: [Following]) -> Int {
        let first = covering.first { $0.follow.overview } ?? covering.first
        let place = data.follows.firstIndex { $0.id == first?.id } ?? data.follows.count
        return first?.follow.overview == true ? place : 1000 + place
    }
    /// LIVE needs a match in progress and a fresh score from ESPN. CricketData's can be half an hour old when it arrives.
    public func isLive(_ match: CricketMatch) -> Bool {
        guard match.inProgress(now), !match.atStumps, let card = data.leadingCard(match.id) else { return false }
        return now.timeIntervalSince(card.fetchedAt) < 5 * 60
    }
    /// In progress, but the score may be old.
    public func isDelayed(_ match: CricketMatch) -> Bool {
        match.inProgress(now) && !match.atStumps && !isLive(match) && (data.cricketUpdated(match).map { now.timeIntervalSince($0) < 3600 } ?? false)
    }

    // MARK: Football

    public func score(_ match: FootballMatch, fetched: Date?) -> FootballScore {
        var result = FootballScore(match: match, homeIsMine: data.isMine(match.home), awayIsMine: data.isMine(match.away), home: match.homeScore, away: match.awayScore, updated: fetched)
        result.isFinished = match.phase == .finished
        if let card = data.footballCards?[match.id], card.value.state != .before {
            result.events = card.value.events
            if !result.isFinished, card.value.state == .over || scoresAt.timeIntervalSince(card.fetchedAt) < 5 * 60 {
                (result.home, result.away) = (card.value.home.score, card.value.away.score)
                result.updated = card.fetchedAt
                result.isFinished = card.value.state == .over
                result.isLive = card.value.state == .playing && now.timeIntervalSince(card.fetchedAt) < 5 * 60
                result.clock = card.value.isHalfTime ? "Half-time" : card.value.clock
                return result
            }
            if result.isFinished { return result }
        }
        if let live = data.pitchLive?[match.id] {
            result.events = live.value.events
            if !result.isFinished, live.value.homeScore != nil, live.value.status != "not_started" {
                let snapshot = live.value.snapshotAt ?? live.fetchedAt
                (result.home, result.away) = (live.value.homeScore, live.value.awayScore)
                result.updated = snapshot
                result.isFinished = live.value.status == "finished"
                result.isLive = live.value.live && now.timeIntervalSince(snapshot) < 5 * 60
                result.clock = live.value.period == "HT" ? "Half-time" : live.value.clock
                return result
            }
        }
        let recent = fetched.map { now.timeIntervalSince($0) < 15 * 60 } ?? false
        if match.phase == .live || match.phase == .halfTime {
            result.isLive = recent && match.inWindow(now)
            result.isFromSlowSource = true
            result.note = match.phase == .halfTime ? "Half-time" : "Score may be delayed"
        } else if match.phase == .scheduled, match.inWindow(now) {
            result.note = match.source != .footballData ? "In progress. No free live score for this cup." : "Waiting for the score"
        } else if match.phase == .postponed { result.note = "Postponed" }
        return result
    }
    /// Matches of followed clubs, and of followed leagues that are on Overview.
    public var football: [FootballScore] {
        data.allFootball.filter { data.covering($0.match).contains { $0.entry.kind == .team || $0.follow.overview } }.map { score($0.match, fetched: $0.fetched) }
    }
    public func footballScore(_ id: String) -> FootballScore? { data.allFootball.first { $0.match.id == id }.map { score($0.match, fetched: $0.fetched) } }
    public var footballOn: [FootballScore] {
        football.filter { $0.match.inWindow(now) && !$0.isFinished }.map { ($0, rank(data.covering($0.match))) }.sorted { ($0.1, $0.0.match.kickoff) < ($1.1, $1.0.match.kickoff) }.map(\.0)
    }
    public var footballNext: [FootballScore] { football.filter { $0.match.kickoff > now && $0.match.phase == .scheduled } }
    public var footballResults: [FootballScore] { football.filter { $0.isFinished && $0.hasScore }.reversed() }
    /// The rest of the week in the competitions on show.
    public var otherFootball: [FootballScore] {
        let shown = Set(football.map(\.id)), names = Set(data.footballCodes.compactMap { Catalogue.league(code: $0)?.name })
        return (data.leagueMatches?.value ?? []).filter { !shown.contains($0.id) && names.contains($0.competition) && $0.kickoff > now - 86400 }.map { score($0, fetched: data.leagueMatches?.fetchedAt) }
    }

    // MARK: Basketball

    public func score(_ game: Cached<Game>) -> GameScore {
        let value = game.value, isSlow = value.source != .espn && value.phase == .playing
        let note: String? = value.phase == .postponed ? "Postponed" : value.phase == .scheduled && value.inWindow(now) ? "Waiting for the score" : isSlow ? "Score may be delayed" : value.note.isEmpty ? nil : value.note
        return GameScore(game: value, updated: game.fetchedAt, homeIsMine: data.follows.contains { $0.id == value.home.team }, awayIsMine: data.follows.contains { $0.id == value.away.team },
                         isLive: value.phase == .playing && !isSlow && now.timeIntervalSince(game.fetchedAt) < 5 * 60, isFromSlowSource: isSlow, note: note)
    }
    /// Every known game, earliest first.
    public var allGames: [GameScore] { (data.games ?? [:]).values.map(score).sorted { ($0.game.start, $0.id) < ($1.game.start, $1.id) } }
    public func gameScore(_ id: String) -> GameScore? { data.game(id).map(score) }
    /// Games of followed teams, and of followed leagues that are on Overview.
    public var games: [GameScore] { allGames.filter { data.covering($0.game).contains { $0.entry.kind == .team || $0.follow.overview } } }
    public var gamesOn: [GameScore] { games.filter { $0.game.inWindow(now) }.map { ($0, rank(data.covering($0.game))) }.sorted { ($0.1, $0.0.game.start, $0.0.id) < ($1.1, $1.0.game.start, $1.0.id) }.map(\.0) }
    private var gamesNext: [GameScore] { games.filter { $0.game.phase == .scheduled && $0.game.start > now } }
    private var gameResults: [GameScore] { games.filter { $0.isFinished && $0.game.hasScore }.reversed() }

    // MARK: Formula 1

    public var weekends: [F1Weekend] { OpenF1Provider.weekends(data.f1Sessions?.value ?? []) }
    public var nextWeekend: F1Weekend? { weekends.first { $0.end > now && !$0.isTesting } }
    /// Nil when Formula 1 is not followed or is kept off Overview.
    private var f1: Following? { data.following.first { $0.entry.sport == .formula1 && $0.follow.overview } }
    public var sessionOn: F1Session? { f1 == nil ? nil : data.f1Sessions?.value.first { !$0.cancelled && $0.start <= now && $0.end > now } }
    public var nextSession: F1Session? { f1 == nil ? nil : data.f1Sessions?.value.first { !$0.cancelled && $0.start > now } }

    // MARK: One team or league

    /// Every known match of one team or league, earliest first.
    public func matches(of entry: CatalogueEntry) -> [BoardItem] {
        switch entry.sport {
        case .cricket: cricketMatches.filter(entry.plays).map(BoardItem.cricket).sorted { $0.date < $1.date }
        case .football: data.allFootball.filter { entry.plays($0.match) }.map { .football(score($0.match, fetched: $0.fetched)) }.sorted { $0.date < $1.date }
        case .basketball: allGames.filter { entry.plays($0.game) }.map(BoardItem.game)
        case .formula1: (data.f1Sessions?.value ?? []).filter { !$0.cancelled && !$0.isTesting }.map(BoardItem.session)
        }
    }
    public func isOn(_ item: BoardItem) -> Bool {
        switch item {
        case .cricket(let match): match.inProgress(now)
        case .football(let score): score.match.inWindow(now) && !score.isFinished
        case .game(let score): score.game.inWindow(now)
        case .session(let session): session.start <= now && session.end > now
        }
    }
    public func isNext(_ item: BoardItem) -> Bool {
        switch item {
        case .cricket(let match): !match.ended && !match.inProgress(now) && match.start > now.addingTimeInterval(-3600)
        case .football(let score): score.match.kickoff > now && score.match.phase == .scheduled
        case .game(let score): score.game.start > now && score.game.phase == .scheduled
        case .session(let session): session.start > now
        }
    }

    // MARK: Combined

    public var onNow: [BoardItem] {
        var items = cricketOn.map { (BoardItem.cricket($0), rank(data.covering($0))) } + footballOn.map { (BoardItem.football($0), rank(data.covering($0.match))) } + gamesOn.map { (BoardItem.game($0), rank(data.covering($0.game))) }
        if let sessionOn { items.append((.session(sessionOn), rank([f1].compactMap { $0 }))) }
        return items.filter { $0.1 < 1000 }.sorted { ($0.1, $0.0.date) < ($1.1, $1.0.date) }.map(\.0)
    }
    private func covering(_ item: BoardItem) -> [Following] { switch item { case .cricket(let match): data.covering(match); case .football(let score): data.covering(score.match); case .game(let score): data.covering(score.game); case .session: [] } }
    /// Leaves out what is kept off Overview, and all but the nearest few of a league's matches, so a full weekend cannot crowd out the rest.
    private func balanced(_ items: [BoardItem]) -> [BoardItem] {
        // One league with nothing beside it has nobody to crowd out.
        if data.following.count(where: \.follow.overview) == 1 { return items.filter { item in covering(item).contains(where: \.follow.overview) } }
        var shown: [String: Int] = [:]
        return items.filter { item in
            let wanted = covering(item).filter(\.follow.overview)
            if wanted.contains(where: { $0.entry.kind == .team }) { return true }
            guard let league = wanted.first else { return false }
            shown[league.id, default: 0] += 1
            return shown[league.id]! <= 3
        }
    }
    /// The next few fixtures across all sports, in time order. F1 shows one session so it cannot crowd out matches.
    public func upcoming(_ limit: Int) -> [BoardItem] {
        // With room for only one, it is simply the earliest.
        let matches = upcomingMatches.prefix(nextSession == nil ? limit : max(1, limit - 1))
        return Array((matches + [nextSession.map(BoardItem.session)].compactMap { $0 }).sorted { $0.date < $1.date }.prefix(limit))
    }
    public var upcomingMatches: [BoardItem] {
        let cricket = cricketMatches.filter { !$0.ended && !$0.inProgress(now) && $0.start > now.addingTimeInterval(-3600) }.map(BoardItem.cricket)
        return balanced((cricket + footballNext.map(BoardItem.football) + gamesNext.map(BoardItem.game)).sorted { $0.date < $1.date })
    }
    public func results(_ limit: Int) -> [BoardItem] {
        let cricket = cricketMatches.filter { $0.ended && !$0.innings.isEmpty }.map(BoardItem.cricket)
        return Array(balanced((cricket + footballResults.map(BoardItem.football) + gameResults.map(BoardItem.game)).sorted { $0.date > $1.date }).prefix(limit))
    }
}

extension BoardItem {
    public var isResult: Bool {
        switch self {
        case .cricket(let match): match.ended && !match.innings.isEmpty
        case .football(let score): score.isFinished && score.hasScore
        case .game(let score): score.isFinished && score.game.hasScore
        case .session: false
        }
    }
    /// How a finished match went for one team. Nil when it was abandoned or the result is not known.
    public func outcome(for team: CatalogueEntry) -> Outcome? {
        guard isResult, team.kind == .team else { return nil }
        switch self {
        case .football(let score):
            guard let home = score.home, let away = score.away else { return nil }
            if home == away {
                // A shoot-out decides who goes through, which is what people remember.
                guard let mine = score.match.homePens, let theirs = score.match.awayPens, mine != theirs else { return .draw }
                return (Catalogue.club(score.match.home)?.id == team.id) == (mine > theirs) ? .win : .loss
            }
            return (Catalogue.club(score.match.home)?.id == team.id) == (home > away) ? .win : .loss
        case .cricket(let match):
            let status = match.status
            if ["tied", "drawn"].contains(where: { status.localizedCaseInsensitiveContains($0) }), !status.localizedCaseInsensitiveContains(" won") { return .draw }
            // "India Women won by 5 wkts", "IND won by 20 runs" or "IND Women won by 80 runs".
            guard let won = status.range(of: " won", options: .caseInsensitive) else { return nil }
            func key(_ name: String) -> String { Catalogue.plain(name.replacing(" Women", with: "").replacing(" (Men)", with: "")) }
            let winner = key(String(status[..<won.lowerBound]))
            guard let side = match.teams.first(where: { key($0.name) == winner || key($0.short) == winner || ($0.name.hasSuffix(" Women") && key($0.short) == winner + "w") }) else { return nil }
            return team.isTeam(side.name) ? .win : .loss
        case .game(let score):
            guard let home = score.game.home.score, let away = score.game.away.score, score.game.has(team.id) else { return nil }
            return (score.game.home.team == team.id) == (home > away) ? .win : .loss
        case .session: return nil
        }
    }
}

public enum Outcome: String, Sendable { case win = "W", draw = "D", loss = "L" }

/// All visible times are in Indian Standard Time.
public enum When {
    private static func style(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_IN"); f.timeZone = Calendar.ist.timeZone; f.dateFormat = format
        return f
    }
    private static let clock = { let f = style("h:mm a"); f.amSymbol = "AM"; f.pmSymbol = "PM"; return f }()
    private static let shortDay = style("EEE d MMM")
    private static let yearDay = style("d MMM yyyy")

    public static func time(_ date: Date) -> String { clock.string(from: date) }
    public static func day(_ date: Date, now: Date) -> String {
        let cal = Calendar.ist
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: date)).day ?? 0
        switch days {
        case 0: return "Today"
        case 1: return "Tomorrow"
        case -1: return "Yesterday"
        default: return abs(days) > 300 ? yearDay.string(from: date) : shortDay.string(from: date)
        }
    }
    public static func full(_ date: Date, now: Date) -> String { "\(day(date, now: now)), \(time(date))" }
    public static func ago(_ date: Date, now: Date) -> String {
        let minutes = Int(max(0, now.timeIntervalSince(date)) / 60)
        if minutes < 1 { return "Updated just now" }
        if minutes < 60 { return "Updated \(minutes) min ago" }
        if minutes < 24 * 60 { return "Updated \(minutes / 60) hr ago" }
        return "Updated \(day(date, now: now))"
    }
    /// When a story was published. The day is left out under a heading that names it.
    public static func since(_ date: Date, now: Date, showsDay: Bool) -> String {
        let minutes = Int(max(0, now.timeIntervalSince(date)) / 60)
        if minutes < 1 { return "just now" }
        if minutes < 60 { return "\(minutes) min ago" }
        if minutes < 6 * 60 { return "\(minutes / 60) hr ago" }
        return showsDay ? full(date, now: now) : time(date)
    }
    public static func until(_ date: Date, now: Date) -> String {
        let minutes = Int(max(0, date.timeIntervalSince(now)) / 60)
        if minutes < 60 { return "in \(max(1, minutes)) min" }
        if minutes < 48 * 60 { return "in \(minutes / 60) hr" }
        let days = Calendar.ist.dateComponents([.day], from: Calendar.ist.startOfDay(for: now), to: Calendar.ist.startOfDay(for: date)).day ?? 0
        return "in \(days) days"
    }
}

extension Array where Element == BoardItem {
    /// Split by day in India, in the order given.
    public func byDay(now: Date) -> [(day: String, items: [BoardItem])] {
        var days: [(day: String, items: [BoardItem])] = []
        for item in self {
            let day = When.day(item.date, now: now)
            if days.last?.day == day { days[days.count - 1].items.append(item) } else { days.append((day, [item])) }
        }
        return days
    }
}

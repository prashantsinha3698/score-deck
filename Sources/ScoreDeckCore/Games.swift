import Foundation

/// A game played in quarters against the clock, from whichever source knows it best. Basketball first; other American sports have the same shape.
public struct Game: Codable, Hashable, Sendable, Identifiable {
    public enum Phase: String, Codable, Sendable { case scheduled, playing, finished, postponed }
    public enum Source: String, Codable, Sendable { case espn, ballDontLie }
    public struct Side: Codable, Hashable, Sendable {
        /// The catalogue's id.
        public var team: String
        public var name: String
        public var short: String
        public var score: Int? = nil
        /// Points in each quarter. Empty when they are not known.
        public var periods: [Int] = []
        /// Won and lost this season: "11-16".
        public var record = ""
        /// "Lakers"
        public var nick: String { Catalogue.entry(team)?.nick ?? name }
    }
    public var id: String
    /// The catalogue's id for the league.
    public var league: String
    public var source: Source
    /// ESPN's number for it.
    public var event: String? = nil
    public var start: Date
    public var timeConfirmed = true
    public var phase: Phase
    /// 1 to 4, then 5 for the first overtime.
    public var period: Int
    /// What is left of the period: "4:21" or "12.8".
    public var clock: String
    /// Between two periods.
    public var isBreak: Bool
    public var home: Side
    public var away: Side
    public var venue = ""
    /// "NBA Cup final"
    public var note = ""
    public var isPostseason = false
    /// Who led last, so that a tie on the way does not hide a change of lead.
    var homeLedLast: Bool? = nil

    init(league: String, source: Source, start: Date, phase: Phase, period: Int = 0, clock: String = "", isBreak: Bool = false, home: Side, away: Side) {
        // Two teams meet once a day at most, so this names the same game whichever service it came from.
        id = "\(league.split(separator: "/").last ?? "")-\(ESPNProvider.day(start))-\(away.short)-\(home.short)"
        self.league = league; self.source = source; self.start = start; self.phase = phase; self.period = period; self.clock = clock; self.isBreak = isBreak; self.home = home; self.away = away
    }

    /// The day in New York, which is how every service files a game: "20261218".
    public var day: String { ESPNProvider.day(start) }
    public var hasScore: Bool { home.score != nil && away.score != nil }
    public var overtimes: Int { max(0, period - 4) }
    /// "Q3 4:21", "Half-time", "Final, overtime".
    public var clockText: String {
        let name = overtimes == 0 ? "Q\(period)" : overtimes == 1 ? "OT" : "\(overtimes)OT"
        switch phase {
        case .scheduled: return ""
        case .postponed: return "Postponed"
        case .finished: return "Final" + (overtimes == 0 ? "" : overtimes == 1 ? ", overtime" : ", \(overtimes) overtimes")
        case .playing: return isBreak ? (period == 2 ? "Half-time" : "End of \(name)") : "\(name) \(clock)".trimmingCharacters(in: .whitespaces)
        }
    }
    /// Seconds left in the period.
    var secondsLeft: Double? { Self.seconds(clock) }
    static func seconds(_ clock: String) -> Double? {
        let parts = clock.split(separator: ":").map { Double($0) }
        guard !parts.isEmpty, !parts.contains(nil) else { return nil }
        return parts.reduce(0) { $0 * 60 + $1! }
    }
    /// Seconds played when a period's clock shows this.
    static func played(period: Int, left: Double) -> Double { period <= 4 ? Double(period) * 720 - left : 2880 + Double(period - 4) * 300 - left }
    /// How much has been played, from 0 to 1.
    var progress: Double { phase == .finished ? 1 : period == 0 ? 0 : min(1, max(0, Self.played(period: period, left: isBreak ? 0 : secondsLeft ?? 0) / 2880)) }

    /// The game may be on: it should have started, and nothing says that it has finished.
    public func inWindow(_ now: Date) -> Bool { (phase == .scheduled || phase == .playing) && now >= start && now < start.addingTimeInterval(5 * 3600) }
    public func has(_ team: String) -> Bool { home.team == team || away.team == team }

    /// Whether this reading is from earlier in the game than another one.
    public func isBehind(_ other: Game) -> Bool {
        func place(_ game: Game) -> (Int, Int, Double) { (game.phase == .finished ? 2 : game.phase == .playing ? 1 : 0, game.period, game.isBreak ? 0 : -(game.secondsLeft ?? 720)) }
        return phase != .postponed && other.phase != .postponed && place(self) < place(other)
    }
    /// Adds what an earlier reading knew and this one does not say.
    func filled(from old: Game?) -> Game {
        var new = self
        if let home = home.score, let away = away.score, home != away, phase != .scheduled { new.homeLedLast = home > away } else if let old, phase == .playing { new.homeLedLast = old.homeLedLast }
        guard let old else { return new }
        new.event = event ?? old.event
        if venue.isEmpty { new.venue = old.venue }
        if note.isEmpty { new.note = old.note }
        if home.record.isEmpty { new.home.record = old.home.record }
        if away.record.isEmpty { new.away.record = old.away.record }
        if phase == .playing || phase == .finished, home.periods.isEmpty, away.periods.isEmpty {
            (new.home.periods, new.away.periods) = (periods(home, old.home), periods(away, old.away))
            if new.home.periods.isEmpty || new.away.periods.isEmpty { (new.home.periods, new.away.periods) = ([], []) }
        }
        return new
    }
    /// The push connection sends only the total, so the current quarter is whatever the earlier ones do not explain.
    private func periods(_ now: Side, _ old: Side) -> [Int] {
        guard let score = now.score, period > 0, old.periods.count >= period - 1 else { return [] }
        let done = Array(old.periods.prefix(period - 1)), rest = score - done.reduce(0, +)
        return rest < 0 ? [] : done + [rest]
    }
    /// The same game as if nobody had sent a score.
    var withoutScore: Game {
        var game = self
        game.phase = .scheduled; game.period = 0; game.clock = ""; game.isBreak = false; game.homeLedLast = nil
        (game.home.score, game.away.score, game.home.periods, game.away.periods) = (nil, nil, [], [])
        return game
    }
    /// A season runs from October to June and is named after the year it starts in.
    public static func season(_ now: Date) -> Int { let day = ESPNProvider.day(now); return Int(day.prefix(4))! - (Int(day.dropFirst(4).prefix(2))! < 8 ? 1 : 0) }
}

/// A team's line in a league's table.
public struct GameRow: Codable, Hashable, Sendable, Identifiable {
    public var id: String { team }
    public var team: String, name: String, short: String
    /// "Eastern" or "Western"
    public var group: String
    public var seed: Int, won: Int, lost: Int
    public var percent: String, behind: String, streak: String, lastTen: String

    /// Worked out from results, for when no service gives a table away. The Cup final and the play-offs do not count.
    public static func table(from games: [Game], league: String) -> [GameRow] {
        var runs: [String: [Bool]] = [:]
        for game in games.sorted(by: { $0.start < $1.start }) where game.phase == .finished && !game.isPostseason && game.note != BallDontLieProvider.cupFinal {
            guard let home = game.home.score, let away = game.away.score, home != away else { continue }
            runs[game.home.team, default: []].append(home > away)
            runs[game.away.team, default: []].append(away > home)
        }
        let teams = Catalogue.all.filter { $0.league == league && $0.kind == .team }
        return Dictionary(grouping: teams) { $0.group ?? "" }.sorted { $0.key < $1.key }.flatMap { group, teams -> [GameRow] in
            func share(_ team: CatalogueEntry) -> Double { runs[team.id].map { Double($0.count { $0 }) / Double($0.count) } ?? 0 }
            let order = teams.sorted { (share($1), runs[$1.id]?.count ?? 0, $0.name) < (share($0), runs[$0.id]?.count ?? 0, $1.name) }
            func record(_ team: CatalogueEntry) -> (won: Int, lost: Int) { let run = runs[team.id] ?? []; return (run.count { $0 }, run.count { !$0 }) }
            let top = record(order[0])
            return order.enumerated().map { place, team in
                let run = runs[team.id] ?? [], mine = record(team), last = run.suffix(10)
                let behind = Double(top.won - mine.won + mine.lost - top.lost) / 2, same = run.reversed().prefix { $0 == run.last }.count
                return GameRow(team: team.id, name: team.name, short: team.short, group: group, seed: place + 1, won: mine.won, lost: mine.lost, percent: percent(share(team)),
                               behind: behind == 0 ? "-" : behind == behind.rounded() ? String(Int(behind)) : String(behind), streak: run.last.map { "\($0 ? "W" : "L")\(same)" } ?? "-", lastTen: "\(last.count { $0 })-\(last.count { !$0 })")
            }
        }
    }
    private static func percent(_ share: Double) -> String { let text = String(format: "%.3f", share); return share < 1 ? String(text.dropFirst()) : text }
}

/// Players, team figures and the shape of one game.
public struct GameCard: Codable, Hashable, Sendable {
    public struct Player: Codable, Hashable, Sendable, Identifiable {
        public var id: String, name: String, number: String, position: String
        public var starter: Bool
        public var photo: URL?
        /// By the feed's headings: MIN, PTS, FG, 3PT, FT, REB, AST, STL, BLK, TO, PF, +/-. Empty for someone who did not play.
        public var stats: [String: String]
        public var points: Int { stats["PTS"].flatMap(Int.init) ?? 0 }
    }
    public struct Side: Codable, Hashable, Sendable {
        /// ESPN's number for the team.
        public var id: String
        public var periods: [Int]
        public var figures: [String: String]
        public var players: [Player]
    }
    /// The score after a basket, and the seconds played.
    public struct Point: Codable, Hashable, Sendable { public var at: Int, home: Int, away: Int }
    public struct Play: Codable, Hashable, Sendable, Identifiable {
        public var id: String
        /// "Q4 0:12.8"
        public var clock: String
        public var text: String
        public var isHome: Bool?
        /// "108–100" after a basket, home side first.
        public var score: String?
    }
    public var event: String
    public var state: MatchState
    public var home: Side
    public var away: Side
    public var flow: [Point]
    /// The last few, oldest first.
    public var plays: [Play]
}

extension ESPNProvider {
    /// "basketball/nba" is both the catalogue's id and ESPN's path.
    public func games(_ league: String, dates: String) async throws -> [Game] {
        try Self.games(JSON(await http.get(URL(string: "\(Self.site)\(league)/scoreboard?limit=400&dates=\(dates)")!, headers: [:])), league: league)
    }
    public func gameTable(_ league: String) async throws -> [GameRow] {
        try Self.gameTable(JSON(await http.get(URL(string: "https://site.api.espn.com/apis/v2/sports/\(league)/standings")!, headers: [:])), league: league)
    }

    static func games(_ root: JSON, league: String) throws -> [Game] {
        guard case .array(let events) = root["events"] else { throw FetchError.badData }
        return events.compactMap { event in
            let game = event["competitions"][0]
            var result = read(event, status: event["status"], sides: game["competitors"].array, timeValid: game["timeValid"], league: league)
            result?.venue = game["venue"]["fullName"].string ?? ""
            result?.note = occasion(game["notes"][0]["headline"].string)
            result?.isPostseason = event["season"]["type"].int == 3
            return result
        }
    }
    /// The document on the push connection holds the same games in a different shape. Its names of arenas are old or cut short, so they are left out.
    static func pushedGames(_ root: JSON, league: String) throws -> [Game] {
        guard case .array(let events) = root["sports"][0]["leagues"][0]["events"] else { throw FetchError.badData }
        return events.compactMap { event in
            var result = read(event, status: event["fullStatus"], sides: event["competitors"].array, timeValid: event["timeValid"], league: league)
            result?.note = occasion(event["note"].string)
            result?.isPostseason = event["seasonType"].int == 3
            return result
        }
    }
    /// "NBA Cup Championship" is the final, and "NBA Cup - Semifinals" reads better with a comma.
    private static func occasion(_ text: String?) -> String { (text ?? "").replacing("NBA Cup Championship", with: BallDontLieProvider.cupFinal).replacing(" - ", with: ", ") }
    private static func read(_ event: JSON, status: JSON, sides: [JSON], timeValid: JSON, league: String) -> Game? {
        guard let start = start(event), let name = status["type"]["name"].string else { return nil }
        let phase: Game.Phase = switch status["type"]["state"].string {
        case _ where ["POSTPONED", "CANCEL", "FORFEIT"].contains(where: name.contains): .postponed
        case "in": .playing
        case "post": .finished
        default: .scheduled
        }
        func side(_ place: String) -> Game.Side? {
            guard let side = sides.first(where: { $0["homeAway"].string == place }), let id = side["team"]["id"].string ?? side["id"].string, let entry = Catalogue.team(espn: id, league: league) else { return nil }
            let hasPlayed = phase == .playing || phase == .finished
            return Game.Side(team: entry.id, name: entry.name, short: entry.short, score: hasPlayed ? side["score"].int ?? 0 : nil, periods: hasPlayed ? side["linescores"].array.compactMap { ($0["value"].double ?? $0["displayValue"].double).map { Int($0) } } : [],
                             record: side["records"][0]["summary"].string ?? side["record"][0]["summary"].string ?? side["record"].string ?? "")
        }
        guard let home = side("home"), let away = side("away") else { return nil }
        let isBreak = phase == .playing && ["END_PERIOD", "HALFTIME"].contains(where: name.contains)
        var game = Game(league: league, source: .espn, start: start, phase: phase, period: status["period"].int ?? 0, clock: phase == .playing ? status["displayClock"].string ?? "" : "", isBreak: isBreak, home: home, away: away)
        game.event = event["id"].string
        if case .bool(false) = timeValid { game.timeConfirmed = false }
        return game
    }

    static func gameTable(_ root: JSON, league: String) throws -> [GameRow] {
        guard case .array(let groups) = root["children"] else { throw FetchError.badData }
        return groups.flatMap { group in
            group["standings"]["entries"].array.compactMap { row -> GameRow? in
                guard let id = row["team"]["id"].string, let team = Catalogue.team(espn: id, league: league) else { return nil }
                let stats = Dictionary(row["stats"].array.compactMap { stat in stat["name"].string.map { ($0, stat) } }, uniquingKeysWith: { first, _ in first })
                func text(_ name: String) -> String { stats[name]?["displayValue"].string ?? "-" }
                return GameRow(team: team.id, name: team.name, short: team.short, group: team.group ?? "", seed: stats["playoffSeed"]?["value"].int ?? 99, won: stats["wins"]?["value"].int ?? 0, lost: stats["losses"]?["value"].int ?? 0,
                               percent: text("winPercent"), behind: text("gamesBehind"), streak: text("streak"), lastTen: text("Last Ten Games"))
            }.sorted { $0.seed < $1.seed }
        }
    }

    /// The score in a game's own document. It changes together with the plays, sometimes before the league's list does.
    public static func cardGame(_ root: JSON, league: String) -> Game? {
        let game = root["header"]["competitions"][0]
        var result = read(game, status: game["status"], sides: game["competitors"].array, timeValid: root["header"]["timeValid"], league: league)
        result?.event = root["header"]["id"].string
        // Once a game is over this document does not say how many periods it had.
        if let known = result, known.period == 0 { result?.period = known.home.periods.count }
        result?.venue = root["gameInfo"]["venue"]["fullName"].string ?? ""
        result?.note = occasion(root["header"]["gameNote"].string)
        result?.isPostseason = root["header"]["season"]["type"].int == 3
        return result
    }

    public static func gameCard(_ root: JSON) throws -> GameCard {
        let game = root["header"]["competitions"][0]
        guard let event = root["header"]["id"].string, let state = game["status"]["type"]["state"].string.flatMap(MatchState.init) else { throw FetchError.badData }
        func side(_ place: String) throws -> GameCard.Side {
            guard let side = game["competitors"].array.first(where: { $0["homeAway"].string == place }), let id = side["team"]["id"].string else { throw FetchError.badData }
            func mine(_ list: JSON) -> JSON { list.array.first { $0["team"]["id"].string == id } ?? .null }
            let box = mine(root["boxscore"]["players"])["statistics"][0], names = box["names"].array.compactMap(\.string)
            return GameCard.Side(id: id, periods: side["linescores"].array.compactMap { ($0["value"].double ?? $0["displayValue"].double).map { Int($0) } },
                                 figures: Dictionary(mine(root["boxscore"]["teams"])["statistics"].array.compactMap { row in row["name"].string.map { ($0, row["displayValue"].string ?? "") } }, uniquingKeysWith: { $1 }),
                                 players: box["athletes"].array.compactMap { row in
                guard let player = row["athlete"]["id"].string, let name = row["athlete"]["displayName"].string else { return nil }
                return GameCard.Player(id: player, name: name, number: row["athlete"]["jersey"].string ?? "", position: row["athlete"]["position"]["abbreviation"].string ?? "", starter: row["starter"].bool, photo: photo(row["athlete"]),
                                       stats: Dictionary(zip(names, row["stats"].array.map { $0.string ?? "" }), uniquingKeysWith: { $1 }))
            })
        }
        let home = try side("home"), away = try side("away")
        var flow: [GameCard.Point] = []
        // The push connection lists only the keys of plays, and keeps the plays themselves apart.
        let all = root["plays"].array.map { play in play["$key"].string.map { root["entities"]["plays"][$0] } ?? play }
        for play in all where play["scoringPlay"].bool {
            guard let period = play["period"]["number"].int, let left = play["clock"]["displayValue"].string.flatMap(Game.seconds), let ours = play["homeScore"].int, let theirs = play["awayScore"].int else { continue }
            let point = GameCard.Point(at: Int(Game.played(period: period, left: left)), home: ours, away: theirs)
            // Free throws share a second, and a play can be listed late.
            if let last = flow.last, last.at >= point.at { flow[flow.count - 1] = GameCard.Point(at: last.at, home: max(last.home, ours), away: max(last.away, theirs)) } else { flow.append(point) }
        }
        let plays = all.suffix(12).compactMap { play -> GameCard.Play? in
            guard let id = play["id"].string, let text = play["text"].string, !text.isEmpty else { return nil }
            let period = play["period"]["number"].int ?? 0
            return GameCard.Play(id: id, clock: "\(period <= 4 ? "Q\(period)" : "OT") \(play["clock"]["displayValue"].string ?? "")", text: text, isHome: (play["team"]["id"].string ?? play["team"]["$key"].string).flatMap { [home.id, away.id].contains($0) ? $0 == home.id : nil },
                                 score: play["scoringPlay"].bool ? "\(play["homeScore"].int ?? 0)–\(play["awayScore"].int ?? 0)" : nil)
        }
        return GameCard(event: event, state: state, home: home, away: away, flow: flow, plays: plays)
    }
}

// MARK: Keeping

extension AppData {
    public func game(_ id: String) -> Cached<Game>? { games?[id] }
    /// The leagues with something followed in them.
    public var gameLeagues: [String] {
        var seen = Set<String>()
        return following.filter { $0.entry.sport == .basketball }.map { $0.entry.league ?? $0.entry.id }.filter { seen.insert($0).inserted }
    }
    /// Everything in a league this week, a followed league's fortnight either way, and two months of a followed team.
    private func wants(_ game: Game, _ now: Date, teams: Set<String>, leagues: Set<String>, whole: Set<String>) -> Bool {
        guard leagues.contains(game.league) else { return false }
        let days = game.start.timeIntervalSince(now) / 86400
        if teams.contains(game.home.team) || teams.contains(game.away.team) { return days > -45 && days < 60 }
        return whole.contains(game.league) ? abs(days) < 14 : days > -4 && days < 8
    }
    /// Stores readings of games and returns those that changed, with what was known before.
    /// - Parameters:
    ///   - isPush: from the push connection, which is always the newest. A list can be some seconds old.
    ///   - month: the month that a list covers, such as "202612". A game it no longer has was moved.
    @discardableResult
    public mutating func keep(_ fresh: [Game], isPush: Bool, at now: Date, covering month: String? = nil) -> [(old: Cached<Game>, new: Game)] {
        var all = games ?? [:], changes: [(old: Cached<Game>, new: Game)] = []
        for game in fresh {
            let old = all[game.id]
            if !isPush, let old, game.isBehind(old.value), now.timeIntervalSince(old.fetchedAt) < 60 || game.source != old.value.source { continue }
            let new = game.filled(from: old?.value)
            if let old, old.value != new { changes.append((old, new)) }
            all[game.id] = Cached(new, at: now)
        }
        if let month, let league = fresh.first?.league {
            let listed = Set(fresh.map(\.id))
            all = all.filter { $0.value.value.league != league || $0.value.value.phase == .finished || !$0.value.value.day.hasPrefix(month) || listed.contains($0.key) }
        }
        games = all
        forgetGames(now)
        return changes
    }
    /// The push connection is alive, so the scores it gave are still right.
    public mutating func confirmGames(_ league: String, at now: Date) {
        for (id, game) in games ?? [:] where game.value.league == league && game.value.phase == .playing && game.value.source == .espn && now.timeIntervalSince(game.fetchedAt) < 300 { games?[id]?.fetchedAt = now }
    }
    mutating func forgetGames(_ now: Date) {
        let entries = following.map(\.entry).filter { $0.sport == .basketball }, leagues = Set(gameLeagues)
        let teams = Set(entries.filter { $0.kind == .team }.map(\.id)), whole = Set(entries.filter { $0.kind == .league }.map(\.id))
        games = games?.filter { wants($0.value.value, now, teams: teams, leagues: leagues, whole: whole) }
        gameTables = gameTables?.filter { leagues.contains($0.key) }
        gameLists = gameLists?.filter { list in leagues.contains { list.key.hasPrefix($0 + "/") } && now.timeIntervalSince(list.value) < 2 * 86400 }
    }
    /// What must not stay on screen once ESPN is off.
    public mutating func forgetESPNGameScores() {
        games = games?.mapValues { $0.value.source == .espn && $0.value.phase == .playing ? Cached($0.value.withoutScore, at: $0.fetchedAt) : $0 }
        gameCards = gameCards?.filter { $0.value.value.state == .over }
    }
}

/// A game, how fresh its score is and which side is followed.
public struct GameScore: Sendable, Identifiable {
    public var id: String { game.id }
    public var game: Game
    public var updated: Date
    public var homeIsMine: Bool
    public var awayIsMine: Bool
    public var isLive: Bool
    /// BALLDONTLIE's free scores are asked for once a minute at most.
    public var isFromSlowSource: Bool
    public var note: String?
    public var isFinished: Bool { game.phase == .finished }
}

// MARK: Moments

extension Moment {
    /// What changed between two readings of a game. A basket is not news: there are about eighty.
    public static func all(_ old: Game, _ new: Game, mine: Mine) -> [Moment] {
        guard new.phase == .playing || new.phase == .finished, let home = new.home.score, let away = new.away.score else { return [] }
        let hasSide = mine.has(new.home) != mine.has(new.away), score = "\(new.home.nick) \(home)–\(away) \(new.away.nick)"
        var moments: [Moment] = []
        func add(_ kind: Kind, _ title: String, _ detail: String, _ note: String = "", figure: String = "", cheers: Bool = false, key: String) {
            var moment = Moment(match: new.id, kind: kind, title: title, detail: detail, score: note, cheers: cheers, key: "\(new.id)-\(key)")
            moment.sport = .basketball; moment.figure = figure
            moments.append(moment)
        }
        if old.phase == .scheduled {
            // Only the start itself, not the first look at a game that is well under way.
            if new.phase == .playing, new.period <= 1, (new.secondsLeft ?? 720) > 600, !new.isBreak { add(.start, "Tip-off!", "\(new.home.nick) v \(new.away.nick)", Catalogue.entry(new.league)?.name ?? "", key: "start") }
            return moments
        }
        guard old.phase == .playing else { return [] }

        // A quarter has ended if its break is on, or if the next one has begun.
        let ended = new.phase == .finished ? 0 : new.isBreak ? new.period : new.period - 1
        if ended > 0, ended > (old.isBreak ? old.period : old.period - 1) {
            if ended < 4 { add(.quarter, ended == 2 ? "Half-time" : "End of \(ended == 1 ? "1st" : "3rd") quarter", score, figure: ended == 2 ? "HT" : "Q\(ended)", key: "quarter-\(ended)") }
            // The fourth quarter also has a short break before a result is final.
            else if new.period > ended || home == away {
                let number = ended - 3
                add(.overtime, number == 1 ? "Overtime!" : number == 2 ? "Second overtime!" : "Overtime \(number)!", score, "Five more minutes", figure: "+5", key: "overtime-\(number)")
            }
        }
        func isLate(_ game: Game, _ seconds: Double) -> Bool { game.phase == .playing && game.period >= 4 && !game.isBreak && (game.secondsLeft ?? 720) <= seconds }
        func isClose(_ game: Game) -> Bool { isLate(game, 60) && abs((game.home.score ?? 0) - (game.away.score ?? 0)) <= 3 }
        if isLate(new, 300), let was = old.homeLedLast, let now = new.homeLedLast, was != now {
            let leader = now ? new.home : new.away, by = abs(home - away)
            add(.leadChange, "Lead change!", "\(leader.nick) lead by \(by)", "\(new.clockText) · \(score)", figure: "+\(by)", cheers: hasSide && mine.has(leader), key: "lead-\(home)-\(away)")
        }
        if isClose(new), !isClose(old) || old.period != new.period { add(.closeFinish, "Close finish!", score, "\(new.clock.contains(":") ? new.clock : "\(new.clock) sec") left", figure: new.clock, key: "close-\(new.period)") }

        if new.phase == .finished {
            let (winner, loser) = home > away ? (new.home, new.away) : (new.away, new.home), extra = new.overtimes == 0 ? "" : new.overtimes == 1 ? "After overtime" : "After \(new.overtimes) overtimes"
            if hasSide, mine.has(winner) { add(.win, "\(winner.nick) win!", "\(max(home, away))–\(min(home, away)) against \(loser.nick)", extra, cheers: true, key: "end") }
            else { add(.finish, "Final score", score, extra, key: "end") }
        }
        return moments
    }
    /// A player reaching 40, 50 or 60 points.
    public static func all(_ old: GameCard, _ new: GameCard, in game: Game, mine: Mine) -> [Moment] {
        let hasSide = mine.has(game.home) != mine.has(game.away)
        return [(old.home, new.home, game.home), (old.away, new.away, game.away)].flatMap { was, now, side in
            now.players.compactMap { player -> Moment? in
                let mark = player.points / 10 * 10
                guard mark >= 40, let before = was.players.first(where: { $0.id == player.id }), before.points < mark else { return nil }
                var moment = Moment(match: game.id, kind: .bigScorer, title: "\(mark) points!", detail: "\(player.name) has \(player.points) for \(side.nick)", score: "\(game.home.nick) \(game.home.score ?? 0)–\(game.away.score ?? 0) \(game.away.nick)", cheers: hasSide && mine.has(side), key: "\(game.id)-\(player.id)-\(mark)")
                moment.sport = .basketball; moment.figure = "\(mark)"
                return moment
            }
        }
    }
}

import Foundation

/// Everything the app knows, saved to disk after each change.
public struct AppData: Codable, Sendable {
    /// A copy of the user's choices, because widgets cannot read the app's settings.
    public var follows = Follow.original

    // Cricket. Series are kept by the words searched for, and tables by the catalogue's id for the league.
    public var cricketSearches: [String: Cached<[CricketSeries]>] = [:]
    public var tournaments: Cached<[CricketSeries]>?
    public var seriesMatches: [String: Cached<[CricketMatch]>] = [:]
    public var matchDetails: [String: Cached<CricketMatch>] = [:]
    public var cricketTables: [String: Cached<CricketTable>] = [:]
    public var careers: [String: Cached<CricketCareer>]?
    public var quota: CricketQuota?

    // Football. Clubs are kept by the catalogue's id, tables by football-data.org's code.
    public var clubMatches: [String: Cached<[FootballMatch]>] = [:]
    /// Ties in cups that football-data.org does not cover.
    public var cupMatches: [String: Cached<[FootballMatch]>] = [:]
    /// This week's matches in the competitions on show.
    public var leagueMatches: Cached<[FootballMatch]>?
    /// The competitions last asked for, so that a new one is fetched at once.
    public var leagueCodes: [String]?
    public var footballTables: [String: Cached<[FootballRow]>] = [:]
    public var pitchRefs: Cached<[PitchRef]>?
    public var pitchCodes: [String]?
    /// PitchAPI's live scores by match.
    public var pitchLive: [String: Cached<LiveFootball>]?

    /// Basketball. Games by their id, and tables by the league's. All missing from data saved before version 2.3.
    public var games: [String: Cached<Game>]?
    public var gameTables: [String: Cached<[GameRow]>]?
    public var gameCards: [String: Cached<GameCard>]?
    /// When each month of fixtures was last read: "basketball/nba/202612".
    public var gameLists: [String: Date]?

    /// The groups a followed national team's competition is played in, by ESPN's name for it. All of these are missing from data saved before version 2.5.
    public var groupTables: [String: Cached<[GroupTable]>]?
    public var rankings: Cached<[RankKind: RankTable]>?
    /// The list of titles from ScoreDeck's repository. Empty when it could not be read.
    public var honoursText: Cached<String>?

    public var f1Sessions: Cached<[F1Session]>?
    public var f1Season: Cached<JolpicaProvider.Season>?
    public var f1Drivers: Cached<[F1Driver]>?
    public var f1Live: Cached<F1Card>?
    /// The length of each Grand Prix, by name.
    public var f1Laps: Cached<[String: Int]>?

    public var espnRefs: [String: ESPNRef]?
    public var cricketCards: [String: Cached<CricketCard>]?
    public var footballCards: [String: Cached<FootballCard>]?
    /// Photos ESPN does not have, by sport and player: "football/231388". Then managers, by ESPN's number for the club.
    public var faces: [String: Cached<Face>]?
    public var managers: [String: Cached<[Manager]>]?
    /// Headlines by feed. Nil when news is off.
    public var news: [String: Cached<[Story]>]?
    /// A copy of the ESPN switch. Nil means on.
    public var usesESPN: Bool?
    public init() {}

    // MARK: Cricket

    /// The latest season that has matches loaded. The next one is listed long before its fixtures are.
    public func season(_ league: CatalogueEntry, _ now: Date) -> CricketSeries? {
        guard let search = league.search, let name = league.season else { return nil }
        let seasons = (cricketSearches[search]?.value ?? []).filter { $0.matchCount > 0 && Catalogue.plain($0.name).hasPrefix(name) }, latest = now.addingTimeInterval(45 * 86400)
        return seasons.filter { $0.start <= latest }.max { $0.start < $1.start }
    }
    /// The series that followed teams and leagues play in, each with its league's id if it is one.
    private func relevantSeries(_ now: Date) -> [(series: CricketSeries, league: String?)] {
        var found: [(series: CricketSeries, league: String?)] = []
        for nation in following.map(\.entry) where nation.isNation {
            let listed = (cricketSearches[nation.search ?? ""]?.value ?? []).filter { CricketProvider.isSenior($0.name, team: nation.search ?? nation.name) }
            let cups = (tournaments?.value ?? []).filter { CricketProvider.isMajorTournament($0.name) }
            found += (listed + cups).filter { CricketProvider.isWomens($0.name) == nation.isWomen }.map { ($0, nil) }
        }
        found += cricketLeagues.compactMap { league in season(league, now).map { ($0, league.id) } }
        var seen = Set<String>()
        let current = DateInterval(start: now.addingTimeInterval(-10 * 86400), end: now.addingTimeInterval(45 * 86400))
        return found.filter { $0.series.matchCount > 0 && $0.series.end > current.start && $0.series.start < current.end && seen.insert($0.series.id).inserted }
            .sorted { $0.series.start < $1.series.start }
    }
    public func followedSeries(_ now: Date) -> [CricketSeries] { relevantSeries(now).map(\.series) }
    /// Followed matches, using the newer of the series listing and the match's own data.
    public func cricket(_ now: Date) -> [CricketMatch] {
        var seen = Set<String>()
        let follows = following
        return relevantSeries(now).flatMap { series, league -> [CricketMatch] in
            guard let listing = seriesMatches[series.id] else { return [] }
            return listing.value.compactMap { listed in
                var listed = listed
                listed.league = league
                guard follows.contains(where: { $0.entry.plays(listed) }) else { return nil }
                var match = newest(listed, listing)
                match.league = league
                guard let card = leadingCard(listed.id) else { return match }
                return match.updated(with: card.value)
            }
        }.filter { seen.insert($0.id).inserted }.sorted { $0.start < $1.start }
    }
    /// CricketData's own best answer for a match.
    private func newest(_ match: CricketMatch, _ listing: Cached<[CricketMatch]>) -> CricketMatch {
        guard let detail = matchDetails[match.id] else { return match }
        // The match ended while the app was closed: keep the listing so the final score is fetched.
        if match.ended && !detail.value.ended { return match }
        guard detail.fetchedAt >= listing.fetchedAt || !detail.value.innings.isEmpty else { return match }
        return detail.value
    }
    /// The ESPN scorecard, unless CricketData has got further. CricketData can send scores half an hour old,
    /// so the time of the request says nothing about which is newer. The state of play does.
    public func leadingCard(_ id: String) -> Cached<CricketCard>? {
        guard let card = cricketCards?[id] else { return nil }
        guard card.value.state != .over, let detail = matchDetails[id] else { return card }
        if detail.value.ended { return nil }
        let ours = (card.value.innings.count, card.value.innings.last?.overs ?? 0)
        let theirs = (detail.value.innings.count, detail.value.innings.last?.overs ?? 0)
        return ours > theirs || (ours == theirs && card.fetchedAt >= detail.fetchedAt) ? card : nil
    }
    /// When the score on show was fetched.
    public func cricketUpdated(_ match: CricketMatch) -> Date? { leadingCard(match.id)?.fetchedAt ?? matchDetails[match.id]?.fetchedAt }
    /// When any source was last asked about this match.
    public func cricketFetched(_ match: CricketMatch) -> Date? { [matchDetails[match.id]?.fetchedAt, cricketCards?[match.id]?.fetchedAt].compactMap { $0 }.max() }

    // MARK: Football

    /// Everything known about football, each match once. A club's own list reaches further ahead, and the week's list is fresher during play.
    public var allFootball: [(match: FootballMatch, fetched: Date)] {
        var best: [String: (match: FootballMatch, fetched: Date)] = [:]
        for list in Array(clubMatches.values) + Array(cupMatches.values) + [leagueMatches].compactMap({ $0 }) {
            for match in list.value where best[match.id].map({ $0.fetched < list.fetchedAt }) ?? true { best[match.id] = (match, list.fetchedAt) }
        }
        return best.values.sorted { ($0.match.kickoff, $0.match.id) < ($1.match.kickoff, $1.match.id) }
    }
    public func footballMatch(_ id: String) -> FootballMatch? { allFootball.first { $0.match.id == id }?.match }
    public func pitchRef(for match: FootballMatch) -> PitchRef? {
        guard match.source == .footballData else { return nil }
        // A club plays one match at a time, so one side is enough.
        func same(_ team: FootballTeam, _ side: PitchRef.Side) -> Bool { Catalogue.club(team)?.pitch == side.id || Catalogue.plain(team.name) == Catalogue.plain(side.name) }
        return pitchRefs?.value.first { abs($0.kickoff.timeIntervalSince(match.kickoff)) < 3 * 3600 && (same(match.home, $0.home) || same(match.away, $0.away)) }
    }
}

public enum Job: Hashable, Sendable {
    case cricketSeries(String), cricketTournaments, seriesMatches(String), cricketMatch(String), cricketTable(String)
    case clubMatches(String), footballTable(String), leagueMatches, pitchRefs, pitchLive(String)
    /// A club's cup ties: from TheSportsDB, or from ESPN, which has them all.
    case cups(String), espnCups(String)
    /// The groups of a competition for countries.
    case groupTable(String)
    /// A league's games from ESPN, by month and, while some are on, by day. Then its table.
    case gameMonth(String, String), gameDay(String, String), gameTable(String)
    /// The same from BALLDONTLIE.
    case keyedGames(String), keyedDay(String, String), keyedTable(String)
    case f1Sessions, f1Season, f1Drivers, f1Laps
    /// Scorecard or line-ups for one match, from ESPN.
    case card(String)
    /// A cricket league's table, from ESPN.
    case leagueTable(String)
    /// Positions in the Formula 1 session that is on, from ESPN.
    case f1Live
    /// Headlines from one list.
    case news(NewsFeed)
    /// The ICC's rankings and the list of titles won, neither of which changes often.
    case rankings, honours

    /// Jobs in the same lane run one after another, so no source gets a burst of requests.
    public enum Lane: CaseIterable, Sendable { case espn, cricket, footballData, sportsDB, pitch, ballDontLie, openF1, jolpica, news, records }
    public var lane: Lane {
        switch self {
        case .cricketSeries, .cricketTournaments, .seriesMatches, .cricketMatch, .cricketTable: .cricket
        case .clubMatches, .footballTable, .leagueMatches: .footballData
        case .cups: .sportsDB
        case .pitchRefs, .pitchLive: .pitch
        case .f1Sessions, .f1Drivers: .openF1
        case .f1Season, .f1Laps: .jolpica
        case .card, .f1Live, .espnCups, .groupTable, .leagueTable, .gameMonth, .gameDay, .gameTable: .espn
        case .keyedGames, .keyedDay, .keyedTable: .ballDontLie
        case .news: .news
        case .rankings, .honours: .records
        }
    }
    public var provider: Provider? {
        switch lane { case .cricket: .cricketData; case .footballData: .footballData; case .pitch: .pitchAPI; case .ballDontLie: .ballDontLie; default: nil }
    }
    /// The most hits this job can spend from CricketData's daily allowance.
    public var cricketCost: Int {
        switch self { case .cricketTournaments: 3; case .cricketSeries, .seriesMatches, .cricketMatch, .cricketTable: 1; default: 0 }
    }
}

public enum RefreshRules {
    public static let reserve = 15
    /// Headlines are read again after this long.
    public static let newsAge = 1800.0

    /// Spreads what is left of today's allowance over the play that is left. Nil means stop until it resets.
    public static func cricketInterval(_ live: [CricketMatch], quota: CricketQuota?, now: Date) -> TimeInterval? {
        let remaining = (quota?.remaining(now) ?? 100) - reserve
        guard remaining > 0 else { return nil }
        let seconds = live.reduce(0.0) { total, match in
            let elapsed = now.timeIntervalSince(match.start).truncatingRemainder(dividingBy: 86400)
            return total + max(1800, match.format.playLength - elapsed)
        }
        return min(3600, max(180, seconds / Double(remaining)))
    }

    /// After stumps there is nothing new until the same time of day comes round again.
    static func resumes(_ match: CricketMatch, after fetched: Date) -> Date {
        let days = (fetched.timeIntervalSince(match.start) / 86400).rounded(.down) + 1
        return match.start.addingTimeInterval(days * 86400)
    }

    /// This many matches are followed play by play. The rest are looked at every five minutes.
    public static let closely = 4

    /// Matches worth following live on ESPN, in the user's order: cricket from half an hour before, football from an hour before for the line-ups.
    public static func followed(_ data: AppData, now: Date) -> [String] {
        func place(_ covering: [Following]) -> Int? { covering.first(where: \.isClose).flatMap { first in data.follows.firstIndex { $0.id == first.id } } }
        let cricket = data.cricket(now).filter { $0.inWindow(now.addingTimeInterval(1800)) && !$0.atStumps }.compactMap { match in place(data.covering(match)).map { (match.id, $0, match.start) } }
        let football = data.allFootball.map(\.match).filter { $0.inWindow(now.addingTimeInterval(3600)) || $0.inWindow(now) }.compactMap { match in place(data.covering(match)).map { (match.id, $0, match.kickoff) } }
        // The scores of a whole league come together, so only a followed team's game needs its own page.
        let games = (data.games ?? [:]).values.map(\.value).filter { $0.source == .espn && ($0.inWindow(now.addingTimeInterval(900)) || $0.inWindow(now)) }.compactMap { game in place(data.covering(game).filter { $0.entry.kind == .team }).map { (game.id, $0, game.start) } }
        return (cricket + football + games).sorted { ($0.1, $0.2, $0.0) < ($1.1, $1.2, $1.0) }.map(\.0).filter { data.cricketCards?[$0]?.value.state != .over && data.footballCards?[$0]?.value.state != .over }
    }

    /// Leagues with a game on, or starting within a quarter of an hour. ESPN's push connection has one topic for each.
    public static func gameLeagues(_ data: AppData, now: Date) -> [String] {
        data.gameLeagues.filter { league in (data.games ?? [:]).values.contains { $0.value.league == league && ($0.value.inWindow(now) || $0.value.inWindow(now.addingTimeInterval(900))) } }
    }

    /// The Formula 1 session worth following live. It can run well past its planned end.
    public static func f1On(_ data: AppData, now: Date) -> F1Session? {
        guard data.follows(.formula1) else { return nil }
        return data.f1Sessions?.value.first { $0.counts && now > $0.start - 300 && now < $0.end + 2 * 3600 && !(data.f1Live?.value.session.id == $0.id && data.f1Live?.value.state == .over) }
    }

    /// - Parameters:
    ///   - espn: whether the user allows ESPN's feed.
    ///   - news: whether someone could be reading the headlines now.
    ///   - failing: matches and leagues ESPN could not supply, so the slower source must cover them.
    public static func due(_ data: AppData, now: Date, espn: Bool = false, news: Bool = false, failing: Set<String> = []) -> [Job] {
        var jobs: [Job] = []
        func stale(_ fetched: Date?, _ interval: TimeInterval) -> Bool { fetched.map { now.timeIntervalSince($0) >= interval } ?? true }
        let hour = 3600.0, day = 86400.0

        // ESPN. The push connection keeps these fresh, so this only runs at the start and when it drops.
        if espn {
            for (place, id) in followed(data, now: now).enumerated() {
                let state = data.cricketCards?[id]?.value.state ?? data.footballCards?[id]?.value.state ?? data.gameCards?[id]?.value.state
                if stale(data.cricketCards?[id]?.fetchedAt ?? data.footballCards?[id]?.fetchedAt ?? data.gameCards?[id]?.fetchedAt, state == .before || place >= closely ? 300 : 30) { jobs.append(.card(id)) }
            }
        }
        if espn, f1On(data, now: now) != nil, stale(data.f1Live?.fetchedAt, 14) { jobs.append(.f1Live) }
        // Between days of a Test, look in now and then during the hours of play, and once if the score is missing.
        for match in data.cricket(now) where espn && match.atStumps && match.inWindow(now) {
            let hours = now.timeIntervalSince(match.start).truncatingRemainder(dividingBy: day)
            if hours < match.format.playLength || data.cricketCards?[match.id] == nil, stale(data.cricketCards?[match.id]?.fetchedAt, 600) { jobs.append(.card(match.id)) }
        }
        func covered(_ match: CricketMatch) -> Bool { espn && !failing.contains(match.id) }

        // Cricket. Live scores come first so they get whatever allowance is left.
        let matches = data.cricket(now)
        let open = matches.filter { $0.inWindow(now) }
        let playing = open.filter { !$0.atStumps }
        if let interval = cricketInterval(playing.filter { !covered($0) }, quota: data.quota, now: now) {
            for match in playing where !covered(match) && stale(data.matchDetails[match.id]?.fetchedAt, interval) { jobs.append(.cricketMatch(match.id)) }
        }
        if (data.quota?.remaining(now) ?? 100) > reserve {
            for match in open where match.atStumps && !covered(match) {
                if let fetched = data.cricketFetched(match), now >= resumes(match, after: fetched) { jobs.append(.cricketMatch(match.id)) }
            }
            let follows = data.following.map(\.entry)
            for search in Set(follows.compactMap(\.search)).sorted() where stale(data.cricketSearches[search]?.fetchedAt, day) { jobs.append(.cricketSeries(search)) }
            if follows.contains(where: \.isNation), stale(data.tournaments?.fetchedAt, 7 * day) { jobs.append(.cricketTournaments) }
            for series in data.followedSeries(now) where stale(data.seriesMatches[series.id]?.fetchedAt, 12 * hour) { jobs.append(.seriesMatches(series.id)) }
            // The series listing has no scores, so fetch each recent result once.
            let results = matches.filter { $0.ended && $0.innings.isEmpty && $0.start > now.addingTimeInterval(-10 * day) && data.matchDetails[$0.id]?.value.ended != true }
            jobs += results.suffix(5).map { .cricketMatch($0.id) }
        }
        for league in data.cricketLeagues {
            guard let season = data.season(league, now), season.start <= now else { continue }
            let table = data.cricketTables[league.id], isNew = table?.value.season != season.id
            // ESPN has a table only while the season lasts, and it costs none of the daily requests.
            if espn, season.end > now { if isNew || stale(table?.fetchedAt, 2 * hour) { jobs.append(.leagueTable(league.id)) } }
            else if (data.quota?.remaining(now) ?? 100) > reserve, isNew || stale(table?.fetchedAt, season.end > now ? 6 * hour : 30 * day) { jobs.append(.cricketTable(league.id)) }
        }

        // Football
        let football = data.allFootball.map(\.match)
        for club in data.following where club.entry.sport == .football && club.entry.kind == .team {
            let on = football.first { $0.inWindow(now) && club.entry.plays($0) }
            if !club.entry.isFootballNation, stale(data.clubMatches[club.id]?.fetchedAt, on?.source == .footballData ? 600 : 6 * hour) { jobs.append(.clubMatches(club.id)) }
            if stale(data.cupMatches[club.id]?.fetchedAt, on.map { $0.source != .footballData } == true ? 1200 : 6 * hour) { jobs.append(espn ? .espnCups(club.id) : .cups(club.id)) }
        }
        if espn {
            for cup in Set(data.following.compactMap { data.groupCup(of: $0.entry, now) }).sorted() {
                let isOn = football.contains { $0.cup == cup && $0.inWindow(now) }
                if stale(data.groupTables?[cup]?.fetchedAt, isOn ? hour : 6 * hour) { jobs.append(.groupTable(cup)) }
            }
        }
        let codes = data.footballCodes
        if !codes.isEmpty {
            let playing = Set((data.leagueMatches?.value ?? []).filter { $0.inWindow(now) }.map(\.competition))
            if stale(data.leagueMatches?.fetchedAt, playing.isEmpty ? 2 * hour : 300) || !Set(codes).isSubset(of: data.leagueCodes ?? []) { jobs.append(.leagueMatches) }
            for code in codes where stale(data.footballTables[code]?.fetchedAt, playing.contains(Catalogue.league(code: code)?.name ?? "") ? hour : 6 * hour) { jobs.append(.footballTable(code)) }
            // With ESPN on, PitchAPI only steps in for a match that ESPN could not supply.
            if !espn || football.contains(where: { failing.contains($0.id) }), stale(data.pitchRefs?.fetchedAt, 3 * day) || !Set(codes).isSubset(of: data.pitchCodes ?? []) { jobs.append(.pitchRefs) }
        }
        for id in followed(data, now: now).prefix(closely) where !espn || failing.contains(id) {
            guard let match = football.first(where: { $0.id == id }), match.inWindow(now), data.pitchRef(for: match) != nil else { continue }
            let live = data.pitchLive?[id]
            if live?.value.status != "finished", stale(live?.fetchedAt, 30) { jobs.append(.pitchLive(id)) }
        }

        // Basketball
        for league in data.gameLeagues {
            let games = (data.games ?? [:]).values.filter { $0.value.league == league }
            /// Days with a game on, and how long ago the scores on them were read.
            let on = Dictionary(grouping: games.filter { $0.value.inWindow(now) }) { $0.value.day }.mapValues { $0.map(\.fetchedAt).min() }
            let table = data.gameTables?[league]?.fetchedAt
            if espn {
                for month in Set([-7, 0, 21].map { ESPNProvider.day(now.addingTimeInterval($0 * day)).prefix(6) }).sorted() where stale(data.gameLists?["\(league)/\(month)"], 6 * hour) { jobs.append(.gameMonth(league, String(month))) }
                for (date, fetched) in on.sorted(by: { $0.key < $1.key }) where stale(fetched, 25) { jobs.append(.gameDay(league, date)) }
                if stale(table, on.isEmpty ? 3 * hour : hour) { jobs.append(.gameTable(league)) }
            }
            if !espn || failing.contains(league) {
                if stale(data.gameLists?["\(league)/keyed"], 6 * hour) { jobs.append(.keyedGames(league)) }
                for (date, fetched) in on.sorted(by: { $0.key < $1.key }) where stale(fetched, 60) { jobs.append(.keyedDay(league, date)) }
                // Five pages or more, so only now and then.
                if stale(table, 12 * hour) { jobs.append(.keyedTable(league)) }
            }
        }

        // News
        if news { jobs += NewsFeed.wanted(data.following.map(\.entry), espn: espn).filter { stale(data.news?[$0.id]?.fetchedAt, newsAge) }.map(Job.news) }

        // Records
        if data.following.contains(where: \.entry.isNation), stale(data.rankings?.fetchedAt, 12 * hour) { jobs.append(.rankings) }
        if !data.follows.isEmpty, stale(data.honoursText?.fetchedAt, 7 * day) { jobs.append(.honours) }

        // Formula 1
        guard data.follows(.formula1) else { return jobs }
        if stale(data.f1Sessions?.fetchedAt, day) { jobs.append(.f1Sessions) }
        let justRaced = (data.f1Sessions?.value ?? []).contains { $0.isRace && now > $0.end && now < $0.end.addingTimeInterval(day) }
        // Needed only for the last laps, so fetch it on the day.
        if espn, (data.f1Sessions?.value ?? []).contains(where: { $0.isRace && $0.counts && now > $0.start - day && now < $0.end + 2 * hour }), stale(data.f1Laps?.fetchedAt, 7 * day) { jobs.append(.f1Laps) }
        if stale(data.f1Drivers?.fetchedAt, 7 * day) { jobs.append(.f1Drivers) }
        if stale(data.f1Season?.fetchedAt, justRaced ? 2 * hour : day) { jobs.append(.f1Season) }
        return jobs
    }

    /// About how many of CricketData's requests these follows use on a day with a match each. Live scores come on top when ESPN is off.
    public static func cricketNeeds(_ data: AppData, now: Date, espn: Bool) -> Int {
        let follows = data.following.map(\.entry).filter { $0.sport == .cricket }
        guard !follows.isEmpty else { return 0 }
        let searches = Set(follows.compactMap(\.search)), unread = searches.filter { data.cricketSearches[$0] == nil }.count
        let results = espn ? 0 : follows.count
        return searches.count + 1 + 2 * (data.followedSeries(now).count + unread) + results + (espn ? 0 : 4 * data.cricketLeagues.count { data.season($0, now).map { $0.start <= now && $0.end > now } ?? false })
    }

    public static func backoff(failures: Int, error: FetchError, jitter: Double) -> TimeInterval {
        if case .rateLimited(let after?) = error { return max(30, after) }
        if case .rateLimited = error { return 3600 }
        if error == .unauthorized || error == .missingKey { return 6 * 3600 }
        return min(3600, 60 * pow(2, Double(max(0, failures - 1)))) * (1 + 0.2 * jitter)
    }
}

/// Saves everything in one JSON file. The cache holds scores and choices only, never keys.
public struct DiskCache: Sendable {
    let file: URL, old: URL
    public init(folder: URL? = nil) {
        let folder = folder ?? URL.applicationSupportDirectory.appending(path: "ScoreDeck")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        file = folder.appending(path: "cache-v2.json")
        old = folder.appending(path: "cache-v1.json")
    }
    /// Nil when nothing was saved, which is how a first launch is told from an update.
    public func read() -> AppData? {
        if let data = try? Data(contentsOf: file) { return try? JSONDecoder().decode(AppData.self, from: data) }
        return (try? Data(contentsOf: old)).flatMap { try? JSONDecoder().decode(OldData.self, from: $0) }.map(AppData.init)
    }
    public func load() -> AppData { read() ?? AppData() }
    public func save(_ data: AppData) {
        guard (try? JSONEncoder().encode(data).write(to: file, options: .atomic)) != nil else { return }
        try? FileManager.default.removeItem(at: old)
    }
    public func clear() { for file in [file, old] { try? FileManager.default.removeItem(at: file) } }
}

/// What versions 1.0 to 1.7 saved, when India, the IPL and Real Madrid were built in.
private struct OldData: Decodable {
    var series: Cached<[CricketSeries]>?, tournaments: Cached<[CricketSeries]>?
    var seriesMatches: [String: Cached<[CricketMatch]>]?, matchDetails: [String: Cached<CricketMatch>]?
    var iplTable: Cached<[CricketRow]>?, iplTableSeries: String?, quota: CricketQuota?
    var realMadrid: Cached<[FootballMatch]>?, cups: Cached<[FootballMatch]>?, aroundToday: Cached<[FootballMatch]>?
    var laLiga: Cached<[FootballRow]>?, championsLeague: Cached<[FootballRow]>?, premierLeague: Cached<[FootballRow]>?
    var f1Sessions: Cached<[F1Session]>?, f1Season: Cached<JolpicaProvider.Season>?, f1Drivers: Cached<[F1Driver]>?, f1Laps: Cached<[String: Int]>?
    var careers: [String: Cached<CricketCareer>]?
    var espnRefs: [String: ESPNRef]?, cricketCards: [String: Cached<CricketCard>]?, footballCards: [String: Cached<FootballCard>]?, usesESPN: Bool?
}

extension AppData {
    /// Nothing that costs a daily cricket request is fetched again. Cup ties are, because they now come from ESPN.
    fileprivate init(_ old: OldData) {
        self.init()
        let isIPL = { (series: CricketSeries) in Catalogue.plain(series.name).hasPrefix("indian premier league") }
        if let series = old.series {
            cricketSearches["India"] = Cached(series.value.filter { !isIPL($0) }, at: series.fetchedAt)
            cricketSearches["Indian Premier League"] = Cached(series.value.filter(isIPL), at: series.fetchedAt)
        }
        if let table = old.iplTable, let season = old.series?.value.first(where: { $0.id == old.iplTableSeries }) {
            cricketTables["cricket/ipl"] = Cached(CricketTable(season: season.id, name: season.name, end: season.end, rows: table.value), at: table.fetchedAt)
        }
        tournaments = old.tournaments; seriesMatches = old.seriesMatches ?? [:]; matchDetails = old.matchDetails ?? [:]; quota = old.quota; careers = old.careers
        clubMatches = old.realMadrid.map { ["football/86": $0] } ?? [:]
        cupMatches = old.cups.map { ["football/86": Cached($0.value, at: .distantPast)] } ?? [:]
        leagueMatches = old.aroundToday
        footballTables = [("PD", old.laLiga), ("CL", old.championsLeague), ("PL", old.premierLeague)].reduce(into: [:]) { $0[$1.0] = $1.1 }
        f1Sessions = old.f1Sessions; f1Season = old.f1Season; f1Drivers = old.f1Drivers; f1Laps = old.f1Laps
        espnRefs = old.espnRefs; cricketCards = old.cricketCards; footballCards = old.footballCards; usesESPN = old.usesESPN
    }
}

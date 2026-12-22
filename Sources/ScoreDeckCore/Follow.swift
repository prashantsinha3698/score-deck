import Foundation

/// One thing the user follows, and where it may appear. The order of the list decides who comes first when several things are live.
public struct Follow: Codable, Hashable, Sendable, Identifiable {
    /// The catalogue entry.
    public var id: String
    /// Overview, the menu bar and the widgets. Its own sport's page always shows it.
    public var overview: Bool
    public var notch: Bool
    public var reminders: Bool
    public init(id: String, overview: Bool = true, notch: Bool = true, reminders: Bool = true) { self.id = id; self.overview = overview; self.notch = notch; self.reminders = reminders }
    /// A league can have ten matches at once, so it starts without the notch and reminders.
    public init(_ entry: CatalogueEntry) { self.init(id: entry.id, notch: entry.kind != .league, reminders: entry.kind != .league) }

    /// What ScoreDeck covered before version 1.8, when this could not be chosen.
    public static let original = [Follow(id: "cricket/india"), Follow(id: "football/86"), Follow(id: "cricket/india-women"), Follow(id: "cricket/ipl"), Follow(id: "f1"), Follow(id: "football/PL", overview: false, notch: false, reminders: false)]
}

public struct Following: Identifiable, Hashable, Sendable {
    public var follow: Follow
    public var entry: CatalogueEntry
    public var id: String { follow.id }
    /// Worth a close look at its live matches.
    var isClose: Bool { follow.overview || follow.notch }
}

extension CatalogueEntry {
    func plays(_ match: CricketMatch) -> Bool {
        guard sport == .cricket else { return false }
        return kind == .league ? match.league == id : match.teams.contains { isTeam($0.name) }
    }
    func plays(_ match: FootballMatch) -> Bool {
        guard sport == .football else { return false }
        return kind == .league ? match.source == .footballData && match.competition == name : [match.home, match.away].contains { Catalogue.club($0)?.id == id }
    }
    func plays(_ game: Game) -> Bool { kind == .league ? game.league == id : game.has(id) }
    /// ESPN adds "(Men)" to teams that share a name with a women's side.
    public func isTeam(_ name: String) -> Bool { kind == .team && (name == self.name || Catalogue.plain(name.replacing(" (Men)", with: "")) == Catalogue.plain(self.name)) }
}

extension AppData {
    /// Entries that have left the catalogue, such as a relegated club, are skipped.
    public var following: [Following] { follows.compactMap { follow in Catalogue.entry(follow.id).map { Following(follow: follow, entry: $0) } } }
    public func follows(_ sport: Sport) -> Bool { following.contains { $0.entry.sport == sport } }

    public func covering(_ match: CricketMatch) -> [Following] { following.filter { $0.entry.plays(match) } }
    public func covering(_ match: FootballMatch) -> [Following] { following.filter { $0.entry.plays(match) } }
    public func covering(_ game: Game) -> [Following] { following.filter { $0.entry.plays(game) } }
    /// For news from a match, which carries only the match's id.
    public func covering(match id: String, _ now: Date) -> [Following] {
        if id.hasPrefix("f1-") { return following.filter { $0.entry.sport == .formula1 } }
        if let match = cricket(now).first(where: { $0.id == id }) { return covering(match) }
        if let game = game(id) { return covering(game.value) }
        return footballMatch(id).map(covering) ?? []
    }
    public func isMine(_ team: FootballTeam) -> Bool { Catalogue.club(team).map { club in follows.contains { $0.id == club.id } } ?? false }
    public func isMine(cricketer team: String) -> Bool { following.contains { $0.entry.sport == .cricket && $0.entry.isTeam(team) } }

    /// The cricket leagues whose season matters: those followed, and those a followed team plays in.
    public var cricketLeagues: [CatalogueEntry] {
        var seen = Set<String>()
        return following.filter { $0.entry.sport == .cricket }.compactMap { $0.entry.kind == .league ? $0.entry : $0.entry.league.flatMap(Catalogue.entry) }.filter { seen.insert($0.id).inserted }
    }
    /// The football competitions with a table to show: followed leagues and followed clubs' leagues, in order, then the Champions League for clubs that could be in it.
    public var footballCodes: [String] {
        let football = following.filter { $0.entry.sport == .football }
        var codes = football.compactMap { $0.entry.kind == .league ? $0.entry.code : $0.entry.league.flatMap(Catalogue.entry)?.code }
        if football.contains(where: { $0.entry.kind == .team && !$0.entry.isFootballNation && !["football/ELC", "football/BSA"].contains($0.entry.league) }) { codes.append("CL") }
        var seen = Set<String>()
        return codes.filter { seen.insert($0).inserted }
    }
    /// The services that have nothing to do without these follows need no key. National football teams come from ESPN, or from TheSportsDB, and neither asks for one.
    public func needs(_ provider: Provider) -> Bool {
        switch provider { case .cricketData: follows(.cricket); case .footballData, .pitchAPI: following.contains { $0.entry.sport == .football && !$0.entry.isFootballNation }; case .ballDontLie: follows(.basketball) }
    }

    /// Forgets scores that only an unfollowed team or league needed.
    public mutating func forgetUnfollowed() {
        let ids = Set(follows.map(\.id)), codes = Set(footballCodes), leagues = Set(cricketLeagues.map(\.id))
        clubMatches = clubMatches.filter { ids.contains($0.key) }
        cupMatches = cupMatches.filter { ids.contains($0.key) }
        footballTables = footballTables.filter { codes.contains($0.key) }
        cricketTables = cricketTables.filter { leagues.contains($0.key) }
        leagueMatches?.value.removeAll { match in !codes.contains { Catalogue.league(code: $0)?.name == match.competition } }
        let cups = Set(following.compactMap { groupCup(of: $0.entry, .now) })
        groupTables = groupTables?.filter { cups.contains($0.key) }
        forgetGames(.now)
        let searches = Set(following.compactMap(\.entry.search))
        cricketSearches = cricketSearches.filter { searches.contains($0.key) }
        let feeds = Set(NewsFeed.wanted(following.map(\.entry), espn: usesESPN ?? true).map(\.id))
        news = news?.filter { feeds.contains($0.key) }
    }
}

/// The teams whose sixes, goals and wins are good news.
public struct Mine: Sendable {
    let teams: [CatalogueEntry]
    public init(_ follows: [Follow]) { teams = follows.compactMap { Catalogue.entry($0.id) }.filter { $0.kind == .team } }
    func has(_ team: String) -> Bool { teams.contains { $0.sport == .cricket && $0.isTeam(team) } }
    func has(_ side: FootballCard.Side) -> Bool { teams.contains { $0.sport == .football && $0.espn == side.id } }
    func has(_ side: Game.Side) -> Bool { teams.contains { $0.id == side.team } }
}

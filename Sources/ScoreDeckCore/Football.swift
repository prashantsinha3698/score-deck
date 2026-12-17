import Foundation

public struct FootballDataProvider: Sendable {
    let http: any HTTPFetching
    let key: String
    public init(http: any HTTPFetching, key: String) { self.http = http; self.key = key }

    private func call(_ path: String) async throws -> Data {
        try await http.get(URL(string: "https://api.football-data.org/v4/\(path)")!, headers: ["X-Auth-Token": key])
    }
    func test() async throws { _ = try await call("competitions/PD") }
    public func matches(club id: Int) async throws -> [FootballMatch] { try Self.parseMatches(await call("teams/\(id)/matches?limit=100")) }
    public func table(_ code: String) async throws -> [FootballRow] { try Self.parseTable(await call("competitions/\(code)/standings")) }
    public func matches(_ codes: [String], from: Date, to: Date) async throws -> [FootballMatch] {
        let day = Date.ISO8601FormatStyle(timeZone: .gmt).year().month().day()
        return try Self.parseMatches(await call("matches?competitions=\(codes.joined(separator: ","))&dateFrom=\(from.formatted(day))&dateTo=\(to.formatted(day))"))
    }

    struct TeamDTO: Decodable { var id: Int?; var name: String?; var shortName: String?; var tla: String?; var crest: String? }
    struct MatchesDTO: Decodable {
        struct Match: Decodable {
            struct Competition: Decodable { var code: String?; var name: String? }
            struct Score: Decodable { struct Goals: Decodable { var home: Int?; var away: Int? }; var fullTime: Goals? }
            var id: Int; var utcDate: String; var status: String
            var competition: Competition; var homeTeam: TeamDTO; var awayTeam: TeamDTO; var score: Score?
        }
        var matches: [Match]
    }
    struct TableDTO: Decodable {
        struct Standing: Decodable {
            struct Row: Decodable { var position: Int; var team: TeamDTO; var playedGames: Int, won: Int, draw: Int, lost: Int, points: Int, goalDifference: Int }
            var type: String?; var table: [Row]
        }
        var standings: [Standing]
    }
    static func team(_ dto: TeamDTO) -> FootballTeam {
        FootballTeam(name: dto.shortName ?? dto.name ?? "To be decided", short: dto.tla ?? "TBD", image: dto.crest.flatMap(URL.init), key: dto.id.map { "fd-\($0)" })
    }
    public static func parseMatches(_ data: Data) throws -> [FootballMatch] {
        try decode(MatchesDTO.self, data).matches.compactMap { row in
            guard let kickoff = Dates.iso(row.utcDate) else { return nil }
            let phase: FootballMatch.Phase = switch row.status {
            case "IN_PLAY", "LIVE": .live
            case "PAUSED": .halfTime
            case "FINISHED", "AWARDED": .finished
            case "POSTPONED", "SUSPENDED", "CANCELLED": .postponed
            default: .scheduled
            }
            let midnight = Calendar.utc.startOfDay(for: kickoff) == kickoff
            let competition = Catalogue.league(code: row.competition.code)?.name ?? row.competition.name ?? ""
            return FootballMatch(id: "fd-\(row.id)", competition: competition, kickoff: kickoff, timeConfirmed: !(row.status == "SCHEDULED" && midnight), phase: phase, home: team(row.homeTeam), away: team(row.awayTeam), homeScore: row.score?.fullTime?.home, awayScore: row.score?.fullTime?.away, source: .footballData)
        }.sorted { $0.kickoff < $1.kickoff }
    }
    public static func parseTable(_ data: Data) throws -> [FootballRow] {
        let standings = try decode(TableDTO.self, data).standings
        guard let total = standings.first(where: { $0.type == "TOTAL" }) ?? standings.first else { throw FetchError.badData }
        return total.table.map { FootballRow(position: $0.position, team: team($0.team), played: $0.playedGames, won: $0.won, drawn: $0.draw, lost: $0.lost, goalDifference: $0.goalDifference, points: $0.points) }
    }
}

/// A club's next and last cup tie, for when ESPN is off. Uses the public free key "123".
public struct SportsDBProvider: Sendable {
    let http: any HTTPFetching
    public init(http: any HTTPFetching) { self.http = http }

    public func cups(_ club: CatalogueEntry) async throws -> [FootballMatch] {
        struct Teams: Decodable { struct Team: Decodable { var idTeam: String; var strTeam: String; var strSport: String? }; var teams: [Team]? }
        let base = "https://www.thesportsdb.com/api/v1/json/123/"
        var search = URLComponents(string: base + "searchteams.php")!
        search.queryItems = [URLQueryItem(name: "t", value: club.name)]
        // Women's, reserve and basketball sides share the name, so it must match in full.
        let found = try decode(Teams.self, await http.get(search.url!, headers: [:])).teams?.first { $0.strSport == "Soccer" && Catalogue.club(FootballTeam(name: $0.strTeam, short: ""))?.id == club.id }
        guard let id = found?.idTeam else { return [] }
        let next = try await http.get(URL(string: base + "eventsnext.php?id=\(id)")!, headers: [:])
        let last = try await http.get(URL(string: base + "eventslast.php?id=\(id)")!, headers: [:])
        return try Self.parse(last) + Self.parse(next)
    }
    struct DTO: Decodable {
        struct Event: Decodable {
            var idEvent: String; var strTimestamp: String?; var strLeague: String?; var strStatus: String?
            var strHomeTeam: String?; var strAwayTeam: String?; var intHomeScore: String?; var intAwayScore: String?
            var strHomeTeamBadge: String?; var strAwayTeamBadge: String?
        }
        var events: [Event]?; var results: [Event]?
    }
    /// What TheSportsDB calls the competitions that football-data.org covers. Those matches are dropped, because they are listed already.
    private static let covered = ["La Liga", "Champions League", "English Premier League", "German Bundesliga", "Italian Serie A", "French Ligue 1", "Dutch Eredivisie", "Portuguese Primeira Liga", "English League Championship", "Brazilian Serie A"]
    public static func parse(_ data: Data) throws -> [FootballMatch] {
        let dto = try decode(DTO.self, data)
        return (dto.events ?? dto.results ?? []).compactMap { row in
            guard let kickoff = Dates.utc(row.strTimestamp), let league = row.strLeague, let home = row.strHomeTeam, let away = row.strAwayTeam,
                  !covered.contains(where: league.contains) else { return nil }
            let phase: FootballMatch.Phase = switch row.strStatus {
            case "FT", "AET", "PEN", "Match Finished": .finished
            case "PST", "CANC", "Postponed", "Cancelled": .postponed
            default: .scheduled
            }
            func team(_ name: String, _ badge: String?) -> FootballTeam {
                var team = FootballTeam(name: name, short: "", image: badge.flatMap(URL.init))
                team.short = Catalogue.club(team)?.short ?? String(name.replacing("Real ", with: "").prefix(3)).uppercased()
                return team
            }
            return FootballMatch(id: "db-\(row.idEvent)", competition: league, kickoff: kickoff, timeConfirmed: true, phase: phase, home: team(home, row.strHomeTeamBadge), away: team(away, row.strAwayTeamBadge), homeScore: phase == .finished ? row.intHomeScore.flatMap(Int.init) : nil, awayScore: phase == .finished ? row.intAwayScore.flatMap(Int.init) : nil, source: .sportsDB)
        }
    }
}

public struct PitchProvider: Sendable {
    let http: any HTTPFetching
    let key: String
    public init(http: any HTTPFetching, key: String) { self.http = http; self.key = key }

    private func call(_ path: String) async throws -> Data {
        try await http.get(URL(string: "https://api.pitchapi.dev/v1/\(path)")!, headers: ["X-API-KEY": key])
    }
    func test() async throws { _ = try await call("leagues") }
    /// - Parameter codes: football-data.org's codes for the competitions.
    public func refs(_ codes: [String]) async throws -> [PitchRef] {
        var refs: [PitchRef] = []
        for league in codes.compactMap({ Catalogue.league(code: $0)?.pitch }) { refs += try Self.parseRefs(await call("leagues/\(league)/matches?status=all")) }
        return refs
    }
    public func live(_ id: String) async throws -> LiveFootball { try Self.parseLive(await call("matches/\(id)/live")) }

    struct Envelope<T: Decodable>: Decodable { var data: T }
    struct TeamDTO: Decodable { var id: String?; var name: String }
    struct MatchesDTO: Decodable {
        struct Match: Decodable { var id: String; var time_utc: String?; var home_team: TeamDTO; var away_team: TeamDTO }
        var matches: [Match]
    }
    struct LiveDTO: Decodable {
        struct Clock: Decodable { var period: String?; var display: String? }
        struct Player: Decodable { var name: String? }
        struct Event: Decodable { var type: String; var minute: Int; var added: Int?; var team_id: String?; var player: Player? }
        var match_id: String; var status: String; var live: Bool; var clock: Clock?
        var score_home: Int?; var score_away: Int?; var home_team: TeamDTO; var events: [Event]?; var fetched_at: String?
    }
    public static func parseRefs(_ data: Data) throws -> [PitchRef] {
        try decode(Envelope<MatchesDTO>.self, data).data.matches.compactMap { row in
            guard let kickoff = Dates.iso(row.time_utc) else { return nil }
            return PitchRef(id: row.id, kickoff: kickoff, home: .init(id: row.home_team.id ?? "", name: row.home_team.name), away: .init(id: row.away_team.id ?? "", name: row.away_team.name))
        }
    }
    public static func parseLive(_ data: Data) throws -> LiveFootball {
        let dto = try decode(Envelope<LiveDTO>.self, data).data
        let events = (dto.events ?? []).map { FootballEvent(minute: $0.minute, added: $0.added ?? 0, kind: $0.type, player: $0.player?.name ?? "", isHome: $0.team_id == dto.home_team.id) }
        return LiveFootball(id: dto.match_id, status: dto.status, live: dto.live, clock: dto.clock?.display, period: dto.clock?.period, homeScore: dto.score_home, awayScore: dto.score_away, events: events, snapshotAt: Dates.iso(dto.fetched_at))
    }
}

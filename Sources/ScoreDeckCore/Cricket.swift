import Foundation

public struct CricketProvider: Sendable {
    let http: any HTTPFetching
    let key: String
    public init(http: any HTTPFetching, key: String) { self.http = http; self.key = key }

    public struct Reply<T: Sendable>: Sendable { public var value: T; public var used: Int?; public var limit: Int? }

    private func call(_ path: String, _ items: [URLQueryItem]) async throws -> Data {
        var parts = URLComponents(string: "https://api.cricapi.com/v1/\(path)")!
        parts.queryItems = items + [URLQueryItem(name: "apikey", value: key)]
        return try await http.get(parts.url!, headers: [:])
    }
    public func series(search: String) async throws -> Reply<[CricketSeries]> {
        try Self.parseSeries(await call("series", [.init(name: "offset", value: "0"), .init(name: "search", value: search)]))
    }
    public func matches(series id: String) async throws -> Reply<[CricketMatch]> {
        try Self.parseSeriesMatches(await call("series_info", [.init(name: "id", value: id)]))
    }
    public func match(_ id: String) async throws -> Reply<CricketMatch> {
        try Self.parseMatch(await call("match_info", [.init(name: "id", value: id)]))
    }
    public func table(series id: String) async throws -> Reply<[CricketRow]> {
        try Self.parseTable(await call("series_points", [.init(name: "id", value: id)]))
    }

    /// Costs one request for the search and one for each player checked. Two Indian players are called Rohit Sharma, so the birthday decides.
    public func career(name: String, birthday: DateComponents?, country: String, spend: @Sendable (Int, Int) async -> Void) async throws -> CricketCareer {
        struct Person: Decodable { var id: String; var name: String; var country: String? }
        let (found, info) = try Self.open([Person].self, await call("players", [.init(name: "offset", value: "0"), .init(name: "search", value: name)]))
        if let info, let used = info.hitsToday, let limit = info.hitsLimit { await spend(used, limit) }
        let people = found.filter { $0.name.caseInsensitiveCompare(name) == .orderedSame && ($0.country == nil || $0.country == country) }
        for person in people.prefix(3) {
            let (player, info) = try Self.open(PlayerDTO.self, await call("players_info", [.init(name: "id", value: person.id)]))
            if let info, let used = info.hitsToday, let limit = info.hitsLimit { await spend(used, limit) }
            if Self.matches(player, birthday) ?? (people.count == 1) { return Self.career(player) }
        }
        throw FetchError.notFound
    }
    struct PlayerDTO: Decodable {
        struct Stat: Decodable { var fn: String; var matchtype: String; var stat: String; var value: String }
        var dateOfBirth: String?; var stats: [Stat]?
    }
    /// Nil when either birthday is unknown.
    static func matches(_ player: PlayerDTO, _ birthday: DateComponents?) -> Bool? {
        guard let birthday, let text = player.dateOfBirth else { return nil }
        let parts = text.prefix(10).split(separator: "-").compactMap { Int($0) }
        return parts == [birthday.year, birthday.month, birthday.day].compactMap { $0 }
    }
    static func career(_ player: PlayerDTO) -> CricketCareer {
        // Figures are listed twice, an older set first, so later values replace earlier ones.
        var all: [String: String] = [:]
        for stat in player.stats ?? [] {
            func clean(_ text: String) -> String { text.trimmingCharacters(in: .whitespaces).lowercased() }
            all["\(clean(stat.fn)) \(clean(stat.matchtype)) \(clean(stat.stat))"] = stat.value.trimmingCharacters(in: .whitespaces)
        }
        let formats = [("test", "Tests"), ("odi", "ODIs"), ("t20", "T20Is"), ("ipl", "IPL")]
        return CricketCareer(rows: formats.compactMap { key, label in
            func bat(_ stat: String) -> String { all["batting \(key) \(stat)"] ?? "–" }
            func bowl(_ stat: String) -> String { all["bowling \(key) \(stat)"] ?? "–" }
            let matches = all["batting \(key) m"] ?? all["bowling \(key) m"] ?? "0"
            guard matches != "0" else { return nil }
            return .init(format: label, matches: matches, runs: bat("runs"), average: bat("avg"), strikeRate: bat("sr"), best: bat("hs"), hundreds: bat("100"), fifties: bat("50"),
                         wickets: bowl("wkts"), bowlingAverage: bowl("avg"), economy: bowl("econ"), bestBowling: bowl("bbi"))
        })
    }

    // MARK: Decoding

    struct Envelope<T: Decodable>: Decodable {
        struct Info: Decodable { var hitsToday: Int?; var hitsLimit: Int? }
        var status: String?, reason: String?, data: T?, info: Info?
    }
    struct SeriesDTO: Decodable { var id: String; var name: String; var startDate: String?; var endDate: String?; var matches: Int? }
    struct MatchDTO: Decodable {
        struct Team: Decodable { var name: String; var shortname: String?; var img: String? }
        struct Score: Decodable { var r: Int?; var w: Int?; var o: Double?; var inning: String? }
        var id: String, name: String
        var matchType: String?, status: String?, venue: String?, dateTimeGMT: String?
        var teams: [String]?, teamInfo: [Team]?, score: [Score]?
        var matchStarted: Bool?, matchEnded: Bool?
    }
    struct SeriesInfoDTO: Decodable { var matchList: [MatchDTO]? }
    struct TableDTO: Decodable { var teamname: String; var shortname: String?; var matches: Int?, wins: Int?, loss: Int?, ties: Int?, nr: Int? }

    private static func open<T: Decodable>(_ type: T.Type, _ data: Data) throws -> (T, Envelope<T>.Info?) {
        let envelope = try decode(Envelope<T>.self, data)
        guard envelope.status == "success", let value = envelope.data else {
            let reason = (envelope.reason ?? "").lowercased()
            if reason.contains("api key") || reason.contains("apikey") { throw FetchError.unauthorized }
            if reason.contains("limit") || reason.contains("blocked") { throw FetchError.rateLimited(retryAfter: nil) }
            if reason.contains("not found") { throw FetchError.notFound }
            throw FetchError.badData
        }
        return (value, envelope.info)
    }

    public static func parseSeries(_ data: Data) throws -> Reply<[CricketSeries]> {
        let (rows, info) = try open([SeriesDTO].self, data)
        let series = rows.compactMap { row -> CricketSeries? in
            let named = row.name.firstMatch(of: /20\d\d/).flatMap { Int($0.output) }
            let year = named ?? Int((row.startDate ?? "").prefix(4)) ?? Calendar.utc.component(.year, from: .now)
            // Some series come with only an end, so assume they last a month.
            guard let start = row.startDate.flatMap({ Dates.loose($0, year: year) }) ?? row.endDate.flatMap({ Dates.loose($0, year: year) })?.addingTimeInterval(-30 * 86400) else { return nil }
            let startYear = Calendar.utc.component(.year, from: start)
            var end = row.endDate.flatMap { Dates.loose($0, year: startYear) } ?? start
            if end < start { end = row.endDate.flatMap { Dates.loose($0, year: startYear + 1) } ?? start }
            return CricketSeries(id: row.id, name: row.name, start: start, end: end.addingTimeInterval(86400), matchCount: row.matches ?? 0)
        }
        return Reply(value: series, used: info?.hitsToday, limit: info?.hitsLimit)
    }
    public static func parseSeriesMatches(_ data: Data) throws -> Reply<[CricketMatch]> {
        let (value, info) = try open(SeriesInfoDTO.self, data)
        return Reply(value: (value.matchList ?? []).compactMap(convert).sorted { $0.start < $1.start }, used: info?.hitsToday, limit: info?.hitsLimit)
    }
    public static func parseMatch(_ data: Data) throws -> Reply<CricketMatch> {
        let (value, info) = try open(MatchDTO.self, data)
        guard let match = convert(value) else { throw FetchError.badData }
        return Reply(value: match, used: info?.hitsToday, limit: info?.hitsLimit)
    }
    public static func parseTable(_ data: Data) throws -> Reply<[CricketRow]> {
        let (rows, info) = try open([TableDTO].self, data)
        let table = rows.map { CricketRow(team: $0.teamname, short: $0.shortname ?? String($0.teamname.prefix(3)).uppercased(), played: $0.matches ?? 0, won: $0.wins ?? 0, lost: $0.loss ?? 0, tied: $0.ties ?? 0, noResult: $0.nr ?? 0) }
        return Reply(value: table.sorted { ($0.points, $1.team) > ($1.points, $0.team) }, used: info?.hitsToday, limit: info?.hitsLimit)
    }

    static func convert(_ dto: MatchDTO) -> CricketMatch? {
        guard let start = Dates.utc(dto.dateTimeGMT), let names = dto.teams, names.count == 2 else { return nil }
        let teams = names.map { name -> CricketTeam in
            let info = dto.teamInfo?.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }
            // A play-off whose sides are not known yet.
            if name.lowercased() == "tbc" { return CricketTeam(name: "TBC", short: "TBC") }
            return CricketTeam(name: name.replacing("Up Warriorz", with: "UP Warriorz"), short: info?.shortname ?? String(name.prefix(3)).uppercased(), image: info?.img.flatMap(URL.init))
        }
        var innings: [Innings] = []
        for score in dto.score ?? [] {
            let index = battingTeam(label: score.inning ?? "", teams: names, previous: innings.last?.teamIndex)
            innings.append(Innings(teamIndex: index, runs: score.r ?? 0, wickets: score.w ?? 0, overs: score.o ?? 0))
        }
        return CricketMatch(id: dto.id, name: dto.name, format: format(dto), status: dto.status ?? "", venue: dto.venue ?? "", start: start, teams: teams, innings: innings, started: dto.matchStarted ?? false, ended: dto.matchEnded ?? false)
    }

    /// Labels are usually "India Inning 1" but can name both teams ("Uttar Pradesh,Kerala Inning 1").
    static func battingTeam(label: String, teams: [String], previous: Int?) -> Int {
        let text = label.lowercased().replacing(/\s+inning.*$/, with: "").trimmingCharacters(in: .whitespaces)
        if let exact = teams.firstIndex(where: { $0.lowercased() == text }) { return exact }
        return previous.map { 1 - $0 } ?? 0
    }

    /// matchType is missing on some matches, so fall back to the name.
    static func format(_ dto: MatchDTO) -> CricketFormat {
        if let type = dto.matchType?.lowercased(), let format = CricketFormat(rawValue: type) { return format }
        let name = dto.name.lowercased()
        if name.contains("t20") || name.contains("premier league") { return .t20 }
        if name.contains("odi") { return .odi }
        return name.contains("test") ? .test : .other
    }

    /// Keeps a country's senior men's and women's series; drops A teams, under-19s, domestic cups and others.
    public static func isSenior(_ name: String, team: String) -> Bool {
        let text = name.lowercased(), team = team.lowercased()
        if ["u19", "under-19", "under 19", "softball", "legends", "masters", "postponed", "cancelled", "premier league", "emerging"].contains(where: text.contains) { return false }
        if name.contains(/\bA\b/) { return false }
        if ["tri-series", "tri-nation", "tri series", "quadrangular"].contains(where: text.contains) { return text.contains(team) }
        return ["tour of \(team)", "\(team) tour of", "\(team) women tour of", "\(team) vs", "vs \(team)", "\(team) in "].contains(where: text.contains)
    }
    static func isWomens(_ name: String) -> Bool { name.localizedCaseInsensitiveContains("women") }
    public static func isMajorTournament(_ name: String) -> Bool {
        let text = name.lowercased()
        if ["u19", "under-19", "under 19", "league", "qualif", "legends", "region", "masters", "softball"].contains(where: text.contains) { return false }
        return text.contains("world cup") || text.contains("asia cup") || text.contains("champions trophy")
    }
}

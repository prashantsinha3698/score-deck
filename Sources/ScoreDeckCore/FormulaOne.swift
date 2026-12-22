import Foundation

public struct OpenF1Provider: Sendable {
    let http: any HTTPFetching
    public init(http: any HTTPFetching) { self.http = http }

    public func sessions(years: [Int]) async throws -> [F1Session] {
        var all: [F1Session] = []
        for year in years {
            let meetings = try await http.get(URL(string: "https://api.openf1.org/v1/meetings?year=\(year)")!, headers: [:])
            let sessions = try await http.get(URL(string: "https://api.openf1.org/v1/sessions?year=\(year)")!, headers: [:])
            all += try Self.parse(sessions: sessions, meetings: meetings)
        }
        return all.sorted { $0.start < $1.start }
    }
    /// The drivers in the most recent session, with their photos and team colours.
    public func drivers() async throws -> [F1Driver] {
        try Self.parseDrivers(await http.get(URL(string: "https://api.openf1.org/v1/drivers?session_key=latest")!, headers: [:]))
    }
    struct DriverDTO: Decodable {
        var driver_number: Int; var name_acronym: String?; var full_name: String?; var last_name: String?; var first_name: String?
        var team_name: String?; var team_colour: String?; var headshot_url: String?
    }
    public static func parseDrivers(_ data: Data) throws -> [F1Driver] {
        try decode([DriverDTO].self, data).map { row in
            // The same photo is published at a larger size.
            let photo = row.headshot_url.flatMap { $0.isEmpty ? nil : URL(string: $0.replacing("/1col/", with: "/2col/")) }
            return F1Driver(number: row.driver_number, acronym: row.name_acronym ?? "", name: [row.first_name, row.last_name].compactMap { $0 }.joined(separator: " "), surname: row.last_name ?? row.full_name ?? "",
                            team: row.team_name ?? "", colour: row.team_colour ?? "", photo: photo)
        }
    }
    struct MeetingDTO: Decodable { var meeting_key: Int; var meeting_name: String }
    struct SessionDTO: Decodable {
        var session_key: Int; var meeting_key: Int; var session_name: String; var date_start: String; var date_end: String
        var circuit_short_name: String?; var country_name: String?; var is_cancelled: Bool?
    }
    public static func parse(sessions: Data, meetings: Data) throws -> [F1Session] {
        let names = Dictionary(try decode([MeetingDTO].self, meetings).map { ($0.meeting_key, $0.meeting_name) }, uniquingKeysWith: { $1 })
        return try decode([SessionDTO].self, sessions).compactMap { row in
            guard let start = Dates.iso(row.date_start), let end = Dates.iso(row.date_end) else { return nil }
            return F1Session(id: row.session_key, meeting: row.meeting_key, meetingName: names[row.meeting_key] ?? row.country_name ?? "Grand Prix", circuit: row.circuit_short_name ?? "", country: row.country_name ?? "", name: row.session_name, start: start, end: end, cancelled: row.is_cancelled ?? false)
        }
    }
    public static func weekends(_ sessions: [F1Session]) -> [F1Weekend] {
        Dictionary(grouping: sessions.filter { !$0.cancelled }, by: \.meeting).map { key, group in
            let sorted = group.sorted { $0.start < $1.start }
            return F1Weekend(id: key, name: sorted[0].meetingName, circuit: sorted[0].circuit, country: sorted[0].country, sessions: sorted, isTesting: sorted[0].isTesting)
        }.sorted { $0.start < $1.start }
    }
}

public struct JolpicaProvider: Sendable {
    let http: any HTTPFetching
    public init(http: any HTTPFetching) { self.http = http }
    public struct Season: Codable, Sendable { public var drivers: F1Standings; public var constructors: F1Standings; public var lastRace: F1RaceResult? }

    /// A new season is empty until its first race, so fall back to the previous one.
    public func latestSeason(year: Int) async throws -> Season {
        if let season = try await season(year) { return season }
        if let season = try await season(year - 1) { return season }
        throw FetchError.badData
    }
    private func season(_ year: Int) async throws -> Season? {
        func get(_ path: String) async throws -> Data { try await http.get(URL(string: "https://api.jolpi.ca/ergast/f1/\(year)/\(path).json")!, headers: [:]) }
        guard let drivers = try Self.parseStandings(await get("driverstandings")) else { return nil }
        guard let constructors = try Self.parseStandings(await get("constructorstandings")) else { return nil }
        return Self.placed(Season(drivers: drivers, constructors: constructors, lastRace: try Self.parseRace(await get("last/results"))))
    }
    /// The standings list every team a driver has raced for this year, not always the current one last. The last race knows.
    static func placed(_ season: Season) -> Season {
        var season = season
        let teams = Dictionary((season.lastRace?.rows ?? []).map { ($0.id, $0.team) }, uniquingKeysWith: { first, _ in first })
        for index in season.drivers.rows.indices { if let team = teams[season.drivers.rows[index].id], !team.isEmpty { season.drivers.rows[index].detail = team } }
        return season
    }
    /// "RB F1 Team" is Racing Bulls everywhere in the app.
    private static func team(_ name: String?) -> String { name.map { F1Team($0)?.name ?? $0 } ?? "" }

    struct Root<T: Decodable>: Decodable { var MRData: T }
    struct Driver: Decodable { var driverId: String; var givenName: String; var familyName: String }
    struct Constructor: Decodable { var constructorId: String; var name: String; var nationality: String? }
    struct StandingsDTO: Decodable {
        struct Table: Decodable { var StandingsLists: [List] }
        struct List: Decodable { var season: String; var round: String; var DriverStandings: [Row]?; var ConstructorStandings: [Row]? }
        struct Row: Decodable { var position: String?; var points: String; var wins: String; var Driver: Driver?; var Constructors: [Constructor]?; var Constructor: Constructor? }
        var StandingsTable: Table
    }
    struct RaceDTO: Decodable {
        struct Table: Decodable { var Races: [Race] }
        struct Race: Decodable {
            struct Circuit: Decodable { var circuitName: String }
            struct Result: Decodable { struct Time: Decodable { var time: String }; var positionText: String; var points: String; var status: String?; var laps: String?; var Driver: Driver; var Constructor: Constructor?; var Time: Time? }
            var raceName: String; var date: String; var Circuit: Circuit; var Results: [Result]?
        }
        var RaceTable: Table
    }
    public static func parseStandings(_ data: Data) throws -> F1Standings? {
        guard let list = try decode(Root<StandingsDTO>.self, data).MRData.StandingsTable.StandingsLists.first else { return nil }
        let rows = (list.DriverStandings ?? list.ConstructorStandings ?? []).enumerated().map { index, row in
            F1Standing(id: row.Driver?.driverId ?? row.Constructor?.constructorId ?? "\(index)", position: row.position.flatMap(Int.init) ?? index + 1,
                       name: row.Driver.map { "\($0.givenName) \($0.familyName)" } ?? team(row.Constructor?.name),
                       detail: team(row.Constructors?.last?.name), points: row.points, wins: row.wins)
        }
        return rows.isEmpty ? nil : F1Standings(season: list.season, round: list.round, rows: rows)
    }
    public static func parseRace(_ data: Data) throws -> F1RaceResult? {
        guard let race = try decode(Root<RaceDTO>.self, data).MRData.RaceTable.Races.first, let date = Dates.day(race.date) else { return nil }
        return F1RaceResult(name: race.raceName, circuit: race.Circuit.circuitName, date: date, rows: (race.Results ?? []).map {
            .init(id: $0.Driver.driverId, position: Int($0.positionText) == nil ? "–" : $0.positionText, driver: "\($0.Driver.givenName) \($0.Driver.familyName)", team: team($0.Constructor?.name), outcome: $0.Time?.time ?? $0.status ?? "", points: $0.points)
        })
    }
}

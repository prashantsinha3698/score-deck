import Foundation

/// Games from BALLDONTLIE. Its free key gives teams, players and games, five requests a minute and no tables.
public struct BallDontLieProvider: Sendable {
    let http: any HTTPFetching
    let key: String
    public init(http: any HTTPFetching, key: String) { self.http = http; self.key = key }
    static let cupFinal = "NBA Cup final"
    /// Requests a minute, one fewer than it allows.
    public static let pace = 4

    private func call(_ path: String, _ query: [(String, String)]) async throws -> Data {
        var address = URLComponents(string: "https://api.balldontlie.io/v1/\(path)")!
        address.queryItems = query.map { URLQueryItem(name: $0.0, value: $0.1) }
        return try await http.get(address.url!, headers: ["Authorization": key])
    }
    func test() async throws { _ = try await call("teams", []) }
    /// Days are New York's: "2026-12-18".
    /// - Parameter wait: called before each page after the first, to keep to the pace.
    public func games(from: String, to: String, wait: @Sendable () async throws -> Void = {}) async throws -> [Game] {
        var all: [Game] = [], cursor: Int?
        // A whole season is 14 pages.
        for page in 0..<20 {
            if page > 0 { try await wait() }
            let (games, next) = try Self.parse(await call("games", [("start_date", from), ("end_date", to), ("per_page", "100")] + (cursor.map { [("cursor", "\($0)")] } ?? [])))
            all += games
            guard let next else { break }
            cursor = next
        }
        return all
    }

    struct Reply: Decodable {
        struct Team: Decodable { var abbreviation: String }
        struct Meta: Decodable { var next_cursor: Int? }
        struct Row: Decodable {
            var date: String, datetime: String?, status: String, status_state: String?, period: Int?, time: String?
            var postseason: Bool?, postponed: Bool?, ist_stage: String?
            var home_team: Team, visitor_team: Team, home_team_score: Int?, visitor_team_score: Int?
            var home_q1: Int?, home_q2: Int?, home_q3: Int?, home_q4: Int?, home_ot1: Int?, home_ot2: Int?, home_ot3: Int?
            var visitor_q1: Int?, visitor_q2: Int?, visitor_q3: Int?, visitor_q4: Int?, visitor_ot1: Int?, visitor_ot2: Int?, visitor_ot3: Int?
        }
        var data: [Row], meta: Meta?
    }
    static func parse(_ data: Data, league: String = "basketball/nba") throws -> (games: [Game], next: Int?) {
        let reply = try decode(Reply.self, data)
        return (reply.data.compactMap { row in
            // Without a time, noon in New York keeps the game on its own day.
            guard let start = Dates.iso(row.datetime) ?? Dates.iso("\(row.date)T17:00:00Z") else { return nil }
            let state = row.status_state ?? (row.status == "Final" ? "final" : (row.period ?? 0) > 0 ? "in_progress" : "scheduled")
            let phase: Game.Phase = switch state {
            case _ where row.postponed == true: .postponed
            case "final": .finished
            case "in_progress", "delayed", "suspended": (row.period ?? 0) > 0 ? .playing : .scheduled
            case "postponed", "canceled", "abandoned": .postponed
            default: .scheduled
            }
            let hasPlayed = phase == .playing || phase == .finished
            func side(_ team: Reply.Team, _ score: Int?, _ periods: [Int?]) -> Game.Side? {
                guard let entry = Catalogue.team(short: team.abbreviation, league: league) else { return nil }
                return Game.Side(team: entry.id, name: entry.name, short: entry.short, score: hasPlayed ? score : nil, periods: hasPlayed ? periods.prefix { $0 != nil }.compactMap { $0 } : [])
            }
            guard let home = side(row.home_team, row.home_team_score, [row.home_q1, row.home_q2, row.home_q3, row.home_q4, row.home_ot1, row.home_ot2, row.home_ot3]),
                  let away = side(row.visitor_team, row.visitor_team_score, [row.visitor_q1, row.visitor_q2, row.visitor_q3, row.visitor_q4, row.visitor_ot1, row.visitor_ot2, row.visitor_ot3]) else { return nil }
            // "Q3 4:21", "3:44", "Half" or "END Q1".
            let words = row.time ?? "", clock = words.firstMatch(of: /\d*:\d\d(\.\d)?|\d+\.\d/).map { String($0.output.0) } ?? ""
            let isBreak = phase == .playing && (row.status == "Halftime" || words.localizedCaseInsensitiveContains("half") || words.localizedCaseInsensitiveContains("end"))
            var game = Game(league: league, source: .ballDontLie, start: start, phase: phase, period: row.period ?? 0, clock: phase == .playing ? clock : "", isBreak: isBreak, home: home, away: away)
            game.timeConfirmed = row.datetime != nil
            game.note = row.ist_stage == "Championship" ? cupFinal : row.ist_stage == nil ? "" : "NBA Cup"
            game.isPostseason = row.postseason ?? false
            return game
        }, reply.meta?.next_cursor)
    }
}

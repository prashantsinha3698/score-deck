import Foundation

/// A value together with the moment it was fetched, so its age can always be shown.
public struct Cached<Value: Codable & Sendable>: Codable, Sendable {
    public var value: Value
    public var fetchedAt: Date
    public init(_ value: Value, at fetchedAt: Date) { self.value = value; self.fetchedAt = fetchedAt }
    public func age(_ now: Date) -> TimeInterval { now.timeIntervalSince(fetchedAt) }
}

// MARK: Cricket

public enum CricketFormat: String, Codable, Sendable {
    case test, odi, t20, other
    public var label: String {
        switch self { case .test: "Test"; case .odi: "ODI"; case .t20: "T20"; case .other: "Match" }
    }
    /// Expected length of one day's play, used only to budget requests.
    public var playLength: TimeInterval {
        switch self { case .test: 7.5 * 3600; case .odi: 8.5 * 3600; case .t20, .other: 4 * 3600 }
    }
    /// After this long, a match with no final result is no longer treated as in progress.
    public var longestSpan: TimeInterval {
        switch self { case .test: 5 * 86400; case .odi: 12 * 3600; case .t20, .other: 7 * 3600 }
    }
}

public struct CricketTeam: Codable, Hashable, Sendable {
    public var name: String
    public var short: String
    public var image: URL?
}

public struct Innings: Codable, Hashable, Sendable {
    public var teamIndex: Int
    public var runs: Int
    public var wickets: Int
    public var overs: Double
    public var oversText: String { Self.text(overs: overs) }
    public static func text(overs: Double) -> String { overs == overs.rounded() ? String(Int(overs)) : String(format: "%.1f", overs) }
    public var score: String { wickets >= 10 ? "\(runs)" : "\(runs)/\(wickets)" }
}

public struct CricketSeries: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var start: Date
    public var end: Date
    public var matchCount: Int
}

public struct CricketMatch: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var format: CricketFormat
    public var status: String
    public var venue: String
    public var start: Date
    public var teams: [CricketTeam]
    public var innings: [Innings]
    public var started: Bool
    public var ended: Bool
    /// The catalogue's id for the league it is in. Set from the list of series, because a match does not say.
    public var league: String? = nil

    /// "2nd ODI" from "India vs Sri Lanka, 2nd ODI, Sri Lanka tour of India, 2026".
    public var title: String {
        let parts = name.components(separatedBy: ", ")
        return parts.count > 1 ? parts[1] : format.label
    }
    public var isWomen: Bool { teams.contains { $0.name.hasSuffix("Women") } }
    public var atStumps: Bool { status.localizedCaseInsensitiveContains("stumps") }
    public var batting: Innings? { innings.last }

    /// The scheduled window is open and no result is known. Says nothing about data freshness.
    public func inWindow(_ now: Date) -> Bool {
        !ended && now >= start && now < start.addingTimeInterval(format.longestSpan)
    }
    public func inProgress(_ now: Date) -> Bool { started && inWindow(now) }
    public func innings(of team: Int) -> [Innings] { innings.filter { $0.teamIndex == team } }
}

/// A league's table. From ESPN it has league matches only; from CricketData the points include play-off wins.
public struct CricketTable: Codable, Hashable, Sendable {
    /// The series it belongs to.
    public var season: String
    public var name: String
    public var end: Date
    public var rows: [CricketRow]
    public var isFromESPN = false
    public init(season: String, name: String, end: Date, rows: [CricketRow], isFromESPN: Bool = false) { self.season = season; self.name = name; self.end = end; self.rows = rows; self.isFromESPN = isFromESPN }
}

public struct CricketRow: Codable, Hashable, Sendable, Identifiable {
    public var id: String { team }
    public var team: String
    public var short: String
    public var played: Int, won: Int, lost: Int, tied: Int, noResult: Int
    /// ESPN's own count and badge. CricketData sends neither.
    public var total: Int? = nil
    public var image: URL? = nil
    public var points: Int { total ?? won * 2 + tied + noResult }
}

public struct CricketQuota: Codable, Sendable, Equatable {
    public var used: Int
    public var limit: Int
    public var at: Date
    public init(used: Int, limit: Int, at: Date) { self.used = used; self.limit = limit; self.at = at }
    /// Assumes the allowance resets at midnight UTC. The next response corrects it either way.
    public func remaining(_ now: Date) -> Int {
        Calendar.utc.isDate(at, inSameDayAs: now) ? max(0, limit - used) : limit
    }
}

// MARK: Football

public struct FootballTeam: Codable, Hashable, Sendable {
    public var name: String
    public var short: String
    public var image: URL?
    /// The service it came from and its id there, such as "fd-86". Missing from scores saved before version 1.8.
    public var key: String? = nil
}

public struct FootballMatch: Codable, Hashable, Sendable, Identifiable {
    public enum Phase: String, Codable, Sendable { case scheduled, live, halfTime, finished, postponed }
    public enum Source: String, Codable, Sendable { case footballData, sportsDB, espn }
    public var id: String
    public var competition: String
    public var kickoff: Date
    public var timeConfirmed: Bool
    public var phase: Phase
    public var home: FootballTeam
    public var away: FootballTeam
    public var homeScore: Int?
    public var awayScore: Int?
    public var source: Source
    /// ESPN's short name for the competition, such as "uefa.nations". Missing from matches saved before version 2.5.
    public var cup: String? = nil
    /// Goals in a shoot-out, for a match that had one.
    public var homePens: Int? = nil
    public var awayPens: Int? = nil

    public func inWindow(_ now: Date) -> Bool {
        timeConfirmed && phase != .finished && phase != .postponed
            && now >= kickoff && now < kickoff.addingTimeInterval(3 * 3600)
    }
}

public struct FootballRow: Codable, Hashable, Sendable, Identifiable {
    public var id: Int { position }
    public var position: Int
    public var team: FootballTeam
    public var played: Int, won: Int, drawn: Int, lost: Int, goalDifference: Int, points: Int
}

/// Links a match to PitchAPI's own identifier.
public struct PitchRef: Codable, Hashable, Sendable {
    public struct Side: Codable, Hashable, Sendable { public var id: String; public var name: String }
    public var id: String
    public var kickoff: Date
    public var home: Side
    public var away: Side
}

public struct FootballEvent: Codable, Hashable, Sendable {
    public var minute: Int
    public var added: Int
    public var kind: String
    public var player: String
    public var isHome: Bool
    /// The assist for a goal, or the player going off for a substitution.
    public var other: String? = nil
    /// The player went off hurt.
    public var injured: Bool? = nil
    public var clock: String { added > 0 ? "\(minute)+\(added)'" : "\(minute)'" }
    public var isGoal: Bool { ["goal", "own_goal", "penalty"].contains(kind) }
    public var isRed: Bool { ["red_card", "second_yellow"].contains(kind) }
}

public struct LiveFootball: Codable, Hashable, Sendable {
    public var id: String
    public var status: String
    public var live: Bool
    public var clock: String?
    public var period: String?
    public var homeScore: Int?
    public var awayScore: Int?
    public var events: [FootballEvent]
    /// When the provider took the snapshot, which can be earlier than when we fetched it.
    public var snapshotAt: Date?
}

// MARK: Formula 1

public struct F1Driver: Codable, Hashable, Sendable, Identifiable {
    public var id: Int { number }
    public var number: Int
    public var acronym: String
    public var name: String
    public var surname: String
    public var team: String
    public var colour: String
    public var photo: URL?
}

public struct F1Session: Codable, Hashable, Sendable, Identifiable {
    public var id: Int
    public var meeting: Int
    public var meetingName: String
    public var circuit: String
    public var country: String
    public var name: String
    public var start: Date
    public var end: Date
    public var cancelled: Bool
    public var isTesting: Bool { meetingName.localizedCaseInsensitiveContains("testing") }
    public var isRace: Bool { name == "Race" }
}

public struct F1Weekend: Identifiable, Hashable, Sendable {
    public var id: Int
    public var name: String
    public var circuit: String
    public var country: String
    public var sessions: [F1Session]
    public var isTesting: Bool
    public var start: Date { sessions.first?.start ?? .distantPast }
    public var end: Date { sessions.last?.end ?? .distantPast }
}

public struct F1Standing: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var position: Int
    public var name: String
    public var detail: String
    public var points: String
    public var wins: String
}

public struct F1Standings: Codable, Sendable {
    public var season: String
    public var round: String
    public var rows: [F1Standing]
}

public struct F1RaceResult: Codable, Sendable {
    public struct Row: Codable, Hashable, Sendable, Identifiable {
        public var id: String
        public var position: String
        public var driver: String
        public var team: String
        public var outcome: String
        public var points: String
    }
    public var name: String
    public var circuit: String
    public var date: Date
    public var rows: [Row]
}

extension Calendar {
    public static let utc: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = .gmt; return c }()
    public static let ist: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Asia/Kolkata")!; return c }()
}

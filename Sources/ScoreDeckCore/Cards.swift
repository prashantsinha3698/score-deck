import Foundation

/// Full detail for one match: the scorecard for cricket, line-ups and statistics for football.

public struct ESPNRef: Codable, Hashable, Sendable {
    public enum Sport: String, Codable, Sendable { case cricket, soccer, basketball }
    public var sport: Sport
    public var league: String
    public var event: String
    public init(sport: Sport, league: String, event: String) { self.sport = sport; self.league = league; self.event = event }
    /// Every game in the league, with the score of each.
    public static func all(_ league: String) -> ESPNRef? {
        let part = league.split(separator: "/").map(String.init)
        return part.count == 2 ? Sport(rawValue: part[0]).map { ESPNRef(sport: $0, league: part[1], event: "") } : nil
    }
    /// What ESPN's push service calls it.
    public var topic: String {
        switch sport {
        case .cricket, .soccer: "gp-\(sport.rawValue)-\(event)"
        case .basketball: event.isEmpty ? "event-\(sport.rawValue)-\(league)" : "gp-\(sport.rawValue)-\(league)-\(event)"
        }
    }
}

public enum MatchState: String, Codable, Sendable { case before = "pre", playing = "in", over = "post" }

public struct CricketCard: Codable, Hashable, Sendable {
    public struct Player: Codable, Hashable, Sendable, Identifiable {
        public var id: String
        public var name: String
        public var photo: URL?
        public var role: String
        public var styles: [String]
        public var team: String
        public var isCaptain: Bool
    }
    public struct Batter: Codable, Hashable, Sendable, Identifiable {
        public var id: String { player.id }
        public var player: Player
        public var runs: Int, balls: Int, fours: Int, sixes: Int
        public var strikeRate: String
        public var out: Bool
        public var dismissal: String
        public var onStrike: Bool
        public var atCrease: Bool
    }
    public struct Bowler: Codable, Hashable, Sendable, Identifiable {
        public var id: String { player.id }
        public var player: Player
        public var overs: String
        public var maidens: Int, runs: Int, wickets: Int
        public var economy: String
        public var bowling: Bool
    }
    public struct Wicket: Codable, Hashable, Sendable { public var number: Int, runs: Int; public var over: String; public var name: String }
    public struct Innings: Codable, Hashable, Sendable, Identifiable {
        public var id: Int { number }
        public var number: Int
        public var team: String
        public var runs: Int, wickets: Int
        public var overs: Double
        public var target: Int
        public var extras: Int
        public var runRate: String
        public var isCurrent: Bool
        public var batters: [Batter]
        public var bowlers: [Bowler]
        public var falls: [Wicket]
    }
    public struct Ball: Codable, Hashable, Sendable, Identifiable {
        public enum Kind: String, Codable, Sendable { case wicket, six, four, runs, dot, extra }
        public var id: Int
        public var over: Int
        public var kind: Kind
        public var label: String
        public var text: String
        /// Wides and no-balls are bowled again, so they do not count towards the six.
        public var counts: Bool { !label.contains("WD") && !label.contains("NB") }
        /// Everything the ball added to the score.
        public var runs: Int { label.split { !$0.isNumber }.compactMap { Int($0) }.reduce(0, +) + (label == "WD" || label.hasPrefix("NB") ? 1 : 0) }
    }
    /// The scorer's running notes: "Drinks: India - 112/0 in 16.0 overs", "Over 13.6: Review by India (Bowling)…".
    public struct Note: Codable, Hashable, Sendable { public var id: String; public var text: String }
    public var event: String
    public var state: MatchState
    /// "Live", "Innings break", "Stumps", "Result".
    public var phase: String
    public var summary: String
    public var teams: [String]
    public var innings: [Innings]
    /// Oldest first. Only the last few overs are sent.
    public var balls: [Ball]
    public var squad: [Player]
    /// Missing from cards saved before version 1.5.
    public var notes: [Note]? = nil
    /// The winning side's name, once there is one.
    public var winner: String? = nil

    public var lastOver: [Ball] { balls.last.map { last in balls.filter { $0.over == last.over } } ?? [] }
    /// The over being bowled, or the one just finished. Empty when a new innings has not had a ball yet.
    public var currentOver: [Ball] {
        guard let current = innings.last(where: \.isCurrent), let last = balls.last, last.over / 1000 == current.number else { return [] }
        return lastOver
    }
    public var status: String {
        [["Live", "Result", "Scheduled"].contains(phase) ? "" : phase, summary].filter { !$0.isEmpty }.joined(separator: ". ")
    }
}

extension CricketMatch {
    /// This match with the score and status from a newer scorecard.
    public func updated(with card: CricketCard) -> CricketMatch {
        var match = self
        func index(_ team: String) -> Int? { teams.firstIndex { $0.name.caseInsensitiveCompare(team) == .orderedSame } }
        // Names can differ slightly between sources, so one exact match is enough to place the other side.
        func place(_ team: String) -> Int? {
            if let exact = index(team) { return exact }
            return card.teams.first { $0 != team }.flatMap(index).map { 1 - $0 }
        }
        let innings = card.innings.compactMap { row in
            place(row.team).map { ScoreDeckCore.Innings(teamIndex: $0, runs: row.runs, wickets: row.wickets, overs: row.overs) }
        }
        if !innings.isEmpty { match.innings = innings }
        if !card.status.isEmpty { match.status = card.status }
        match.started = started || card.state != .before
        match.ended = ended || card.state == .over
        return match
    }
}

public struct FootballCard: Codable, Hashable, Sendable {
    public struct Player: Codable, Hashable, Sendable, Identifiable {
        public var id: String
        public var name: String
        /// ESPN has few of these. Missing from cards saved before version 2.3.
        public var photo: URL? = nil
        public var number: String
        public var position: String
        public var starter: Bool
        public var cameOn: Bool
        public var wentOff: Bool
        /// Figures for this match, such as goals and shots.
        public var figures: [String: String]
    }
    public struct Side: Codable, Hashable, Sendable {
        public var id: String
        public var name: String
        public var colour: String
        public var score: Int?
        public var formation: String?
        public var players: [Player]
        public var figures: [String: String]
    }
    /// Something other than a goal, booking or substitution.
    public struct Notice: Codable, Hashable, Sendable {
        public enum Kind: String, Codable, Sendable {
            case kickOff, halfTime, secondHalf, extraTime, extraHalfTime, extraSecondHalf, shootOut
            case injury, drinks, delay, penaltyGiven, penaltyMissed, penaltySaved, addedTime
        }
        public var id: String
        public var kind: Kind
        public var clock: String
        /// The player it is about, or the minutes of added time.
        public var about: String
        public var isHome: Bool?
    }
    /// One penalty in a shoot-out.
    public struct Kick: Codable, Hashable, Sendable { public var player: String; public var isHome: Bool; public var number: Int; public var scored: Bool }
    public var event: String
    public var state: MatchState
    public var phase: String
    public var clock: String
    public var home: Side
    public var away: Side
    public var events: [FootballEvent]
    /// Both are missing from cards saved before version 1.5.
    public var notices: [Notice]? = nil
    public var kicks: [Kick]? = nil
    /// Penalties scored in a shoot-out, home then away. Nil when there was none.
    public var shootOutScore: (home: Int, away: Int)? {
        guard let kicks, !kicks.isEmpty else { return nil }
        return (kicks.count { $0.scored && $0.isHome }, kicks.count { $0.scored && !$0.isHome })
    }
    public var hasLineups: Bool { home.players.contains(where: \.starter) && away.players.contains(where: \.starter) }
    public var isHalfTime: Bool { phase.localizedCaseInsensitiveContains("halftime") || phase.localizedCaseInsensitiveContains("half time") }
}

/// Career figures from CricketData, fetched only when asked for.
public struct CricketCareer: Codable, Hashable, Sendable {
    public struct Row: Codable, Hashable, Sendable, Identifiable {
        public var id: String { format }
        public var format: String
        public var matches: String, runs: String, average: String, strikeRate: String, best: String, hundreds: String, fifties: String
        public var wickets: String, bowlingAverage: String, economy: String, bestBowling: String
    }
    public var rows: [Row]
}

public struct FootballSeason: Codable, Hashable, Sendable {
    public struct Row: Codable, Hashable, Sendable, Identifiable { public var id: String { name }; public var name: String; public var starts: String, goals: String, assists: String, shots: String }
    public var rows: [Row]
}

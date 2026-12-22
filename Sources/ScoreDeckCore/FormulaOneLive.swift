import Foundation

/// A session as ESPN has it: how far it has got and who is where.
public struct F1Card: Codable, Hashable, Sendable {
    public var session: F1Session
    public var state: MatchState
    /// The lap the leader is on. Zero before the first.
    public var lap: Int
    /// Full names, first place first.
    public var order: [String]
}

extension F1Session {
    /// The ones worth a reminder and a place at the notch. Practice and testing decide nothing.
    public var counts: Bool { !cancelled && !isTesting && ["Race", "Sprint", "Qualifying", "Sprint Qualifying"].contains(name) }
    public var hasLaps: Bool { name == "Race" || name == "Sprint" }
    public var match: String { "f1-\(id)" }
}

extension ESPNProvider {
    public func formulaOne(_ session: F1Session) async throws -> F1Card {
        try Self.formulaOne(JSON(await http.get(URL(string: "\(Self.site)racing/f1/scoreboard?dates=\(Self.day(session.start))")!, headers: [:])), session)
    }
    static func formulaOne(_ board: JSON, _ session: F1Session) throws -> F1Card {
        let code = ["Race": "Race", "Sprint": "SR", "Qualifying": "Qual", "Sprint Qualifying": "SS"][session.name]
        for event in board["events"].array {
            for item in event["competitions"].array where item["type"]["abbreviation"].string == code {
                guard let start = start(item), abs(start.timeIntervalSince(session.start)) < 12 * 3600, let state = item["status"]["type"]["state"].string.flatMap(MatchState.init) else { continue }
                let order = item["competitors"].array.sorted { ($0["order"].int ?? .max) < ($1["order"].int ?? .max) }.compactMap { $0["athlete"]["displayName"].string }
                return F1Card(session: session, state: state, lap: item["status"]["period"].int ?? 0, order: order)
            }
        }
        throw FetchError.notFound
    }
}

extension JolpicaProvider {
    /// How many laps each Grand Prix has. No free source says so for the race to come, so this is how long it was last time.
    public func laps(year: Int) async throws -> [String: Int] {
        func races(_ year: Int) async throws -> [RaceDTO.Race] { try Self.parseRaces(await http.get(URL(string: "https://api.jolpi.ca/ergast/f1/\(year)/results/1.json?limit=40")!, headers: [:])) }
        return Self.laps([try await races(year), try await races(year - 1), try await races(year - 2)])
    }
    static func parseRaces(_ data: Data) throws -> [RaceDTO.Race] { try decode(Root<RaceDTO>.self, data).MRData.RaceTable.Races }
    /// Newest year first. A race a few laps shorter than the year before was cut short. A bigger change means a new circuit.
    static func laps(_ years: [[RaceDTO.Race]]) -> [String: Int] {
        var all: [String: Int] = [:]
        for race in years.joined() {
            guard let laps = race.Results?.first?.laps.flatMap(Int.init) else { continue }
            if let newer = all[race.raceName] { if (1...3).contains(laps - newer) { all[race.raceName] = laps } } else { all[race.raceName] = laps }
        }
        return all
    }
}

/// Turns readings of a session into moments.
public struct F1Watch: Sendable {
    /// A change counts once it has lasted this long, so a pit stop does not set off a string of cards.
    static let hold: TimeInterval = 10
    private var last: (card: F1Card, at: Date)?
    private var leader = Held<String>(), places: [String: Held<Int>] = [:]
    public init() {}

    /// A value that changes only when the new one has lasted.
    private struct Held<Value: Equatable & Sendable>: Sendable {
        var value: Value?
        private var next: (value: Value, since: Date)?
        mutating func settle(_ new: Value?) { value = new; next = nil }
        /// The value before, once a change has lasted.
        mutating func read(_ new: Value?, at now: Date) -> Value? {
            guard let new, let old = value else { settle(new); return nil }
            if new == old { next = nil; return nil }
            if let next, next.value == new { guard now.timeIntervalSince(next.since) >= F1Watch.hold else { return nil }; settle(new); return old }
            next = (new, now)
            return nil
        }
    }

    /// - Parameters:
    ///   - drivers: the surnames of the drivers to follow.
    ///   - laps: the length of the race, if known.
    public mutating func read(_ card: F1Card, at now: Date, drivers: [String] = [], laps: Int? = nil) -> [Moment] {
        let before = last; last = (card, now)
        let names = card.order.map(Self.surname)
        let spots = drivers.compactMap { driver in card.order.firstIndex { Self.same($0, driver) }.map { (driver: driver, place: $0 + 1) } }, isAhead = spots.contains { $0.place == 1 }
        func settle() { leader.settle(card.order.first); places = [:]; for spot in spots { places[spot.driver, default: Held()].settle(spot.place) } }
        // Only what happens while watching, not what was missed.
        guard let before, before.card.session.id == card.session.id, now.timeIntervalSince(before.at) < 75 else { settle(); return [] }
        let session = card.session, event = session.meetingName
        func make(_ kind: Moment.Kind, _ title: String, _ detail: String, _ score: String = "", key: String, change: (inout Moment) -> Void = { _ in }) -> Moment {
            var moment = Moment(match: session.match, kind: kind, title: title, detail: detail, score: score, key: "\(session.match)-\(key)")
            moment.sport = .formula1
            change(&moment)
            return moment
        }
        func has(_ index: Int) -> Bool { names.indices.contains(index) }
        /// Second and third, or your own drivers when neither got that far.
        var others: String {
            let mine = spots.sorted { $0.place < $1.place }.prefix(2).map { $0.place - 1 }
            return (mine.first.map { $0 > 2 } ?? false ? mine : [1, 2].filter(has)).map { "\(names[$0]) \(Self.ordinal($0 + 1))" }.joined(separator: " · ")
        }

        if card.state == .over {
            guard before.card.state == .playing, has(0) else { return [] }
            if session.hasLaps {
                return [make(.chequered, "Winner!", "\(names[0]) wins the \(session.name == "Sprint" ? "sprint" : event)", others, key: "end") { $0.cheers = isAhead }]
            }
            return [make(.pole, "Pole!", "\(names[0]) takes \(session.name == "Qualifying" ? "pole position" : "sprint pole")", others, key: "end") { $0.cheers = isAhead }]
        }
        // The cars do a formation lap at the published time, and the race starts after it.
        func isUnderWay(_ card: F1Card) -> Bool { card.state == .playing && (card.lap > 0 || !card.session.hasLaps) }
        guard isUnderWay(card) else { return [] }
        guard isUnderWay(before.card) else {
            settle()
            return [make(.lightsOut, session.hasLaps ? "Lights out!" : "Green light!", "\(session.name == "Race" ? "The race" : session.name == "Sprint" ? "The sprint" : session.name) has started", event, key: "start") { $0.succeeded = !session.hasLaps }]
        }
        guard session.hasLaps else { return [] }

        var moments: [Moment] = []
        let newLeader = leader.read(card.order.first, at: now) != nil
        if newLeader, has(1) { moments.append(make(.newLeader, "New leader!", "\(names[0]) takes the lead", "\(names[1]) is second · Lap \(card.lap)", key: "lead-\(card.lap)-\(names[0])") { $0.cheers = isAhead }) }
        // Taking or losing the lead is already on the card above.
        for (driver, spot) in spots.sorted(by: { $0.place < $1.place }) {
            guard let was = places[driver, default: Held()].read(spot, at: now), spot != 1, was != 1 else { continue }
            let up = spot < was
            moments.append(make(.position, "\(up ? "Up" : "Down") to \(Self.ordinal(spot))", "\(driver) \(up ? "moves up" : "drops") to \(Self.word(spot))", "Lap \(card.lap) · \(names[0]) leads", key: "place-\(card.lap)-\(spot)") { $0.succeeded = up; $0.figure = "\(spot)" })
        }
        if session.isRace, let laps, has(1) {
            let left = laps - card.lap
            if (1...5).contains(left), laps - before.card.lap > 5 {
                moments.append(make(.lastLaps, left == 1 ? "Last lap" : "\(left) laps to go", "\(names[0]) leads, \(names[1]) is second", event, key: "laps") { $0.figure = "\(left)" })
            }
        }
        return moments
    }

    private static func plain(_ text: String) -> String { text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil) }
    /// Sources spell names differently ("Hulkenberg", "Hülkenberg").
    static func same(_ name: String, _ surname: String) -> Bool { !surname.isEmpty && plain(name).hasSuffix(plain(surname)) }
    static func surname(_ name: String) -> String { name.replacing(/\ (Jr\.?|Sr\.?)$/, with: "").split(separator: " ").last.map(String.init) ?? name }
    static func ordinal(_ number: Int) -> String {
        let ending = (11...13).contains(number % 100) ? "th" : [1: "st", 2: "nd", 3: "rd"][number % 10] ?? "th"
        return "\(number)\(ending)"
    }
    static func word(_ number: Int) -> String {
        let words = ["first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth"]
        return words.indices.contains(number - 1) ? words[number - 1] : ordinal(number)
    }
}

extension Moment {
    /// A race has put someone new at the top of the championship.
    public static func titleRace(_ old: F1Standings, _ new: F1Standings, match: String) -> Moment? {
        guard old.season == new.season, let was = Int(old.round), let round = Int(new.round), round > was, new.rows.count > 1, let first = old.rows.first, first.id != new.rows[0].id else { return nil }
        let gap = (Double(new.rows[0].points) ?? 0) - (Double(new.rows[1].points) ?? 0), second = F1Watch.surname(new.rows[1].name)
        var moment = Moment(match: match, kind: .titleRace, title: "Title race", detail: "\(F1Watch.surname(new.rows[0].name)) leads the championship",
                            score: gap <= 0 ? "Level on points with \(second)" : "\(gap == gap.rounded() ? String(Int(gap)) : String(gap)) \(gap == 1 ? "point" : "points") ahead of \(second)", key: "f1-title-\(new.season)-\(round)")
        moment.sport = .formula1
        return moment
    }
}

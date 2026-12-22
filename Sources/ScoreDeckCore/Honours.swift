import Foundation
import Synchronization

/// The titles won by every team that can be followed. The list is built in, and a newer one is read from ScoreDeck's own repository once a week.
public struct Honours: Sendable {
    /// The shape of a competition's cup, which ScoreDeck draws itself. They only suggest the real thing.
    public enum Cup: Sendable { case globe, twist, tall, eared, bowl, urn, plate, ball, wheel }
    public struct Competition: Identifiable, Hashable, Sendable {
        public var id: String, name: String
        public var cup: Cup
        /// The most important first.
        public var rank: Int
    }
    /// One competition a team has won, and when, newest first.
    public struct Haul: Identifiable, Hashable, Sendable {
        public var competition: Competition
        public var years: [Year]
        public var id: String { competition.id }
    }
    public struct Year: Hashable, Sendable {
        public var label: String
        /// Rain ended the 2002 Champions Trophy, and both finalists hold it.
        public var isShared = false
    }
    /// Two kinds, told apart by shape as well as colour: a solid five-pointed star, a four-pointed one, and an outline for a driver.
    public enum Star: Sendable { case gold, spark, outline }
    public struct Stars: Identifiable, Hashable, Sendable {
        public var star: Star
        /// "ODI World Cup"
        public var title: String
        public var years: [String]
        public var id: String { title }
        /// More than this and they would be a row of dots, so one star and a number stand for them.
        public static let most = 5
    }

    public var date: String
    private var won: [String: [Haul]] = [:]
    /// The day the list was last checked.
    public var checked: Date? { Dates.iso(date + "T00:00:00Z") }
    var count: Int { won.values.reduce(0) { $0 + $1.count } }

    /// Competition | team | years, a line each. A line starting with # carries the date.
    init?(_ text: String, date: String? = nil) {
        guard let date = date ?? text.firstMatch(of: /(20\d\d-\d\d-\d\d)/).map({ String($0.1) }) else { return nil }
        self.date = date
        for line in text.split(separator: "\n") where !line.hasPrefix("#") {
            let part = line.trimmingCharacters(in: .whitespaces).split(separator: "|").map(String.init)
            guard part.count == 3, let competition = Self.competitions[part[0]] else { continue }
            let years = part[2].components(separatedBy: ",").map { Year(label: $0.replacing("*", with: ""), isShared: $0.hasSuffix("*")) }
            guard !years.isEmpty, years.allSatisfy({ $0.label.contains(/^(18|19|20)\d\d(–\d\d)?$/) }) else { return nil }
            won[part[1], default: []].append(Haul(competition: competition, years: years.reversed()))
        }
        for id in won.keys { won[id]!.sort { $0.competition.rank < $1.competition.rank } }
        // A half-finished file would take titles away.
        if self.count < 100 { return nil }
    }

    public func titles(of entry: CatalogueEntry) -> [Haul] { entry.kind == .team ? won[entry.id] ?? [] : [] }
    /// The stars beside a team's name, for its sport's greatest prize only.
    public func stars(of entry: CatalogueEntry) -> [Stars] {
        let wanted: [(String, Star)] = switch entry.sport {
        case .cricket: entry.isNation ? [("cricket/odi-world-cup", .gold), ("cricket/t20-world-cup", .spark)] : entry.league.map { [($0, .gold)] } ?? []
        case .football: entry.isFootballNation ? [("football/world-cup", .gold)] : []
        case .basketball: [("basketball/nba", .gold)]
        case .formula1: [("f1/constructors", .gold)]
        }
        return stars(titles(of: entry), wanted)
    }
    /// A Formula 1 driver's championships.
    public func stars(driver name: String) -> [Stars] { stars(won["f1/driver/\(name)"] ?? driver(name), [("f1/drivers", .outline)]) }
    /// Sources differ over accents: "Raikkonen".
    private func driver(_ name: String) -> [Haul] {
        let plain = Catalogue.plain(name)
        return won.first { $0.key.hasPrefix("f1/driver/") && Catalogue.plain(String($0.key.dropFirst(10))) == plain }?.value ?? []
    }
    private func stars(_ titles: [Haul], _ wanted: [(String, Star)]) -> [Stars] {
        wanted.compactMap { id, star in titles.first { $0.id == id }.map { Stars(star: star, title: $0.competition.name, years: $0.years.map(\.label).reversed()) } }
    }

    // MARK: Where the list comes from

    public static let address = URL(string: "https://raw.githubusercontent.com/prashantsinha3698/score-deck/main/data/honours.txt")!
    public static let builtIn = Honours(builtInText, date: builtInDate)!
    /// A newer list replaces the built-in one, unless it has lost much of it.
    public static func newest(_ saved: String?) -> Honours {
        guard let saved else { return builtIn }
        return parsed.withLock { memory in
            if let memory, memory.text == saved { return memory.list }
            let list = Honours(saved).flatMap { $0.date >= builtIn.date && $0.count * 10 >= builtIn.count * 9 ? $0 : nil } ?? builtIn
            memory = (saved, list)
            return list
        }
    }
    private static let parsed = Mutex<(text: String, list: Honours)?>(nil)

    /// In order of importance within each sport.
    static let competitions: [String: Competition] = Dictionary(uniqueKeysWithValues: [
        ("cricket/odi-world-cup", "ODI World Cup", Cup.globe), ("cricket/t20-world-cup", "T20 World Cup", .twist), ("cricket/test-championship", "World Test Championship", .urn), ("cricket/champions-trophy", "Champions Trophy", .tall), ("cricket/asia-cup", "Asia Cup", .bowl),
        ("cricket/ipl", "IPL", .tall), ("cricket/wpl", "WPL", .tall), ("cricket/bbl", "Big Bash League", .twist), ("cricket/wbbl", "Women's Big Bash League", .twist), ("cricket/psl", "Pakistan Super League", .tall), ("cricket/sa20", "SA20", .twist),
        ("cricket/hundred", "The Hundred", .twist), ("cricket/hundred-women", "The Hundred", .twist), ("cricket/cpl", "Caribbean Premier League", .tall), ("cricket/ilt20", "International League T20", .twist), ("cricket/mlc", "Major League Cricket", .tall), ("cricket/bpl", "Bangladesh Premier League", .tall),
        ("football/world-cup", "World Cup", .globe), ("football/euro", "European Championship", .eared), ("football/copa-america", "Copa América", .urn), ("football/africa-cup", "Africa Cup of Nations", .tall), ("football/asian-cup", "Asian Cup", .bowl),
        ("football/gold-cup", "Gold Cup", .bowl), ("football/oceania-cup", "Oceania Nations Cup", .bowl), ("football/nations-league", "Nations League", .twist),
        ("football/champions-league", "Champions League", .eared), ("football/libertadores", "Copa Libertadores", .urn), ("football/england", "English league", .bowl), ("football/spain", "La Liga", .bowl), ("football/germany", "German championship", .plate),
        ("football/italy", "Italian league", .tall), ("football/france", "French league", .bowl), ("football/netherlands", "Dutch championship", .plate), ("football/portugal", "Portuguese league", .tall), ("football/brazil", "Brazilian championship", .tall),
        ("football/club-world-cup", "Club World Cup", .globe), ("football/europa-league", "Europa League", .urn), ("football/cup-winners-cup", "Cup Winners' Cup", .tall), ("football/conference-league", "Conference League", .twist),
        ("football/fa-cup", "FA Cup", .eared), ("football/copa-del-rey", "Copa del Rey", .eared), ("football/dfb-pokal", "German Cup", .tall), ("football/coppa-italia", "Coppa Italia", .bowl), ("football/coupe-de-france", "Coupe de France", .bowl),
        ("football/knvb-cup", "KNVB Cup", .bowl), ("football/taca-de-portugal", "Taça de Portugal", .eared), ("football/copa-do-brasil", "Copa do Brasil", .tall), ("football/league-cup", "League Cup", .urn), ("football/super-cup", "UEFA Super Cup", .tall),
        ("basketball/nba", "NBA championship", .ball), ("f1/constructors", "Constructors' Championship", .wheel), ("f1/drivers", "Drivers' Championship", .wheel),
    ].enumerated().map { ($1.0, Competition(id: $1.0, name: $1.1, cup: $1.2, rank: $0)) })
}

extension AppData {
    public var honours: Honours { Honours.newest(honoursText?.value) }
}

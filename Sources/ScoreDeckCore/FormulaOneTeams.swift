import Foundation

/// The teams on the grid. The raw value is what Formula 1's own picture addresses call them.
public enum F1Team: String, CaseIterable, Sendable {
    case mercedes, ferrari, redbullracing, mclaren, racingbulls, alpine, haasf1team, audi, williams, astonmartin, cadillac
    /// Every source has its own name for a team: "RB F1 Team", "Racing Bulls" and "Visa Cash App RB" are one.
    public init?(_ name: String) {
        let text = name.lowercased()
        let match: F1Team? = if text.contains("racing bulls") || text.hasPrefix("rb ") || text == "rb" { .racingbulls }
            else if text.contains("red bull") { .redbullracing }
            else if text.contains("haas") { .haasf1team }
            else if text.contains("aston") { .astonmartin }
            else { Self.allCases.first { text.contains($0.rawValue) } }
        guard let match else { return nil }
        self = match
    }
    public init?(_ entry: CatalogueEntry) {
        guard entry.sport == .formula1, let match = Self.allCases.first(where: { $0.id == entry.id }) else { return nil }
        self = match
    }
    public var id: String { "f1/\(name.lowercased().replacing(" ", with: "-"))" }
    public var name: String {
        switch self {
        case .mercedes: "Mercedes"; case .ferrari: "Ferrari"; case .redbullracing: "Red Bull"; case .mclaren: "McLaren"; case .racingbulls: "Racing Bulls"; case .alpine: "Alpine"
        case .haasf1team: "Haas"; case .audi: "Audi"; case .williams: "Williams"; case .astonmartin: "Aston Martin"; case .cadillac: "Cadillac"
        }
    }
    private var short: String {
        switch self {
        case .mercedes: "MER"; case .ferrari: "FER"; case .redbullracing: "RBR"; case .mclaren: "MCL"; case .racingbulls: "RB"; case .alpine: "ALP"
        case .haasf1team: "HAA"; case .audi: "AUD"; case .williams: "WIL"; case .astonmartin: "AMR"; case .cadillac: "CAD"
        }
    }
    private var aliases: [String] {
        switch self {
        case .ferrari: ["Scuderia Ferrari"]; case .redbullracing: ["Red Bull Racing"]; case .racingbulls: ["Visa Cash App RB"]
        default: []
        }
    }
    public var colour: String {
        switch self {
        case .mclaren: "F47600"; case .mercedes: "00A894"; case .redbullracing: "2B4C9B"; case .ferrari: "D40E1F"; case .williams: "1868DB"; case .alpine: "0090D0"
        case .astonmartin: "1E7A68"; case .haasf1team: "6E7376"; case .audi: "D9202A"; case .cadillac: "4A4A4D"; case .racingbulls: "4C74D9"
        }
    }
    /// A white logo, which needs the team's colour behind it.
    public var picture: URL? { URL(string: "https://media.formula1.com/image/upload/c_lfill,w_128/q_auto/v1740000001/common/f1/2026/\(rawValue)/2026\(rawValue)logowhite.webp") }
    var entry: CatalogueEntry { CatalogueEntry(id: id, sport: .formula1, kind: .team, name: name, short: short, about: "Formula 1 team", league: Catalogue.formula1.id, aliases: aliases) }
}

extension Catalogue {
    public static let racingTeams = F1Team.allCases.map(\.entry)
}

extension AppData {
    /// Whether a Formula 1 team is followed, by any source's name for it.
    public func isMine(racing team: String) -> Bool { F1Team(team).map { team in follows.contains { $0.id == team.id } } ?? false }

    /// Who drives for a team: those who did in this year's last race. Before the first race of a year, whoever was in the latest session.
    public func crew(_ team: F1Team, _ now: Date) -> [String] {
        let race = f1Season?.value.lastRace, raced = (race?.rows ?? []).filter { F1Team($0.team) == team }.map(\.driver)
        let isCurrent = race.map { Calendar.utc.isDate($0.date, equalTo: now, toGranularity: .year) } ?? false
        if isCurrent, !raced.isEmpty { return raced }
        let latest = (f1Drivers?.value ?? []).filter { F1Team($0.team) == team }.map(\.name)
        return latest.isEmpty ? raced : latest
    }
    /// The surnames whose places are news at the notch: the favourite driver, then both drivers of every followed team that may appear there.
    public func driversAtNotch(favourite: String, _ now: Date) -> [String] {
        let crews = following.filter(\.follow.notch).compactMap { F1Team($0.entry) }.flatMap { crew($0, now) }.map(F1Watch.surname)
        return (favourite.isEmpty ? [] : [favourite]) + crews.filter { favourite.isEmpty || !F1Watch.same($0, favourite) }
    }
    /// What a headline calls each followed team: its names, and its drivers' surnames.
    func racingWords(_ now: Date) -> [(id: String, words: [String])] {
        following.compactMap { following in
            F1Team(following.entry).map { team in (team.id, ([following.entry.name] + following.entry.aliases + crew(team, now).map(F1Watch.surname)).map { " \(Catalogue.plain($0)) " }) }
        }
    }
}

extension F1Standings {
    /// A driver's row. Sources spell names differently, so the surname decides.
    public func row(_ driver: String) -> F1Standing? { rows.first { $0.name == driver } ?? rows.first { F1Watch.same($0.name, F1Watch.surname(driver)) } }
}

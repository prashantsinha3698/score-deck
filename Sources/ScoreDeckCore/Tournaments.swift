import Foundation

/// A tournament for countries that has been announced. The dates, hosts and teams were checked against each organiser's announcement or Wikipedia on 23 December 2026.
public struct Tournament: Identifiable, Hashable, Sendable {
    public var name: String
    public var hosts: [String]
    /// Only a year when the days are not settled.
    public var start: Date?, end: Date?
    public var year: Int
    /// The honours it adds to.
    public var competition: String
    /// ESPN's short name, for finding its matches.
    public var slug: String?
    var isFor: @Sendable (CatalogueEntry) -> Bool
    /// The teams known to be in it.
    var teams: Set<String>
    /// Whether others can still qualify.
    var isOpen: Bool
    /// The only ones that still can, when that is known. Empty for anyone.
    var hopefuls: Set<String>
    public var id: String { "\(name) \(year)" }
    public var cup: Honours.Cup { Honours.competitions[competition]?.cup ?? .tall }
    public static func == (a: Tournament, b: Tournament) -> Bool { a.id == b.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }

    public enum Place: Sendable { case host, qualified, open }
    /// Nil for a team that is not going.
    public func place(of entry: CatalogueEntry) -> Place? {
        guard isFor(entry) else { return nil }
        if hosts.contains(entry.country) { return .host }
        return teams.contains(entry.country) ? .qualified : isOpen && (hopefuls.isEmpty || hopefuls.contains(entry.country)) ? .open : nil
    }
    /// The next one a team is in or could still reach.
    public static func next(for entry: CatalogueEntry, _ now: Date) -> Tournament? {
        guard entry.isCountry else { return nil }
        let year = Calendar.utc.component(.year, from: now)
        return all.filter { ($0.end.map { $0 + 86400 > now } ?? ($0.year >= year)) && $0.place(of: entry) != nil }.min { ($0.start ?? Self.newYear($0.year)) < ($1.start ?? Self.newYear($1.year)) }
    }
    /// Whole days until it starts. Nil when the dates are not settled, and zero or less once it has begun.
    public func days(_ now: Date) -> Int? { start.flatMap { Calendar.ist.dateComponents([.day], from: Calendar.ist.startOfDay(for: now), to: $0).day } }
    /// "9 June – 9 July 2028", or the year alone.
    public var dates: String {
        guard let start, let end else { return String(year) }
        func text(_ date: Date, _ format: String) -> String { let f = DateFormatter(); f.locale = Locale(identifier: "en_IN"); f.timeZone = Calendar.ist.timeZone; f.dateFormat = format; return f.string(from: date) }
        let sameYear = Calendar.ist.component(.year, from: start) == Calendar.ist.component(.year, from: end), sameMonth = sameYear && Calendar.ist.component(.month, from: start) == Calendar.ist.component(.month, from: end)
        return "\(text(start, sameMonth ? "d" : sameYear ? "d MMM" : "d MMM yyyy")) – \(text(end, "d MMM yyyy"))"
    }
    /// One with no dates yet sorts to the end of its year.
    private static func newYear(_ year: Int) -> Date { Calendar.utc.date(from: DateComponents(year: year, month: 12, day: 31))! }

    private init(_ name: String, _ hosts: String, _ start: String, _ end: String = "", _ competition: String, slug: String? = nil, teams: String = "", isOpen: Bool = false, hopefuls: String = "", for test: @escaping @Sendable (CatalogueEntry) -> Bool) {
        func names(_ text: String) -> [String] { text.isEmpty ? [] : text.components(separatedBy: ", ") }
        self.name = name; self.hosts = names(hosts); self.start = Self.day(start); self.end = Self.day(end); year = Int(start.prefix(4))!
        self.competition = competition; self.slug = slug; self.teams = Set(names(teams)); self.isOpen = isOpen; self.hopefuls = Set(names(hopefuls)); isFor = test
    }
    /// Midnight in India on "2027-06-09". Nil for a year alone.
    private static func day(_ text: String) -> Date? {
        let part = text.split(separator: "-").compactMap { Int($0) }
        return part.count == 3 ? Calendar.ist.date(from: DateComponents(year: part[0], month: part[1], day: part[2])) : nil
    }
    private static func men(_ entry: CatalogueEntry) -> Bool { entry.isNation && !entry.isWomen }
    private static func women(_ entry: CatalogueEntry) -> Bool { entry.isNation && entry.isWomen }
    private static func football(_ group: String? = nil, women: Bool = false) -> @Sendable (CatalogueEntry) -> Bool { { $0.isFootballNation && $0.isWomen == women && (group == nil || $0.group == group) } }

    static let all: [Tournament] = [
        Tournament("Women's Champions Trophy", "India", "2027-02-14", "2027-02-28", "cricket/champions-trophy", teams: "India, Australia, England, New Zealand, South Africa, Sri Lanka", for: women),
        Tournament("Asia Cup", "Bangladesh", "2027-06-18", "2027-07-04", "cricket/asia-cup", teams: "Afghanistan, Bangladesh, India, Pakistan, Sri Lanka, Nepal", for: men),
        Tournament("ODI World Cup", "South Africa, Zimbabwe, Namibia", "2027-10-02", "2027-11-21", "cricket/odi-world-cup", teams: "South Africa, Zimbabwe, Afghanistan, Australia, Bangladesh, England, India, New Zealand, Pakistan, Sri Lanka", isOpen: true, for: men),
        Tournament("T20 World Cup", "Australia, New Zealand", "2028-10-12", "2028-11-12", "cricket/t20-world-cup", teams: "Australia, New Zealand, England, India, Pakistan, South Africa, Sri Lanka, West Indies, Zimbabwe, Afghanistan, Bangladesh, Ireland", isOpen: true, for: men),
        Tournament("Women's T20 World Cup", "Pakistan", "2028", "", "cricket/t20-world-cup", isOpen: true, for: women),
        Tournament("Women's World Cup", "Brazil", "2027-06-24", "2027-07-25", "football/world-cup", slug: "fifa.wwc",
                   teams: "Australia, China, Japan, North Korea, Philippines, South Korea, Algeria, Cameroon, Malawi, Morocco, Canada, Jamaica, Mexico, United States, Argentina, Brazil, Colombia, New Zealand, Denmark, England, France, Germany, Iceland, Italy, Netherlands, Norway, Republic of Ireland, Spain, Sweden", isOpen: true,
                   hopefuls: "Austria, El Salvador, Venezuela, South Africa, Haiti, Ghana", for: football(women: true)),
        Tournament("Women's Euro", "Germany", "2029", "", "football/euro", slug: "uefa.weuro", isOpen: true, for: football("UEFA", women: true)),
        Tournament("Women's Asian Cup", "Uzbekistan", "2029", "", "football/asian-cup", isOpen: true, for: football("AFC", women: true)),
        Tournament("Gold Cup", "Canada, United States", "2027-06-17", "2027-07-11", "football/gold-cup", slug: "concacaf.gold", isOpen: true, for: football("CONCACAF")),
        Tournament("Africa Cup of Nations", "Kenya, Uganda, Tanzania", "2027-06-19", "2027-07-17", "football/africa-cup", slug: "caf.nations", teams: "Kenya, Uganda, Tanzania, Senegal, Mali, Cameroon, Benin, Burkina Faso, Morocco", isOpen: true, for: football("CAF")),
        Tournament("Asian Cup", "Saudi Arabia", "2027-12-23", "2028-01-21", "football/asian-cup", slug: "afc.asian.cup",
                   teams: "Saudi Arabia, Australia, Iraq, Iran, Uzbekistan, Qatar, United Arab Emirates, Japan, South Korea, Oman, Palestine, Bahrain, Jordan, China, Indonesia, North Korea, Kuwait, Kyrgyzstan, Syria, Singapore, Vietnam, Thailand, Tajikistan, Yemen", for: football("AFC")),
        Tournament("Euro", "England, Scotland, Wales, Republic of Ireland", "2028-06-09", "2028-07-09", "football/euro", slug: "uefa.euro", isOpen: true, for: football("UEFA")),
        Tournament("Copa América", "United States", "2028-06-09", "2028-07-09", "football/copa-america", slug: "conmebol.america", isOpen: true, for: football("CONMEBOL")),
        Tournament("World Cup", "Morocco, Portugal, Spain", "2030-06-08", "2030-07-21", "football/world-cup", slug: "fifa.world", isOpen: true, for: football()),
    ]
}

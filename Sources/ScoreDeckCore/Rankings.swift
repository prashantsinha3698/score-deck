import Foundation

/// The five team rankings the ICC publishes. Women have no Test ranking.
public enum RankKind: String, Codable, CaseIterable, Sendable {
    case test, odi, t20, womensODI, womensT20
    public var name: String { switch self { case .test: "Test"; case .odi, .womensODI: "ODI"; case .t20, .womensT20: "T20" } }
    public var isWomens: Bool { self == .womensODI || self == .womensT20 }
    fileprivate var caption: String {
        switch self { case .test: "ICC Men's Test Team Rankings"; case .odi: "ICC Men's ODI Team Rankings"; case .t20: "ICC Men's T20I Team Rankings"; case .womensODI: "ICC Women's ODI Team Rankings"; case .womensT20: "ICC Women's T20I Team Rankings" }
    }
}

public struct RankRow: Codable, Hashable, Sendable, Identifiable {
    public var place: Int
    /// "India", or the ICC's letters for a country this app has no name for.
    public var team: String
    public var matches: Int, points: Int, rating: Int
    /// The place in the list before this one.
    public var was: Int?
    public var id: String { team }
    /// Places gained since the last list. Negative for places lost.
    public var climbed: Int { was.map { $0 - place } ?? 0 }
}

public struct RankTable: Codable, Hashable, Sendable {
    public var rows: [RankRow]
    /// The day the list was made: "20 December 2026".
    public var date: String
    public func row(_ team: CatalogueEntry) -> RankRow? { let name = team.name.replacing(" Women", with: ""); return rows.first { $0.team == name } }
}

/// The ICC's own site turns programs away, so its tables come from Wikipedia, whose editors copy them within a day or so of each change. Its text is under CC BY-SA 4.0.
public struct RankingsProvider: Sendable {
    let http: any HTTPFetching
    public init(http: any HTTPFetching) { self.http = http }
    static let address: URL = {
        var url = URLComponents(string: "https://en.wikipedia.org/w/api.php")!
        url.queryItems = [("action", "query"), ("format", "json"), ("formatversion", "2"), ("prop", "revisions"), ("rvprop", "content"), ("rvslots", "main"), ("redirects", "1"),
                          ("titles", "ICC Men's Test Team Rankings|ICC Men's ODI Team Rankings|ICC Men's T20I Team Rankings|ICC Women's ODI and T20I Team Rankings")].map(URLQueryItem.init)
        return url.url!
    }()
    /// Where a person can read the same table.
    public static func page(_ kind: RankKind) -> URL {
        URL(string: "https://en.wikipedia.org/wiki/" + (kind.isWomens ? "ICC_Women's_ODI_and_T20I_Team_Rankings" : kind.caption.replacing(" ", with: "_")))!
    }

    public func tables() async throws -> [RankKind: RankTable] {
        let root = try JSON(await http.get(Self.address, headers: [:]))
        let text = root["query"]["pages"].array.compactMap { $0["revisions"][0]["slots"]["main"]["content"].string }.joined(separator: "\n")
        let found = Self.parse(text)
        guard !found.isEmpty else { throw FetchError.badData }
        return found
    }
    /// Only tables that look right. Anyone can edit the page, so a list out of order, or with few teams, is left out.
    static func parse(_ text: String) -> [RankKind: RankTable] {
        var found: [RankKind: RankTable] = [:]
        for kind in RankKind.allCases {
            guard let caption = text.range(of: "|+ \(kind.caption)"), let end = text.range(of: "\n|}", range: caption.upperBound..<text.endIndex) else { continue }
            let table = String(text[caption.upperBound..<end.lowerBound])
            func number(_ text: Substring) -> Int { Int(text.filter(\.isNumber)) ?? 0 }
            let rows = table.matches(of: /\{\{crw?\|([^}|]+)[^}]*\}\}[^|\n]*\|\|\s*([\d,]+)\s*\|\|\s*([\d,]+)\s*\|\|\s*([\d,]+)/).enumerated().map { index, match in
                let code = match.1.trimmingCharacters(in: .whitespaces)
                return RankRow(place: index + 1, team: names[code] ?? code, matches: number(match.2), points: number(match.3), rating: number(match.4))
            }
            let known = rows.prefix(8).count { row in names.values.contains(row.team) }
            guard rows.count >= 8, known == 8, Set(rows.map(\.team)).count == rows.count, zip(rows, rows.dropFirst()).allSatisfy({ $0.rating >= $1.rating }), rows[0].rating < 1000, rows[0].rating > 0 else { continue }
            let date = table.matches(of: /\d{1,2} [A-Z][a-z]+ 20\d\d/).last.map { String($0.0) } ?? ""
            found[kind] = RankTable(rows: rows, date: date)
        }
        return found
    }
    /// Each new table takes the last one's places with it. A table missing from the new set keeps its old one.
    static func merge(_ new: [RankKind: RankTable], into old: [RankKind: RankTable]) -> [RankKind: RankTable] {
        old.merging(new.map { kind, table in
            guard let last = old[kind] else { return (kind, table) }
            var table = table
            let isSame = last.rows.map(\.team) == table.rows.map(\.team) && last.rows.map(\.rating) == table.rows.map(\.rating)
            for index in table.rows.indices {
                let before = last.rows.first { $0.team == table.rows[index].team }
                table.rows[index].was = isSame ? before?.was : before?.place
            }
            return (kind, table)
        }) { $1 }
    }

    static let names = ["IND": "India", "AUS": "Australia", "ENG": "England", "NZ": "New Zealand", "PAK": "Pakistan", "SA": "South Africa", "SL": "Sri Lanka", "SRI": "Sri Lanka", "BAN": "Bangladesh", "WIN": "West Indies", "WI": "West Indies", "AFG": "Afghanistan",
                        "IRE": "Ireland", "ZIM": "Zimbabwe", "NED": "Netherlands", "SCO": "Scotland", "NEP": "Nepal", "USA": "United States", "NAM": "Namibia", "UAE": "United Arab Emirates", "OMA": "Oman", "CAN": "Canada", "PNG": "Papua New Guinea",
                        "UGA": "Uganda", "ITA": "Italy", "HK": "Hong Kong", "HKG": "Hong Kong", "MAS": "Malaysia", "KUW": "Kuwait", "ESP": "Spain", "QAT": "Qatar", "BHR": "Bahrain", "JER": "Jersey", "KEN": "Kenya", "TAN": "Tanzania", "THA": "Thailand",
                        "RWA": "Rwanda", "INA": "Indonesia", "IDN": "Indonesia", "NGA": "Nigeria", "BRA": "Brazil", "GER": "Germany", "SAU": "Saudi Arabia", "BER": "Bermuda", "POR": "Portugal", "DEN": "Denmark", "JPN": "Japan", "SIN": "Singapore", "VAN": "Vanuatu"]
}

extension AppData {
    /// A country's places: Test, ODI and T20, or the two that women have. A list it is not in has no row.
    public func ranks(of nation: CatalogueEntry) -> [(kind: RankKind, table: RankTable, row: RankRow?)] {
        guard nation.isNation else { return [] }
        return RankKind.allCases.filter { $0.isWomens == nation.isWomen }.compactMap { kind in rankings?.value[kind].map { (kind, $0, $0.row(nation)) } }
    }
    public mutating func keep(_ tables: [RankKind: RankTable], at now: Date) { rankings = Cached(RankingsProvider.merge(tables, into: rankings?.value ?? [:]), at: now) }
}

import Foundation

extension Catalogue {
    /// Every national football team ESPN lists, men's then women's.
    static let footballNations: [CatalogueEntry] = nationList.split(separator: "\n").flatMap { line -> [CatalogueEntry] in
        let part = line.trimmingCharacters(in: .whitespaces).split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        guard part.count == 6 else { return [] }
        let id = "football/nation/\(plain(part[3]).replacing(" ", with: "-"))", aliases = part[5].split(separator: ", ").map(String.init)
        let men = CatalogueEntry(id: id, sport: .football, kind: .team, name: part[3], short: part[4], about: "National men's football team", aliases: aliases, espn: part[1], group: part[0])
        if part[2].isEmpty { return [men] }
        return [men, CatalogueEntry(id: id + "-women", sport: .football, kind: .team, name: "\(part[3]) Women", short: "\(part[4])W", about: "National women's football team", aliases: aliases.map { "\($0) Women" }, espn: part[2], group: part[0])]
    }
    /// The continents, in the order they are listed when choosing.
    public static let confederations = [("UEFA", "Europe"), ("CONMEBOL", "South America"), ("CONCACAF", "North and Central America"), ("AFC", "Asia"), ("CAF", "Africa"), ("OFC", "Oceania")].map { (code: $0.0, name: $0.1) }
    public static func footballNations(in confederation: String) -> [CatalogueEntry] { footballNations.filter { $0.group == confederation && !$0.isWomen } }
}

extension CatalogueEntry {
    /// A national football team.
    public var isFootballNation: Bool { sport == .football && kind == .team && league == nil }
    /// A national team in either sport.
    public var isCountry: Bool { isNation || isFootballNation }
    /// "Argentina", for its flag.
    public var country: String { isWomen ? name.replacing(" Women", with: "") : name }
}

/// One group of a competition, such as Nations League group A3.
public struct GroupTable: Codable, Hashable, Sendable, Identifiable {
    public var name: String
    public var rows: [FootballRow]
    public var id: String { name }
}

extension ESPNProvider {
    public func groups(_ slug: String) async throws -> [GroupTable] {
        guard slug.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "." || $0 == "_" }) else { throw FetchError.notFound }
        return Self.groups(try JSON(await http.get(URL(string: "https://site.api.espn.com/apis/v2/sports/soccer/\(slug)/standings")!, headers: [:])))
    }
    static func groups(_ root: JSON) -> [GroupTable] {
        root["children"].array.compactMap { group in
            let rows = group["standings"]["entries"].array.compactMap { entry -> FootballRow? in
                let team = entry["team"], stats = Dictionary(entry["stats"].array.compactMap { stat in stat["name"].string.map { ($0, stat["value"].int ?? 0) } }, uniquingKeysWith: { $1 })
                guard let name = team["displayName"].string else { return nil }
                return FootballRow(position: stats["rank"] ?? 0, team: FootballTeam(name: name, short: team["abbreviation"].string ?? String(name.prefix(3)).uppercased(), image: team["logos"][0]["href"].string.flatMap(URL.init), key: team["id"].string.map { "espn-\($0)" }),
                                   played: stats["gamesPlayed"] ?? 0, won: stats["wins"] ?? 0, drawn: stats["ties"] ?? 0, lost: stats["losses"] ?? 0, goalDifference: stats["pointDifferential"] ?? 0, points: stats["points"] ?? 0)
            }.sorted { ($0.position == 0 ? .max : $0.position, -$0.points) < ($1.position == 0 ? .max : $1.position, -$1.points) }
            guard !rows.isEmpty else { return nil }
            // Rows are known by their place, so two teams level on everything still need different ones.
            return GroupTable(name: group["name"].string ?? "", rows: rows.enumerated().map { index, row in var row = row; row.position = index + 1; return row })
        }
    }
    /// What ESPN calls each competition for countries, by how its short name begins.
    static func nationsCup(_ slug: String) -> String? {
        [("fifa.world", "World Cup"), ("fifa.wwc", "Women's World Cup"), ("fifa.friendly", "Friendly"), ("uefa.nations", "Nations League"), ("uefa.w.nations", "Women's Nations League"), ("uefa.euro", "Euro"), ("uefa.weuro", "Women's Euro"), ("conmebol.america", "Copa América"),
         ("afc.asian.cup", "Asian Cup"), ("caf.nations", "Africa Cup of Nations"), ("concacaf.gold", "Gold Cup"), ("concacaf.nations.league", "CONCACAF Nations League"), ("uefa.euroq", "Euro qualifying"), ("uefa.weuroq", "Women's Euro qualifying"), ("afc.cupq", "Asian Cup qualifying"),
         ("caf.nations_qual", "Africa Cup qualifying"), ("fifa.olympics", "Olympic Games"), ("fifa.w.olympics", "Olympic Games")].first { $0.0 == slug }?.1
            ?? (slug.hasPrefix("fifa.worldq") ? "World Cup qualifying" : slug.hasPrefix("fifa.wworldq") ? "Women's World Cup qualifying" : slug.hasPrefix("fifa.friendly") ? "Friendly" : nil)
    }
}

extension AppData {
    /// The competition whose table a national team's page shows: the one its next match is in, or else its last, if that was not long ago.
    public func groupCup(of nation: CatalogueEntry, _ now: Date) -> String? { groupMatch(of: nation, now)?.cup }
    private func groupMatch(of nation: CatalogueEntry, _ now: Date) -> FootballMatch? {
        guard nation.isFootballNation else { return nil }
        let matches = (cupMatches[nation.id]?.value ?? []).filter { $0.cup != nil && $0.cup?.contains("friendly") == false && $0.phase != .postponed }.sorted { $0.kickoff < $1.kickoff }
        let next = matches.first { $0.kickoff > now && $0.kickoff < now + 120 * 86400 }, last = matches.last { $0.kickoff <= now && $0.kickoff > now - 90 * 86400 }
        return next ?? last
    }
    /// The group with this team in it.
    public func group(of nation: CatalogueEntry, _ now: Date) -> (cup: String, table: GroupTable, fetched: Date)? {
        guard let match = groupMatch(of: nation, now), let cup = match.cup, let tables = groupTables?[cup], let table = tables.value.first(where: { $0.rows.contains { Catalogue.club($0.team)?.id == nation.id } }) else { return nil }
        return (match.competition, table, tables.fetchedAt)
    }
}

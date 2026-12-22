import Foundation
import Testing
@testable import ScoreDeckCore

private func entry(_ id: String) throws -> CatalogueEntry { try #require(Catalogue.entry(id)) }

@Suite struct HonoursTests {
    let list = Honours.builtIn
    private func years(_ id: String, _ competition: String) throws -> [String] {
        try #require(list.titles(of: entry(id)).first { $0.id == competition }).years.map(\.label)
    }
    @Test func titlesMatchTheRecord() throws {
        #expect(try years("cricket/india", "cricket/odi-world-cup") == ["2011", "1983"])
        #expect(try years("cricket/india", "cricket/t20-world-cup") == ["2026", "2024", "2007"])
        #expect(try years("cricket/india", "cricket/asia-cup").count == 9)
        #expect(try years("cricket/india-women", "cricket/odi-world-cup") == ["2025"])
        #expect(try years("cricket/ipl/royal-challengers-bengaluru", "cricket/ipl") == ["2026", "2025"])
        #expect(try years("football/nation/argentina", "football/world-cup") == ["2022", "1986", "1978"])
        #expect(try years("football/nation/spain", "football/world-cup") == ["2026", "2010"])
        #expect(try years("football/nation/portugal", "football/nations-league") == ["2025", "2019"])
        #expect(try years("football/86", "football/champions-league").count == 15 && years("football/86", "football/spain").count == 36)
        #expect(try years("basketball/nba/los-angeles-lakers", "basketball/nba").count == 17)
        #expect(try years("f1/ferrari", "f1/constructors").count == 16)
        // Rain ended the 2002 final, and both sides hold the trophy.
        let shared = try #require(list.titles(of: entry("cricket/india")).first { $0.id == "cricket/champions-trophy" }?.years.last)
        #expect(shared.label == "2002" && shared.isShared)
    }
    @Test func everyLineNamesSomethingThatCanBeFollowed() {
        for line in Honours.builtInText.split(separator: "\n") where !line.hasPrefix("#") {
            let part = line.trimmingCharacters(in: .whitespaces).split(separator: "|").map(String.init)
            #expect(Honours.competitions[part[0]] != nil, "\(part[0])")
            // ESPN has no women's team for Chinese Taipei, three times champions of Asia.
            #expect(part[1].hasPrefix("f1/driver/") || part[1] == "football/nation/chinese-taipei-women" || Catalogue.entry(part[1])?.kind == .team, "\(part[1])")
        }
    }
    @Test func starsAreForTheGreatestPrizeOnly() throws {
        func stars(_ id: String) throws -> [String] { try list.stars(of: #require(Catalogue.entry(id))).map { "\($0.star) \($0.years.count)" } }
        #expect(try stars("cricket/india") == ["gold 2", "champagne 3"])
        #expect(try stars("cricket/new-zealand").isEmpty)
        #expect(try stars("cricket/ipl/royal-challengers-bengaluru") == ["gold 2"])
        #expect(try stars("football/nation/argentina") == ["gold 3"] && stars("football/nation/portugal").isEmpty)
        // Clubs and leagues have none, however much they have won.
        #expect(try stars("football/86").isEmpty && stars("cricket/ipl").isEmpty && stars("f1").isEmpty)
        #expect(try stars("basketball/nba/boston-celtics") == ["gold 18"] && stars("f1/mclaren") == ["gold 10"])
        #expect(list.stars(driver: "Lewis Hamilton").first?.years.count == 7 && list.stars(driver: "Max Verstappen").first?.star == .outline && list.stars(driver: "Nobody").isEmpty)
        // A country's cricketers do not take its footballers' titles.
        #expect(try stars("cricket/england") == ["gold 1", "champagne 2"] && stars("football/nation/england") == ["gold 1"])
    }
    @Test func aBrokenListNeverReplacesTheBuiltInOne() {
        #expect(Honours.newest(nil).count == list.count && Honours.newest("").count == list.count && Honours.newest("404: Not Found").count == list.count)
        let short = "# 2099-01-01\n" + Honours.builtInText.split(separator: "\n").prefix(200).joined(separator: "\n")
        #expect(Honours.newest(short).date == list.date)
        #expect(Honours.newest("# 2001-01-01\n" + Honours.builtInText).date == list.date)
        let longer = "# 2099-01-01\n" + Honours.builtInText + "\ncricket/ipl|cricket/ipl/delhi-capitals|2098"
        #expect(Honours.newest(longer).count == list.count + 1)
    }
    @Test func theFileInTheRepositoryIsTheBuiltInList() throws {
        let file = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../data/honours.txt")
        let text = try String(contentsOf: file, encoding: .utf8)
        #expect(Honours(text)?.count == list.count && Honours(text)?.date == list.date)
    }
}

@Suite struct RankingTests {
    private func tables() throws -> [RankKind: RankTable] {
        let root = try JSON(fixture("icc-rankings"))
        return RankingsProvider.parse(root["query"]["pages"].array.compactMap { $0["revisions"][0]["slots"]["main"]["content"].string }.joined(separator: "\n"))
    }
    @Test func readsAllFive() throws {
        let found = try tables()
        #expect(found.count == 5)
        #expect(found[.odi]?.rows.first?.team == "India" && found[.test]?.rows.count == 10)
        #expect(found.values.allSatisfy { !$0.date.isEmpty && $0.rows.map(\.place) == Array(1...$0.rows.count) })
        let women = try #require(Catalogue.entry("cricket/india-women"))
        #expect(found[.womensODI]?.row(women) != nil)
        // Every country that can be followed goes by the name the catalogue has for it.
        for nation in Catalogue.all where nation.isNation && nation.name != "Afghanistan Women" { #expect(found[nation.isWomen ? .womensT20 : .t20]?.row(nation) != nil, "\(nation.name)") }
    }
    @Test func aVandalisedPageIsIgnored() throws {
        let page = "|+ ICC Men's Test Team Rankings\n" + ["AUS", "IND", "ENG", "SA", "NZ", "PAK", "SL", "WIN"].enumerated().map { "| {{cr|\($1)}} || 20 || 2,000 || \($0 == 3 ? 900 : 120 - $0)" }.joined(separator: "\n|-\n") + "\n|}"
        #expect(RankingsProvider.parse(page).isEmpty)
        #expect(RankingsProvider.parse(page.replacing("900", with: "117"))[.test]?.rows[3].team == "South Africa")
        #expect(RankingsProvider.parse(page.replacing("900", with: "117").replacing("{{cr|IND}}", with: "{{cr|XXX}}")).isEmpty)
        #expect(RankingsProvider.parse("").isEmpty)
    }
    @Test func aNewTableRemembersThePlacesBefore() throws {
        func table(_ teams: [String]) -> RankTable { RankTable(rows: teams.enumerated().map { RankRow(place: $0 + 1, team: $1, matches: 10, points: 1000, rating: 120 - $0) }, date: "") }
        var data = AppData()
        data.follows = [Follow(id: "cricket/india")]
        data.keep([.test: table(["Australia", "India", "England"]), .odi: table(["India"])], at: time("2026-12-01T00:00:00Z"))
        #expect(data.rankings?.value[.test]?.rows[0].climbed == 0)
        data.keep([.test: table(["India", "Australia", "England"])], at: time("2026-12-02T00:00:00Z"))
        #expect(data.rankings?.value[.test]?.rows.map(\.climbed) == [1, -1, 0])
        // The same table again keeps the arrows, and one that could not be read stays.
        data.keep([.test: table(["India", "Australia", "England"])], at: time("2026-12-03T00:00:00Z"))
        #expect(data.rankings?.value[.test]?.rows.map(\.climbed) == [1, -1, 0] && data.rankings?.value[.odi] != nil)
        #expect(try data.ranks(of: #require(Catalogue.entry("cricket/india"))).map(\.kind) == [.test, .odi])
        let copy = try JSONDecoder().decode(AppData.self, from: JSONEncoder().encode(data))
        #expect(copy.rankings?.value == data.rankings?.value)
    }
}

@Suite struct NationTests {
    let now = time("2026-12-23T06:00:00Z")
    private func spain() throws -> AppData {
        var data = AppData()
        data.follows = [Follow(id: "football/nation/spain")]
        data.cupMatches["football/nation/spain"] = Cached(try ESPNProvider.cups(JSON(fixture("espn-spain-results"))) + ESPNProvider.cups(JSON(fixture("espn-spain-fixtures"))), at: now)
        return data
    }
    @Test func everyCountryIsWhole() {
        #expect(Catalogue.footballNations.count == 341)
        #expect(Set(Catalogue.footballNations.compactMap(\.espn)).count == 341 && Set(Catalogue.footballNations.compactMap(\.espn)).isDisjoint(with: Catalogue.footballClubs.compactMap(\.espn)))
        #expect(Catalogue.footballNations.allSatisfy { !$0.isNation && $0.isFootballNation && $0.crest == nil })
        #expect(Catalogue.confederations.flatMap { Catalogue.footballNations(in: $0.code) }.count == 217)
    }
    @Test func indiaPlaysTwoSports() throws {
        let cricket = try entry("cricket/india"), football = try entry("football/nation/india")
        #expect(cricket.isNation && !cricket.isFootballNation && football.isCountry && !football.isNation)
        let match = FootballMatch(id: "espn-1", competition: "Friendly", kickoff: now, timeConfirmed: true, phase: .scheduled, home: FootballTeam(name: "India", short: "IND", key: "espn-4385"), away: FootballTeam(name: "Nepal", short: "NEP", key: "espn-0"), source: .espn)
        #expect(football.plays(match) && !cricket.plays(match))
        #expect(Catalogue.club(FootballTeam(name: "India Women", short: "IND", key: "espn-20885"))?.id == "football/nation/india-women")
    }
    @Test func readsFixturesResultsAndShootOuts() throws {
        let data = try spain(), board = Board(data, now: now), team = try entry("football/nation/spain")
        let next = board.matches(of: team).filter(board.isNext)
        #expect(next.count == 2)
        guard case .football(let first)? = next.first else { Issue.record("no fixture"); return }
        #expect(first.match.away.name == "France" && first.match.competition == "Nations League" && first.homeIsMine)
        let shootOuts = board.matches(of: team).compactMap { item -> (FootballScore, Outcome?)? in if case .football(let score) = item, score.pens != nil { (score, item.outcome(for: team)) } else { nil } }
        #expect(shootOuts.count == 1 && shootOuts.contains { $0.0.pens == "5–3 on penalties" && $0.0.match.home.name == "Portugal" && $0.1 == .loss })
    }
    @Test func findsItsGroup() throws {
        var data = try spain()
        #expect(data.groupCup(of: try entry("football/nation/spain"), now) == "uefa.nations")
        data.groupTables = ["uefa.nations": Cached(ESPNProvider.groups(try JSON(fixture("espn-nations-league-groups"))), at: now)]
        let group = data.group(of: try entry("football/nation/spain"), now)
        #expect(group?.cup == "Nations League" && group?.table.rows.count == 4 && group?.table.rows.map(\.position) == [1, 2, 3, 4])
        #expect(data.group(of: try entry("football/nation/india"), now) == nil)
        data.follows = []; data.forgetUnfollowed()
        #expect(data.groupTables?.isEmpty == true && data.cupMatches.isEmpty)
    }
    @Test func asksOnlyForWhatACountryNeeds() throws {
        let data = try spain()
        let espn = RefreshRules.due(data, now: now + 7 * 3600, espn: true, news: true)
        #expect(espn.contains(.espnCups("football/nation/spain")) && espn.contains(.groupTable("uefa.nations")) && !espn.contains(.clubMatches("football/nation/spain")))
        #expect(!espn.contains(.leagueMatches) && !espn.contains(.rankings) && espn.contains(.honours))
        #expect(data.footballCodes.isEmpty && !data.needs(.footballData) && !data.needs(.pitchAPI))
        // With ESPN switched off nothing is asked of it.
        let without = RefreshRules.due(data, now: now + 7 * 3600, espn: false, news: true)
        #expect(without.allSatisfy { $0.lane != .espn } && without.contains(.cups("football/nation/spain")))
        #expect(without.allSatisfy { if case .news(let feed) = $0 { feed.source == .guardian } else { true } })
    }
    @Test func cricketNationsAskForRankings() {
        var data = AppData()
        data.follows = [Follow(id: "cricket/india")]
        #expect(RefreshRules.due(data, now: now).contains(.rankings))
        data.keep([:], at: now)
        #expect(!RefreshRules.due(data, now: now + 3600).contains(.rankings) && RefreshRules.due(data, now: now + 13 * 3600).contains(.rankings))
    }
    @Test func nextTournament() throws {
        func next(_ id: String, _ when: Date? = nil) throws -> String? { try Tournament.next(for: entry(id), when ?? now)?.id }
        #expect(try next("cricket/india") == "Asia Cup 2027" && next("cricket/india-women") == "Women's Champions Trophy 2027")
        #expect(try next("cricket/australia") == "ODI World Cup 2027")
        #expect(try next("football/nation/spain") == "Euro 2028" && next("football/nation/argentina") == "Copa América 2028")
        #expect(try next("football/nation/japan") == "Asian Cup 2027")
        // India missed the Asian Cup, so the World Cup is the next it could reach.
        #expect(try next("football/nation/india") == "World Cup 2030")
        #expect(try next("football/nation/spain-women") == "Women's World Cup 2027" && next("football/nation/austria-women") == "Women's World Cup 2027" && next("football/nation/portugal-women") == "Women's Euro 2029")
        #expect(try next("football/86") == nil && next("cricket/ipl") == nil)
        // It stays through its last day and not beyond.
        #expect(try next("cricket/india", time("2027-07-04T12:00:00Z")) == "Asia Cup 2027" && next("cricket/india", time("2027-07-05T12:00:00Z")) == "ODI World Cup 2027")
        let euro = try #require(Tournament.all.first { $0.id == "Euro 2028" })
        #expect(euro.dates == "9 Jun – 9 Jul 2028" && euro.days(time("2028-06-08T20:00:00Z")) == 0 && euro.days(time("2028-06-08T12:00:00Z")) == 1)
        #expect(try euro.place(of: entry("football/nation/england")) == .host && euro.place(of: entry("football/nation/spain")) == .open)
        #expect(Tournament.all.allSatisfy { Honours.competitions[$0.competition] != nil })
        // A misspelt country would never be found.
        let names = Set(Catalogue.all.filter(\.isCountry).map(\.country))
        for tournament in Tournament.all { for name in tournament.teams.union(tournament.hopefuls).union(tournament.hosts) where name != "Namibia" { #expect(names.contains(name), "\(name)") } }
    }
    @Test func newsForACountry() throws {
        let feeds = NewsFeed.wanted([try entry("football/nation/argentina")], espn: true).map(\.id)
        #expect(feeds.contains("The Guardian/football/argentina") && feeds.contains("ESPN/soccer/all/news?limit=30&team=202"))
        #expect(NewsFeed.wanted([try entry("football/nation/india")], espn: false).allSatisfy { $0.source == .guardian && $0.owner == nil })
    }
    @Test func savedDataFromBeforeStillOpens() throws {
        // A match saved by 2.4 has no competition code and no shoot-out.
        let old = #"{"id":"espn-1","competition":"Copa del Rey","kickoff":0,"timeConfirmed":true,"phase":"finished","home":{"name":"A","short":"A"},"away":{"name":"B","short":"B"},"homeScore":1,"awayScore":1,"source":"espn"}"#
        let match = try JSONDecoder().decode(FootballMatch.self, from: Data(old.utf8))
        #expect(match.cup == nil && FootballScore(match: match).pens == nil)
    }
}

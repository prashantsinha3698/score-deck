import Foundation
import Testing
@testable import ScoreDeckCore

/// The tests about moments were written when India and Real Madrid were built in.
extension Moment {
    static func all(_ old: CricketCard, _ new: CricketCard, match: String) -> [Moment] { all(old, new, match: match, mine: Mine(Follow.original)) }
    static func all(_ old: FootballCard, _ new: FootballCard, match: String) -> [Moment] { all(old, new, match: match, mine: Mine(Follow.original)) }
    static func between(_ old: CricketCard, _ new: CricketCard, match: String) -> Moment? { main(all(old, new, match: match)) }
    static func between(_ old: FootballCard, _ new: FootballCard, match: String) -> Moment? { main(all(old, new, match: match)) }
}

@Suite struct CatalogueTests {
    @Test func everyEntryIsWhole() throws {
        #expect(Set(Catalogue.all.map(\.id)).count == Catalogue.all.count)
        #expect(Catalogue.footballClubs.count > 150)
        #expect(Catalogue.footballClubs.allSatisfy { $0.footballData != nil && !($0.espn ?? "").isEmpty && !($0.pitch ?? "").isEmpty && !$0.short.isEmpty && $0.league.flatMap(Catalogue.entry) != nil })
        #expect(Catalogue.all.filter { $0.sport == .cricket && $0.search == nil }.isEmpty)
        #expect(Follow.original.allSatisfy { Catalogue.entry($0.id) != nil })
    }
    @Test func searchFindsWhatPeopleType() {
        func first(_ words: String) -> String? { Catalogue.search(words).first?.name }
        #expect(first("ipl") == "Indian Premier League" && first("csk") == "Chennai Super Kings" && first("rma") == "Real Madrid")
        #expect(first("atletico mad") == "Atlético Madrid" || first("atletico mad") == "Atletico Madrid")
        #expect(Catalogue.search("india").prefix(3).map(\.id) == ["cricket/india", "football/nation/india", "cricket/india-women"])
        #expect(Catalogue.search("madrid").count == 3 && Catalogue.search("zzz").isEmpty)
        #expect(Catalogue.search("madrid", sport: .cricket).isEmpty && Catalogue.search("").count == Catalogue.all.count)
        #expect(Catalogue.search("spain").map(\.name) == ["La Liga", "Spain", "Spain Women"])
    }
    @Test func aClubIsTheSameFromEverySource() {
        func id(_ name: String, _ key: String?) -> String? { Catalogue.club(FootballTeam(name: name, short: "", key: key))?.id }
        #expect(id("Real Madrid", "fd-86") == "football/86" && id("Real Madrid", "espn-86") == "football/86" && id("Real Madrid CF", nil) == "football/86")
        #expect(id("Barcelona", "espn-83") == "football/81")
        // A known number settles it, whatever the name says.
        #expect(id("Real Madrid", "espn-99999") == nil && id("Real Madrid Castilla", nil) == nil)
    }
}

@Suite struct FollowTests {
    let now = time("2026-12-16T11:00:00Z")
    private let barca = Follow(id: "football/81"), madrid = Follow(id: "football/86")

    private func game(_ id: String, _ home: Int, _ away: Int, in hours: Double, league: String = "La Liga") -> FootballMatch {
        func team(_ id: Int) -> FootballTeam { FootballTeam(name: "Club \(id)", short: "\(id)", key: "fd-\(id)") }
        return FootballMatch(id: id, competition: league, kickoff: now + hours * 3600, timeConfirmed: true, phase: .scheduled, home: team(home), away: team(away), homeScore: nil, awayScore: nil, source: .footballData)
    }
    private func cricket(_ id: String, _ one: String, _ two: String, in hours: Double) -> CricketMatch {
        CricketMatch(id: id, name: "\(one) vs \(two)", format: .t20, status: "", venue: "", start: now + hours * 3600, teams: [.init(name: one, short: "A"), .init(name: two, short: "B")], innings: [], started: hours < 0, ended: false)
    }
    private func series(_ id: String, _ name: String) -> CricketSeries { CricketSeries(id: id, name: name, start: now - 5 * 86400, end: now + 20 * 86400, matchCount: 9) }

    // MARK: What is covered

    @Test func seriesOfOtherCountries() {
        func keeps(_ name: String, _ team: String) -> Bool { CricketProvider.isSenior(name, team: team) }
        #expect(keeps("New Zealand tour of Australia, 2026-27", "Australia") && keeps("Australia Women tour of Sri Lanka, 2026", "Australia") && keeps("Pakistan tri-series 2026", "Pakistan"))
        #expect(!keeps("Australia A tour of India, 2026", "Australia") && !keeps("South Australia Premier League", "Australia") && !keeps("New Zealand tour of Australia, 2026-27", "England"))
    }
    @Test func onlyFollowedCricketIsShown() {
        var data = AppData()
        data.cricketSearches["Australia"] = Cached([series("tour", "New Zealand tour of Australia"), series("women", "Australia Women tour of Sri Lanka")], at: now)
        data.cricketSearches["Big Bash"] = Cached([series("bbl", "Big Bash League 2026-27"), series("wbbl", "Womens Big Bash League 2026")], at: now)
        data.seriesMatches = ["tour": Cached([cricket("t", "Australia", "New Zealand", in: 5)], at: now), "women": Cached([cricket("w", "Sri Lanka Women", "Australia Women", in: 5)], at: now),
                              "bbl": Cached([cricket("b1", "Sydney Sixers", "Perth Scorchers", in: 5), cricket("b2", "Brisbane Heat", "Hobart Hurricanes", in: 6)], at: now), "wbbl": Cached([cricket("b3", "Sydney Sixers Women", "Perth Scorchers Women", in: 5)], at: now)]
        func shown(_ follows: String...) -> Set<String> { data.follows = follows.map { Follow(id: $0) }; return Set(data.cricket(now).map(\.id)) }
        #expect(shown("cricket/australia") == ["t"] && shown("cricket/australia-women") == ["w"])
        #expect(shown("cricket/bbl") == ["b1", "b2"] && shown("cricket/bbl/sydney-sixers") == ["b1"] && shown("cricket/wbbl") == ["b3"])
        #expect(shown("cricket/india", "f1").isEmpty && shown().isEmpty)
    }
    @Test func asksOnlyForWhatIsFollowed() {
        func jobs(_ follows: Follow..., espn: Bool = true) -> Set<Job> { var data = AppData(); data.follows = follows; return Set(RefreshRules.due(data, now: now, espn: espn).filter { $0.lane != .records }) }
        #expect(jobs().isEmpty)
        #expect(jobs(Follow(id: "f1")) == [.f1Sessions, .f1Drivers, .f1Season])
        #expect(jobs(Follow(id: "cricket/bbl"), Follow(id: "cricket/wbbl")) == [.cricketSeries("Big Bash")])
        #expect(jobs(Follow(id: "cricket/india"), Follow(id: "cricket/india-women")) == [.cricketSeries("India"), .cricketTournaments])
        #expect(jobs(barca) == [.clubMatches("football/81"), .espnCups("football/81"), .leagueMatches, .footballTable("PD"), .footballTable("CL")])
        #expect(jobs(barca, espn: false).contains(.cups("football/81")))
        #expect(jobs(Follow(id: "football/BL1")) == [.leagueMatches, .footballTable("BL1")])
        // A league added later is fetched at once, though the others are fresh.
        var data = AppData(); data.follows = [barca, Follow(id: "football/PL")]
        data.leagueMatches = Cached([], at: now); data.leagueCodes = ["PD", "CL"]
        #expect(RefreshRules.due(data, now: now).contains(.leagueMatches))
    }
    @Test func tablesComeFromTheCheapestSource() {
        var data = AppData(); data.follows = [Follow(id: "cricket/bbl")]
        data.cricketSearches["Big Bash"] = Cached([series("bbl", "Big Bash League 2026-27")], at: now)
        func jobs(_ later: TimeInterval = 0, espn: Bool = true) -> [Job] { RefreshRules.due(data, now: now + later, espn: espn).filter { [.leagueTable("cricket/bbl"), .cricketTable("cricket/bbl")].contains($0) } }
        #expect(jobs() == [.leagueTable("cricket/bbl")] && jobs(espn: false) == [.cricketTable("cricket/bbl")])
        data.cricketTables["cricket/bbl"] = Cached(CricketTable(season: "bbl", name: "", end: now, rows: []), at: now)
        #expect(jobs(3600).isEmpty && jobs(3 * 3600) == [.leagueTable("cricket/bbl")])
        data.cricketTables["cricket/bbl"]?.value.season = "last year"
        #expect(jobs(60) == [.leagueTable("cricket/bbl")])
    }

    // MARK: Order and limits

    @Test func theUsersOrderLeads() {
        var data = AppData()
        data.cricketSearches["India"] = Cached([series("s", "X tour of India")], at: now)
        data.seriesMatches["s"] = Cached([cricket("c", "India", "X", in: -1)], at: now)
        data.clubMatches = ["football/86": Cached([game("rm", 86, 1, in: -1)], at: now), "football/81": Cached([game("fcb", 81, 2, in: -1)], at: now)]
        func on(_ follows: Follow...) -> [String] { data.follows = follows; return Board(data, now: now).onNow.map(\.id) }
        let india = Follow(id: "cricket/india")
        #expect(on(india, madrid, barca) == ["c", "rm", "fcb"] && on(barca, india, madrid) == ["fcb", "c", "rm"])
        #expect(RefreshRules.followed(data, now: now) == ["fcb", "c", "rm"])
        #expect(WidgetBoard(data, now: now).lead?.id == "fcb")
        // Kept off Overview, it stays on its own page and still reaches the notch.
        #expect(on(Follow(id: "football/81", overview: false), madrid) == ["rm"] && Board(data, now: now).footballOn.map(\.id) == ["rm", "fcb"])
        #expect(RefreshRules.followed(data, now: now) == ["fcb", "rm"])
        data.follows = [Follow(id: "football/81", overview: false, notch: false), madrid]
        #expect(RefreshRules.followed(data, now: now) == ["rm"])
    }
    @Test func aBusyAfternoonIsRationed() {
        var data = AppData(); data.follows = [Follow(id: "football/PL")]
        data.leagueMatches = Cached((0..<10).map { game("p\($0)", 100 + $0, 200 + $0, in: -1, league: "Premier League") }, at: now); data.leagueCodes = ["PL"]
        let ids = RefreshRules.followed(data, now: now)
        #expect(ids.count == 10)
        // After a minute only the first few are due, and after five all of them.
        let card = FootballCard(event: "e", state: .playing, phase: "", clock: "", home: .init(id: "", name: "", colour: "", score: 0, formation: nil, players: [], figures: [:]), away: .init(id: "", name: "", colour: "", score: 0, formation: nil, players: [], figures: [:]), events: [])
        data.footballCards = Dictionary(uniqueKeysWithValues: ids.map { ($0, Cached(card, at: now)) })
        func cards(_ later: TimeInterval) -> [Job] { RefreshRules.due(data, now: now + later, espn: true).filter { if case .card = $0 { true } else { false } } }
        #expect(cards(60) == ids.prefix(4).map(Job.card))
        #expect(cards(301).count == 10)
    }
    @Test func aLeagueCannotCrowdOutTheRest() {
        var data = AppData(); data.follows = [Follow(id: "football/PL"), madrid]
        data.leagueMatches = Cached((0..<10).map { game("p\($0)", 100 + $0, 200 + $0, in: 10 + Double($0), league: "Premier League") }, at: now)
        data.clubMatches["football/86"] = Cached([game("rm", 86, 1, in: 90)], at: now)
        let board = Board(data, now: now)
        #expect(board.upcoming(7).map(\.id) == ["p0", "p1", "p2", "rm"])
        #expect(board.footballNext.count == 11 && board.fixtures.count == 11)
        data.follows = [Follow(Catalogue.entry("football/PL")!), madrid]
        #expect(Board(data, now: now).fixtures.map(\.id) == ["rm"]) // a league starts without reminders
    }
    @Test func theBudgetGrowsWithWhatIsFollowed() {
        func needs(_ ids: [String], espn: Bool = true) -> Int { var data = AppData(); data.follows = ids.map { Follow(id: $0) }; return RefreshRules.cricketNeeds(data, now: now, espn: espn) }
        let nations = Catalogue.all.filter(\.isNation).map(\.id)
        #expect(needs(["f1", "football/86"]) == 0 && needs(["cricket/india"]) < 10 && needs(nations, espn: false) > 40)
        #expect(needs(["cricket/india"]) < needs(["cricket/india"], espn: false))
    }

    // MARK: Confetti

    @Test func confettiIsForFollowedTeams() throws {
        let new = try ESPNProvider.football(JSON(fixture("espn_soccer_summary")))
        var old = new; old.state = .playing
        func end(_ follows: Follow...) -> Moment? { Moment.all(old, new, match: "m", mine: Mine(follows)).last }
        let other = try #require(Catalogue.footballClubs.first { $0.espn == (new.home.name == "Real Madrid" ? new.away : new.home).id })
        #expect(end(madrid)?.title == "Real Madrid win!" && end(madrid)?.cheers == true)
        #expect(end(Follow(id: other.id))?.kind == .finish && end(Follow(id: other.id))?.cheers == false)
        #expect(end(madrid, Follow(id: other.id))?.kind == .finish && end()?.kind == .finish)
        #expect(end(Follow(id: "football/PD"))?.cheers == false) // following a league is not taking a side
    }
    @Test func cricketHasSidesToo() throws {
        let old = try ESPNProvider.cricket(JSON(fixture("espn_cricket_summary")))
        var new = old; new.state = .over
        func end(_ summary: String, _ follows: String..., winner: String? = nil) -> Moment? { new.summary = summary; new.winner = winner; return Moment.all(old, new, match: "m", mine: Mine(follows.map { Follow(id: $0) })).last }
        #expect(end("Sri Lanka won by 2 wickets", "cricket/sri-lanka")?.title == "Sri Lanka win!")
        #expect(end("SL won by 2 wickets", "cricket/sri-lanka", winner: "Sri Lanka")?.cheers == true)
        #expect(end("Sri Lanka won by 2 wickets", "cricket/india")?.kind != .win)
        #expect(end("Sri Lanka won by 2 wickets", "cricket/india", "cricket/sri-lanka")?.kind != .win)
    }

    // MARK: Saved scores

    @Test func scoresFromBeforeAreKept() throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString), cache = DiskCache(folder: folder)
        #expect(cache.read() == nil)
        func cached(_ value: String) -> String { #"{"value":\#(value),"fetchedAt":\#(now.timeIntervalSinceReferenceDate)}"# }
        func row(_ id: String, _ name: String) -> String { #"{"id":"\#(id)","name":"\#(name)","start":0,"end":1,"matchCount":74}"# }
        let table = #"[{"team":"Mumbai Indians","short":"MI","played":14,"won":9,"lost":5,"tied":0,"noResult":0}]"#
        let old = #"{"series":\#(cached("[\(row("a", "X tour of India")),\(row("b", "Indian Premier League 2026"))]")),"seriesMatches":{},"matchDetails":{},"iplTable":\#(cached(table)),"iplTableSeries":"b","usesESPN":false,"laLiga":\#(cached("[]"))}"#
        try Data(old.utf8).write(to: folder.appending(path: "cache-v1.json"))
        let data = try #require(cache.read())
        #expect(data.follows == Follow.original && data.usesESPN == false)
        #expect(data.cricketSearches["India"]?.value.map(\.id) == ["a"] && data.cricketSearches["Indian Premier League"]?.value.map(\.id) == ["b"])
        #expect(data.cricketTables["cricket/ipl"]?.value.season == "b" && data.cricketTables["cricket/ipl"]?.value.rows.first?.points == 18)
        #expect(data.footballTables["PD"] != nil)
        cache.save(data)
        #expect(!FileManager.default.fileExists(atPath: folder.appending(path: "cache-v1.json").path))
        #expect(cache.read()?.cricketTables.count == 1)
        cache.clear()
        #expect(cache.read() == nil)
    }
    @Test func unfollowingForgets() {
        var data = AppData(); data.follows = [barca]
        data.clubMatches = ["football/86": Cached([], at: now), "football/81": Cached([], at: now)]
        data.footballTables = ["PL": Cached([], at: now), "PD": Cached([], at: now)]
        data.cricketSearches["India"] = Cached([], at: now)
        data.forgetUnfollowed()
        #expect(Array(data.clubMatches.keys) == ["football/81"] && Array(data.footballTables.keys) == ["PD"] && data.cricketSearches.isEmpty)
    }
    @Test func aClubThatLeftTheCatalogueIsSkipped() {
        var data = AppData(); data.follows = [Follow(id: "football/999999"), madrid]
        #expect(data.following.map(\.id) == ["football/86"])
    }

    // MARK: ESPN

    @Test func cupTiesFromESPN() throws {
        func event(_ id: Int, _ slug: String, state: String, season: String) -> String {
            #"{"id":"\#(id)","date":"2026-12-17T20:00Z","timeValid":true,"league":{"slug":"\#(slug)"},"season":{"displayName":"\#(season)"},"competitions":[{"status":{"type":{"state":"\#(state)","completed":\#(state == "post")}},"competitors":[{"homeAway":"home","team":{"id":"1","displayName":"Deportivo","abbreviation":"DEP"},"score":{"value":1.0}},{"homeAway":"away","team":{"id":"86","displayName":"Real Madrid","abbreviation":"RMA"},"score":{"value":2.0}}]}]}"#
        }
        let matches = ESPNProvider.cups(try JSON(Data(#"{"events":[\#(event(1, "esp.1", state: "pre", season: "")),\#(event(2, "esp.copa_del_rey", state: "pre", season: "")),\#(event(3, "usa.trophy", state: "post", season: "2026-27 Desert Trophy"))]}"#.utf8)))
        #expect(matches.map(\.id) == ["espn-2", "espn-3"] && matches.map(\.competition) == ["Copa del Rey", "Desert Trophy"])
        #expect(matches[0].homeScore == nil && matches[0].phase == .scheduled && matches[0].kickoff == time("2026-12-17T20:00:00Z"))
        #expect(matches[1].awayScore == 2 && matches[1].phase == .finished && Catalogue.club(matches[1].away)?.id == "football/86")
    }
    @Test func cricketIsFiledUnderTheDateAtTheGround() {
        #expect(ESPNProvider.cricketDays(time("2026-12-17T00:30:00Z")) == ["20261217", "20261216"]) // Adelaide, or an evening in Trinidad
        #expect(ESPNProvider.cricketDays(time("2026-11-26T22:00:00Z")) == ["20261126", "20261127"]) // a morning in New Zealand
        #expect(ESPNProvider.cricketDays(time("2026-12-16T08:30:00Z")).first == "20261216")
    }
    @Test func cricketTableFromESPN() throws {
        func entry(_ name: String, rank: Int, won: Int) -> String { #"{"team":{"displayName":"\#(name)","abbreviation":"AB"},"stats":[{"name":"rank","value":\#(rank)},{"name":"matchesPlayed","value":5},{"name":"matchesWon","value":\#(won)},{"name":"matchesLost","value":\#(5 - won)},{"name":"matchPoints","value":\#(won * 2 + 1)}]}"# }
        let rows = ESPNProvider.table(try JSON(Data(#"{"children":[{"standings":{"entries":[\#(entry("B", rank: 2, won: 2)),\#(entry("A", rank: 1, won: 4))]}}]}"#.utf8)))
        #expect(rows.map(\.team) == ["A", "B"] && rows[0].points == 9 && rows[0].played == 5)
        #expect(ESPNProvider.table(try JSON(Data("{}".utf8))).isEmpty)
    }
}

@Suite struct TeamPageTests {
    private func cricket(_ status: String, _ one: String = "India", _ two: String = "Sri Lanka") -> BoardItem {
        .cricket(CricketMatch(id: "m", name: "\(one) vs \(two)", format: .odi, status: status, venue: "", start: time("2026-12-16T11:00:00Z"), teams: [one, two].map { .init(name: $0, short: ["India": "IND", "Sri Lanka": "SL", "India Women": "INDW"][$0] ?? "RSAW") }, innings: [.init(teamIndex: 0, runs: 200, wickets: 4, overs: 50)], started: true, ended: true))
    }
    @Test func longNamesShortenWithoutLookingAlike() throws {
        let sides = Catalogue.all.filter { $0.name.hasPrefix("Royal Challengers") }
        #expect(sides.count == 2 && Set(sides.map(\.brief)) == ["RCB", "RCB Women"])
        for name in ["Gujarat Giants Women", "Up Warriorz Women"] { #expect(Catalogue.isSquare(try #require(Catalogue.picture(cricketer: name)))) }
    }
    @Test func formComesFromTheResult() throws {
        let india = try #require(Catalogue.entry("cricket/india")), women = try #require(Catalogue.entry("cricket/india-women")), madrid = try #require(Catalogue.entry("football/86"))
        #expect(cricket("India won by 96 runs").outcome(for: india) == .win && cricket("IND won by 96 runs").outcome(for: india) == .win && cricket("Sri Lanka won by 6 wkts").outcome(for: india) == .loss)
        #expect(cricket("India Women won by 80 runs", "South Africa Women", "India Women").outcome(for: women) == .win && cricket("IND Women won by 80 runs", "South Africa Women", "India Women").outcome(for: women) == .win)
        #expect(cricket("Match drawn").outcome(for: india) == .draw && cricket("Match tied").outcome(for: india) == .draw && cricket("Match tied (Sri Lanka won the Super Over)").outcome(for: india) != .win)
        #expect(cricket("Match abandoned without a ball bowled").outcome(for: india) == nil)
        func football(_ home: Int, _ away: Int) -> BoardItem {
            let match = FootballMatch(id: "f", competition: "La Liga", kickoff: time("2026-12-16T11:00:00Z"), timeConfirmed: true, phase: .finished, home: .init(name: "Real Madrid", short: "RMA", key: "fd-86"), away: .init(name: "Arsenal", short: "ARS", key: "fd-57"), homeScore: home, awayScore: away, source: .footballData)
            var score = FootballScore(match: match); (score.home, score.away, score.isFinished) = (home, away, true)
            return .football(score)
        }
        #expect(football(2, 1).outcome(for: madrid) == .win && football(0, 1).outcome(for: madrid) == .loss && football(1, 1).outcome(for: madrid) == .draw)
        #expect(try football(0, 1).outcome(for: #require(Catalogue.entry("football/57"))) == .win)
    }
    /// Only four franchises have no badge anywhere. They get a drawn shield.
    @Test func everyTeamHasAPicture() {
        let bare = Catalogue.all.filter { $0.kind != .sport && !$0.isCountry && $0.crest == nil }.map(\.name)
        #expect(bare == ["Women's Premier League", "The Hundred (women)", "Rawalpindiz", "Washington Freedom"])
        #expect(Catalogue.entry("cricket/west-indies")?.crest != nil && Catalogue.entry("cricket/bpl") != nil)
        #expect(Catalogue.picture(cricketer: "MI London (Men)") != nil && Catalogue.picture(cricketer: "Sydney Sixers Women") == Catalogue.picture(cricketer: "Sydney Sixers"))
    }
}

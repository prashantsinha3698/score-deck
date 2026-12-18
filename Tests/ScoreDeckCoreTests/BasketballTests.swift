import Foundation
import Testing
@testable import ScoreDeckCore

private let nba = "basketball/nba"
private func team(_ short: String) -> CatalogueEntry { Catalogue.all.first { $0.league == nba && $0.short == short }! }

/// A made-up game between two real teams.
func game(_ away: String = "OKC", _ home: String = "CHA", _ start: String = "2026-12-19T00:00:00Z", _ phase: Game.Phase = .scheduled, score: (home: Int, away: Int)? = nil, period: Int = 0, clock: String = "", isBreak: Bool = false, source: Game.Source = .espn) -> Game {
    func side(_ short: String, _ score: Int?) -> Game.Side { let entry = team(short); return .init(team: entry.id, name: entry.name, short: short, score: score) }
    return Game(league: nba, source: source, start: time(start), phase: phase, period: period, clock: clock, isBreak: isBreak, home: side(home, score?.home), away: side(away, score?.away))
}

@Suite struct GameReading {
    @Test func everyTeamIsInTheCatalogue() {
        let teams = Catalogue.all.filter { $0.league == nba }
        #expect(teams.count == 30 && Set(teams.compactMap(\.espn)).count == 30 && Set(teams.map(\.short)).count == 30)
        #expect(teams.count { $0.group == "Eastern" } == 15 && teams.count { $0.group == "Western" } == 15)
        #expect(teams.allSatisfy { $0.crest != nil } && Catalogue.entry(nba)?.crest != nil)
        #expect(Catalogue.search("lakers").first?.id == "basketball/nba/los-angeles-lakers")
        #expect(Catalogue.search("sixers").first?.name == "Philadelphia 76ers")
        // Basketball's numbers are not football's: 86 is nobody here, and 13 is not a club.
        #expect(team("LAL").crest?.host() == "r2.thesportsdb.com")
    }
    @Test func monthList() throws {
        let games = try ESPNProvider.games(JSON(fixture("espn_nba_scoreboard")), league: nba)
        #expect(games.map(\.id) == ["nba-20261217-POR-IND", "nba-20261218-OKC-CHA", "nba-20261218-NYK-WAS", "nba-20261211-\(games[3].away.short)-\(games[3].home.short)"])
        let over = games[0]
        #expect(over.phase == .finished && over.home.score == 100 && over.away.score == 108 && over.event == "401910130")
        #expect(over.home.periods == [16, 31, 25, 28] && over.away.periods == [27, 35, 21, 25])
        #expect(over.home.name == "Indiana Pacers" && over.home.nick == "Pacers" && over.away.nick == "Trail Blazers" && over.home.record == "11-16")
        #expect(over.venue == "Gainbridge Fieldhouse" && over.clockText == "Final" && !over.isPostseason)
        // ESPN sends "0" for a game that has not started.
        #expect(games[1].phase == .scheduled && games[1].home.score == nil && games[1].timeConfirmed)
        #expect(games[3].note == "NBA Cup final")
    }
    /// Games that tip off at 10 PM in New York are already tomorrow in London and in India.
    @Test func theDayIsTheOneInNewYork() {
        #expect(game("LAL", "GSW", "2026-12-19T03:00:00Z").id == "nba-20261218-LAL-GSW")
        #expect(game("LAL", "GSW", "2026-12-19T05:30:00Z").day == "20261219")
    }
    @Test func statesOfPlay() throws {
        func read(_ name: String, _ state: String, period: Int, clock: String) throws -> Game {
            let text = String(decoding: try fixture("espn_nba_push"), as: UTF8.self)
            var root = try JSON(Data(text.utf8))
            let path = "/sports/0/leagues/0/events/0"
            try root.apply(patch: JSON(Data(#"[{"op":"replace","path":"\#(path)/fullStatus","value":{"displayClock":"\#(clock)","period":\#(period),"type":{"name":"\#(name)","state":"\#(state)"}}},{"op":"replace","path":"\#(path)/competitors/0/score","value":"61"},{"op":"replace","path":"\#(path)/competitors/1/score","value":"58"}]"#.utf8)))
            return try #require(ESPNProvider.pushedGames(root, league: nba).first)
        }
        let live = try read("STATUS_IN_PROGRESS", "in", period: 3, clock: "4:21")
        #expect(live.id == "nba-20261218-OKC-CHA" && live.phase == .playing && live.clockText == "Q3 4:21" && live.secondsLeft == 261)
        #expect(live.away.score == 61 && live.home.score == 58) // the first competitor is the away side here
        #expect(try read("STATUS_HALFTIME", "in", period: 2, clock: "0.0").clockText == "Half-time")
        #expect(try read("STATUS_END_PERIOD", "in", period: 3, clock: "0.0").clockText == "End of Q3")
        #expect(try read("STATUS_IN_PROGRESS", "in", period: 5, clock: "12.8").clockText == "OT 12.8")
        #expect(try read("STATUS_IN_PROGRESS", "in", period: 6, clock: "2:00").clockText == "2OT 2:00")
        #expect(try read("STATUS_FINAL", "post", period: 6, clock: "0.0").clockText == "Final, 2 overtimes")
        // ESPN calls a postponed game "post", like one that is over.
        let off = try read("STATUS_POSTPONED", "post", period: 0, clock: "0.0")
        #expect(off.phase == .postponed && off.home.score == nil)
    }
    @Test func otherTeamsAreLeftOut() throws {
        // The All-Star Game and friendlies have teams that nobody can follow.
        let root = try JSON(Data(#"{"events":[{"id":"1","date":"2027-02-14T22:00Z","competitions":[{"competitors":[{"homeAway":"home","team":{"id":"132374","displayName":"Team Stars"}},{"homeAway":"away","team":{"id":"132375","displayName":"Team Stripes"}}]}],"status":{"type":{"name":"STATUS_SCHEDULED","state":"pre"}}}]}"#.utf8))
        #expect(try ESPNProvider.games(root, league: nba).isEmpty)
        #expect(throws: FetchError.badData) { try ESPNProvider.games(JSON(Data("{}".utf8)), league: nba) }
    }
    @Test func table() throws {
        let rows = try ESPNProvider.gameTable(JSON(fixture("espn_nba_table")), league: nba)
        #expect(rows.count == 30)
        let east = rows.filter { $0.group == "Eastern" }
        #expect(east.count == 15 && east.map(\.seed) == Array(1...15))
        let bucks = try #require(east.last)
        #expect(bucks.name == "Milwaukee Bucks" && bucks.won == 5 && bucks.lost == 23 && bucks.percent == ".179" && bucks.behind == "14.5" && bucks.streak == "L5" && bucks.lastTen == "3-7")
    }
    @Test func boxScore() throws {
        let card = try ESPNProvider.gameCard(JSON(fixture("espn_nba_summary")))
        #expect(card.state == .over && card.home.id == "11" && card.away.id == "22")
        #expect(card.home.periods == [16, 31, 25, 28])
        #expect(card.away.players.count { $0.starter } == 5)
        let first = try #require(card.away.players.first)
        #expect(first.stats["PTS"] == "18" && first.stats["FG"] == "6-10" && first.points == 18 && first.number == "33" && first.position == "F")
        #expect(card.away.figures["totalRebounds"] == "46" && card.away.figures["leadChanges"] == "0")
        // The lead through the game, for the chart, and the last few plays.
        #expect(card.flow.first?.home == 0 && card.flow.last?.home == 100 && card.flow.last?.away == 108)
        #expect(card.flow.map(\.at) == card.flow.map(\.at).sorted() && card.flow.last!.at <= 2880 && card.flow.first!.at == 42)
        #expect(card.plays.count <= 12 && card.plays.last?.text == "End of Game")
        // Small enough to keep: every play would be ten times the size.
        #expect(try JSONEncoder().encode(card).count < 40_000)
    }
    /// The same document gives the score, so it changes together with the plays.
    @Test func scoreOnTheCard() throws {
        let game = try #require(ESPNProvider.cardGame(JSON(fixture("espn_nba_summary")), league: nba))
        #expect(game.phase == .finished && game.home.score == 100 && game.away.score == 108 && game.away.short == "POR")
        #expect(game.home.periods == [16, 31, 25, 28] && game.home.record == "11-16" && game.event != nil)
        #expect(game.period == 4) // once it is over the document does not say, so the quarters are counted
        #expect(ESPNProvider.cardGame(try JSON(Data("{}".utf8)), league: nba) == nil)
    }
    /// The push connection lists only the keys of plays, and keeps the plays themselves apart.
    @Test func pushedPlays() throws {
        let data = try fixture("espn_nba_summary"), whole = try ESPNProvider.gameCard(JSON(data))
        var root = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any]), entities: [String: Any] = [:], keys: [[String: String]] = []
        for var play in try #require(root["plays"] as? [[String: Any]]) {
            let id = try #require(play["id"] as? String)
            if let team = (play["team"] as? [String: Any])?["id"] as? String { play["team"] = ["$key": team] } else { play["team"] = ["$key": "0"] }
            entities[id] = play; keys.append(["$key": id])
        }
        root["plays"] = keys; root["entities"] = ["plays": entities]
        let pushed = try ESPNProvider.gameCard(JSON(JSONSerialization.data(withJSONObject: root)))
        #expect(!pushed.plays.isEmpty && pushed.plays == whole.plays && pushed.flow == whole.flow)
    }
    @Test func whereToLook() {
        #expect(ESPNRef(sport: .basketball, league: "nba", event: "401910133").topic == "gp-basketball-nba-401910133")
        #expect(ESPNRef(sport: .basketball, league: "nba", event: "").topic == "event-basketball-nba")
        #expect(ESPNRef(sport: .soccer, league: "all", event: "7").topic == "gp-soccer-7")
    }
}

@Suite struct BallDontLie {
    private final class Service: HTTPFetching, @unchecked Sendable {
        var replies: [Data]
        var asked: [(url: URL, headers: [String: String])] = []
        init(_ replies: [Data]) { self.replies = replies }
        func get(_ url: URL, headers: [String: String]) async throws -> Data { asked.append((url, headers)); return replies.removeFirst() }
    }
    @Test func games() throws {
        let games = try BallDontLieProvider.parse(fixture("bdl_games")).games
        #expect(games.map(\.id) == ["nba-20261217-POR-IND", "nba-20261218-OKC-CHA", "nba-20261218-NYK-WAS", "nba-20261220-BOS-LAL", "nba-20261219-SAS-GSW", "nba-20261215-SAS-NYK"])
        #expect(games[0].phase == .finished && games[0].home.periods == [16, 31, 25, 28] && games[0].source == .ballDontLie && games[0].event == nil)
        #expect(games[1].phase == .playing && games[1].period == 3 && games[1].clockText == "Q3 4:21" && games[1].home.periods == [30, 25, 15])
        #expect(games[2].clockText == "Half-time" && games[2].isBreak)
        #expect(games[3].phase == .scheduled && games[3].home.score == nil && games[3].start == time("2026-12-20T23:00:00Z"))
        #expect(games[4].phase == .postponed)
        #expect(games[5].home.periods == [30, 25, 30, 25, 10] && games[5].note == "NBA Cup final" && games[5].clockText == "Final, overtime")
    }
    /// 100 games are sent at a time, and the key goes in the header, never in the address.
    @Test func followsThePages() async throws {
        let first = Data(String(decoding: try fixture("bdl_games"), as: UTF8.self).replacing("\"next_cursor\":null", with: "\"next_cursor\":55").utf8)
        let service = Service([first, try fixture("bdl_games")])
        let games = try await BallDontLieProvider(http: service, key: "made-up").games(from: "2026-12-01", to: "2026-12-31")
        #expect(games.count == 12 && service.asked.count == 2)
        #expect(service.asked[1].url.query()?.contains("cursor=55") == true && service.asked[0].url.query()?.contains("start_date=2026-12-01") == true)
        #expect(service.asked.allSatisfy { $0.headers["Authorization"] == "made-up" && !$0.url.absoluteString.contains("made-up") })
    }
    @Test func tableFromResults() {
        func over(_ away: String, _ home: String, _ day: Int, _ score: (Int, Int), note: String = "") -> Game {
            var result = game(away, home, "2026-12-\(String(format: "%02d", day))T01:00:00Z", .finished, score: (score.0, score.1), period: 4)
            result.note = note
            return result
        }
        var playoff = over("BOS", "NYK", 9, (90, 80)); playoff.isPostseason = true
        // New York win three, then lose one. The Cup final and the play-offs do not count.
        let rows = GameRow.table(from: [over("BOS", "NYK", 2, (110, 100)), over("NYK", "BOS", 3, (90, 100)), over("MIA", "NYK", 4, (101, 100)), over("NYK", "MIA", 6, (120, 100)), over("SAS", "NYK", 15, (120, 118), note: "NBA Cup final"), playoff, game("LAL", "NYK")], league: nba)
        let knicks = rows.first { $0.short == "NYK" }!
        #expect(knicks.won == 3 && knicks.lost == 1 && knicks.seed == 1 && knicks.percent == ".750" && knicks.behind == "-" && knicks.streak == "L1" && knicks.lastTen == "3-1")
        let heat = rows.first { $0.short == "MIA" }!
        #expect(heat.won == 1 && heat.lost == 1 && heat.behind == "1" && heat.streak == "W1")
        #expect(rows.count == 30 && rows.filter { $0.group == "Western" }.map(\.seed) == Array(1...15))
        #expect(rows.first { $0.short == "LAL" }?.percent == ".000")
    }
    /// A season is named after the year it starts in.
    @Test func seasons() {
        #expect(Game.season(time("2026-12-19T00:00:00Z")) == 2026 && Game.season(time("2027-04-01T00:00:00Z")) == 2026 && Game.season(time("2027-10-20T00:00:00Z")) == 2027)
    }
}

@Suite struct GameKeeping {
    let now = time("2026-12-19T01:30:00Z")
    private func data(_ ids: [String] = [nba + "/oklahoma-city-thunder"]) -> AppData { var data = AppData(); data.follows = ids.map { Follow(id: $0) }; data.usesESPN = true; return data }

    /// The lists can be a few seconds behind the push connection. They must not undo a score.
    @Test func anOlderListIsIgnored() {
        var data = data()
        data.keep([game(.playing, (50, 52), 2, "3:00")], isPush: true, at: now)
        let changes = data.keep([game(.playing, (48, 52), 2, "3:24")], isPush: false, at: now + 5)
        #expect(changes.isEmpty)
        #expect(data.game("nba-20261218-OKC-CHA")?.value.home.score == 50)
        // Later it is believed, and a correction on the push connection is believed at once.
        data.keep([game(.playing, (48, 52), 2, "3:24")], isPush: false, at: now + 90)
        #expect(data.game("nba-20261218-OKC-CHA")?.value.home.score == 48)
        data.keep([game(.playing, (46, 52), 2, "3:30")], isPush: true, at: now + 91)
        #expect(data.game("nba-20261218-OKC-CHA")?.value.home.score == 46)
    }
    private func game(_ phase: Game.Phase, _ score: (Int, Int)? = nil, _ period: Int = 0, _ clock: String = "", isBreak: Bool = false, source: Game.Source = .espn) -> Game {
        ScoreDeckCoreTests.game(phase, score: score.map { ($0.0, $0.1) }, period: period, clock: clock, isBreak: isBreak, source: source)
    }
    @Test func theQuartersAreFilledIn() throws {
        var data = data()
        // The push connection sends totals only.
        for (score, period, isBreak) in [((10, 12), 1, false), ((25, 30), 1, true), ((31, 30), 2, false), ((55, 61), 2, true), ((57, 61), 3, false)] { data.keep([game(.playing, score, period, isBreak ? "0.0" : "6:00", isBreak: isBreak)], isPush: true, at: now) }
        let kept = try #require(data.game("nba-20261218-OKC-CHA")?.value)
        #expect(kept.home.periods == [25, 30, 2] && kept.away.periods == [30, 31, 0])
        // Without the start of the game they cannot be known, so nothing is better than a guess.
        var late = self.data()
        late.keep([game(.playing, (57, 61), 3, "6:00")], isPush: true, at: now)
        #expect(late.game("nba-20261218-OKC-CHA")?.value.home.periods == [])
    }
    @Test func onlyWhatIsUseful() {
        var data = data()
        data.keep([ScoreDeckCoreTests.game("OKC", "CHA", "2026-11-10T00:00:00Z", .finished, score: (90, 99)), ScoreDeckCoreTests.game("BOS", "MIA", "2026-11-10T00:00:00Z", .finished, score: (90, 99)), ScoreDeckCoreTests.game("BOS", "MIA", "2026-12-18T00:00:00Z", .finished, score: (90, 99)), ScoreDeckCoreTests.game("OKC", "LAL", "2026-09-10T00:00:00Z", .finished, score: (90, 99))], isPush: false, at: now)
        #expect(Set(data.games!.keys) == ["nba-20261109-OKC-CHA", "nba-20261217-BOS-MIA"])
        // A game that has moved to another day leaves its old place.
        data.keep([ScoreDeckCoreTests.game("OKC", "DAL", "2026-12-28T01:00:00Z")], isPush: false, at: now)
        data.keep([ScoreDeckCoreTests.game("OKC", "DAL", "2026-12-30T01:00:00Z")], isPush: false, at: now + 1, covering: "202612")
        #expect(data.games!.keys.filter { $0.hasSuffix("DAL") } == ["nba-20261229-OKC-DAL"])
        data.follows = []
        data.forgetUnfollowed()
        #expect(data.games?.isEmpty == true)
    }
    /// Turning ESPN off takes its unfinished scores away, and keeps the fixtures and results.
    @Test func turningESPNOff() {
        var data = data()
        data.keep([game(.playing, (50, 52), 2, "3:00"), ScoreDeckCoreTests.game("BOS", "OKC", "2026-12-17T01:00:00Z", .finished, score: (90, 99))], isPush: true, at: now)
        data.usesESPN = false
        let board = WidgetBoard(data, now: now)
        #expect(board.on.count == 1 && board.freshness(board.on[0]) == .old)
        guard case .game(let score) = board.on[0] else { Issue.record(); return }
        #expect(!score.game.hasScore && !score.isLive && score.note == "Waiting for the score")
        #expect(board.results.count == 1)
    }
    @Test func savedDataFromBefore() throws {
        // Version 2.2 saved no games.
        var old = try JSONSerialization.jsonObject(with: JSONEncoder().encode(AppData())) as! [String: Any]
        for key in ["games", "gameTables", "gameCards", "gameLists"] { old[key] = nil }
        let data = try JSONDecoder().decode(AppData.self, from: JSONSerialization.data(withJSONObject: old))
        #expect(data.games == nil && data.follows == Follow.original)
        var new = self.data()
        new.keep([game(.playing, (50, 52), 2, "3:00")], isPush: true, at: now)
        let back = try JSONDecoder().decode(AppData.self, from: JSONEncoder().encode(new))
        #expect(back.games?.keys.first == "nba-20261218-OKC-CHA" && back.follows(.basketball))
    }

    // MARK: When to ask

    @Test func firstRequests() {
        var data = data()
        #expect(RefreshRules.due(data, now: now, espn: true).contains(.gameMonth(nba, "202612")) && RefreshRules.due(data, now: now, espn: true).contains(.gameTable(nba)))
        #expect(RefreshRules.due(data, now: now, espn: true).contains(.gameMonth(nba, "202701"))) // three weeks ahead
        #expect(!RefreshRules.due(data, now: now, espn: true).contains { $0.provider == .ballDontLie })
        let off = RefreshRules.due(data, now: now)
        #expect(off.contains(.keyedGames(nba)) && off.contains(.keyedTable(nba)) && !off.contains { $0.lane == .espn })
        // ESPN could not answer, so the other source steps in.
        #expect(RefreshRules.due(data, now: now, espn: true, failing: [nba]).contains(.keyedGames(nba)))
        data.follows = [Follow(id: "cricket/india")]
        #expect(!RefreshRules.due(data, now: now, espn: true).contains { [.gameMonth(nba, "202612"), .gameTable(nba), .keyedGames(nba)].contains($0) })
        #expect(data.needs(.ballDontLie) == false && data.needs(.footballData) == false && self.data().needs(.ballDontLie) && !self.data().needs(.footballData))
    }
    @Test func liveScores() {
        var data = data()
        data.gameLists = ["\(nba)/202612": now, "\(nba)/202701": now, "\(nba)/keyed": now]
        data.gameTables = [nba: Cached([], at: now)]
        data.keep([game(.playing, (50, 52), 2, "3:00")], isPush: true, at: now - 20)
        let day = Job.gameDay(nba, "20261218")
        #expect(!RefreshRules.due(data, now: now, espn: true).contains(day)) // the push connection is delivering
        #expect(RefreshRules.due(data, now: now + 10, espn: true).contains(day))
        #expect(!RefreshRules.due(data, now: now + 10).contains(.keyedDay(nba, "20261218")) && RefreshRules.due(data, now: now + 45).contains(.keyedDay(nba, "20261218")))
        // Its own page follows a followed team's game play by play. The whole league's scores come together.
        #expect(RefreshRules.followed(data, now: now) == ["nba-20261218-OKC-CHA"] && RefreshRules.gameLeagues(data, now: now) == [nba])
        data.follows = [Follow(id: nba)]
        #expect(RefreshRules.followed(data, now: now).isEmpty && RefreshRules.gameLeagues(data, now: now) == [nba])
        data.keep([game(.finished, (101, 99), 4)], isPush: true, at: now)
        #expect(RefreshRules.gameLeagues(data, now: now).isEmpty && !RefreshRules.due(data, now: now + 400, espn: true).contains(day))
    }
}

@Suite struct GameBoard {
    let now = time("2026-12-19T01:30:00Z")
    private func data(_ follows: [Follow]) -> AppData {
        var data = AppData()
        data.follows = follows; data.usesESPN = true
        data.keep([game("OKC", "CHA", "2026-12-19T00:00:00Z", .playing, score: (50, 52), period: 2, clock: "3:00"), game("BOS", "MIA", "2026-12-19T01:00:00Z", .playing, score: (10, 2), period: 1, clock: "9:00"),
                   game("OKC", "DEN", "2026-12-17T01:00:00Z", .finished, score: (90, 99), period: 4), game("LAL", "OKC", "2026-12-21T01:00:00Z"), game("OKC", "UTA", "2026-12-23T01:00:00Z", .postponed), game("LAL", "MIA", "2026-12-20T01:00:00Z")], isPush: true, at: now)
        return data
    }
    @Test func aTeam() throws {
        let thunder = team("OKC"), board = Board(data([Follow(id: thunder.id)]), now: now)
        #expect(board.onNow.map(\.id) == ["nba-20261218-OKC-CHA"] && board.upcoming(5).map(\.id) == ["nba-20261220-LAL-OKC"] && board.results(5).map(\.id) == ["nba-20261216-OKC-DEN"])
        let on = try #require(board.onNow.first)
        #expect(on.sport == .basketball && on.route == .game("nba-20261218-OKC-CHA"))
        guard case .game(let score) = on else { Issue.record(); return }
        #expect(score.isLive && score.awayIsMine && !score.homeIsMine)
        #expect(board.results(1)[0].outcome(for: thunder) == .win && board.results(1)[0].outcome(for: team("DEN")) == .loss)
        #expect(board.matches(of: thunder).map(\.id).count == 4 && board.matches(of: thunder).count(where: board.isNext) == 1)
        #expect(board.fixtures.map(\.title) == ["Thunder v Lakers"] && board.fixtures[0].sport == .basketball)
        // An old score is not live.
        #expect(!Board(board.data, now: now + 400).gamesOn[0].isLive)
    }
    @Test func theLeague() {
        let board = Board(data([Follow(id: nba)]), now: now)
        #expect(board.onNow.count == 2 && board.matches(of: Catalogue.entry(nba)!).count == 6)
        #expect(Board(data([Follow(id: nba, overview: false)]), now: now).onNow.isEmpty)
    }
    @Test func slowScoresSaySo() {
        var data = data([Follow(id: team("OKC").id)])
        data.usesESPN = false
        data.games = nil
        data.keep([game("OKC", "CHA", "2026-12-19T00:00:00Z", .playing, score: (50, 52), period: 2, clock: "3:00", source: .ballDontLie)], isPush: false, at: now)
        let score = Board(data, now: now).gamesOn[0], widget = WidgetBoard(data, now: now)
        #expect(!score.isLive && score.isFromSlowSource && score.game.hasScore && widget.freshness(widget.on[0]) == .delayed)
    }
    /// Baskets come every half a minute, so a widget waits for its once-a-minute turn. A new quarter does not wait.
    @Test func widgets() throws {
        var data = data([Follow(id: team("OKC").id)]), watch = WidgetWatch()
        var redraws = [watch.needsRedraw(data, now: now)]
        data.keep([game("OKC", "CHA", "2026-12-19T00:00:00Z", .playing, score: (52, 52), period: 2, clock: "2:41")], isPush: true, at: now + 10)
        redraws += [watch.needsRedraw(data, now: now + 10), watch.needsRedraw(data, now: now + 60)]
        data.keep([game("OKC", "CHA", "2026-12-19T00:00:00Z", .playing, score: (52, 52), period: 2, clock: "0.0", isBreak: true)], isPush: true, at: now + 70)
        redraws.append(watch.needsRedraw(data, now: now + 70))
        #expect(redraws == [true, false, true, true])
        #expect(WidgetBoard(data, now: now + 70, choice: WidgetChoice(sport: .basketball)).on.count == 1 && WidgetBoard(data, now: now + 70, choice: WidgetChoice(sport: .football)).isEmpty)
        data.gameTables = [nba: Cached(try ESPNProvider.gameTable(JSON(fixture("espn_nba_table")), league: nba), at: now)]
        let table = try #require(WidgetBoard(data, now: now, choice: WidgetChoice(idle: .table)).table)
        // The table of the conference the followed team plays in.
        #expect(table.title == "NBA West" && table.rows.count == 15 && table.rows.first { $0.isMine }?.short == "OKC")
        #expect(table.rows[0].points.contains("-"))
    }
}

@Suite struct GameMoments {
    private func all(_ old: Game, _ new: Game, mine: [String] = ["OKC"]) -> [Moment] { Moment.all(old, new.filled(from: old), mine: Mine(mine.map { Follow(id: team($0).id) })) }
    private func at(_ score: (home: Int, away: Int), _ period: Int, _ clock: String, isBreak: Bool = false, _ phase: Game.Phase = .playing) -> Game { game("OKC", "CHA", "2026-12-19T00:00:00Z", phase, score: score, period: period, clock: clock, isBreak: isBreak).filled(from: nil) }

    @Test func tipOff() {
        let start = all(game(), at((0, 2), 1, "11:40"))
        #expect(start.map(\.kind) == [.start] && start[0].title == "Tip-off!" && start[0].sport == .basketball && start[0].key == "nba-20261218-OKC-CHA-start")
        // The app was opened in the third quarter.
        #expect(all(game(), at((60, 62), 3, "8:00")).isEmpty)
    }
    @Test func quarters() {
        #expect(all(at((20, 22), 1, "0:04"), at((20, 22), 1, "0.0", isBreak: true)).map(\.title) == ["End of 1st quarter"])
        let half = all(at((50, 52), 2, "0:04"), at((50, 52), 2, "0.0", isBreak: true))
        #expect(half.map(\.title) == ["Half-time"] && half[0].detail == "Hornets 50–52 Thunder")
        // A break that fell between two readings is still told, once: the key is the same.
        let missed = all(at((20, 22), 1, "0:04"), at((22, 22), 2, "11:30"))
        #expect(missed.map(\.key) == ["nba-20261218-OKC-CHA-quarter-1"])
        #expect(all(at((20, 22), 1, "0.0", isBreak: true), at((20, 22), 2, "12:00")).isEmpty)
        // A basket is not news: there are eighty in a game.
        #expect(all(at((20, 22), 1, "5:04"), at((23, 22), 1, "4:50")).isEmpty)
    }
    @Test func lateLead() {
        let change = all(at((98, 99), 4, "3:10"), at((100, 99), 4, "2:55"))
        #expect(change.map(\.kind) == [.leadChange] && change[0].title == "Lead change!" && change[0].detail == "Hornets lead by 1" && !change[0].cheers)
        #expect(all(at((99, 98), 4, "3:10"), at((99, 101), 4, "2:55"))[0].cheers)
        // Through a tie, the lead still changes hands only once.
        let tied = at((99, 99), 4, "3:00").filled(from: at((98, 99), 4, "3:10"))
        #expect(all(at((98, 99), 4, "3:10"), at((99, 99), 4, "3:00")).isEmpty)
        #expect(all(tied, at((99, 101), 4, "2:40")).isEmpty && all(tied, at((101, 99), 4, "2:40")).map(\.kind) == [.leadChange])
        #expect(all(at((98, 99), 4, "6:10"), at((100, 99), 4, "5:55")).isEmpty && all(at((98, 99), 3, "1:10"), at((100, 99), 3, "0:55")).isEmpty)
    }
    @Test func closeFinish() {
        let close = all(at((100, 102), 4, "1:04"), at((100, 102), 4, "0:58"))
        #expect(close.map(\.kind) == [.closeFinish] && close[0].detail == "Hornets 100–102 Thunder")
        #expect(all(at((100, 106), 4, "1:04"), at((100, 106), 4, "0:58")).isEmpty)
        #expect(all(at((100, 106), 4, "0:40"), at((103, 106), 4, "0:31")).map(\.kind) == [.closeFinish])
        #expect(all(at((100, 102), 4, "0:40"), at((100, 102), 4, "0:31")).isEmpty) // told already
    }
    @Test func overtime() {
        let over = all(at((110, 110), 4, "0:01"), at((110, 110), 4, "0.0", isBreak: true))
        #expect(over.map(\.kind) == [.overtime] && over[0].title == "Overtime!" && over[0].key.hasSuffix("overtime-1"))
        #expect(all(at((110, 110), 4, "0:01"), at((110, 110), 5, "5:00")).map(\.key) == over.map(\.key))
        #expect(all(at((120, 120), 5, "0:01"), at((120, 120), 5, "0.0", isBreak: true))[0].title == "Second overtime!")
    }
    @Test func results() {
        let win = all(at((100, 104), 4, "0:04"), at((100, 106), 4, "0.0", .finished))
        #expect(win.map(\.kind) == [.win] && win[0].title == "Thunder win!" && win[0].detail == "106–100 against Hornets" && win[0].cheers)
        let loss = all(at((107, 104), 4, "0:04"), at((107, 104), 4, "0.0", .finished))
        #expect(loss.map(\.kind) == [.finish] && loss[0].title == "Final score" && !loss[0].cheers)
        // Both teams are followed, so neither gets the confetti.
        #expect(all(at((107, 104), 4, "0:04"), at((107, 104), 4, "0.0", .finished), mine: ["OKC", "CHA"]).map(\.kind) == [.finish])
        #expect(all(at((110, 112), 5, "0:04"), at((110, 112), 5, "0.0", .finished))[0].score == "After overtime")
    }
    @Test func bigScorers() throws {
        let card = try ESPNProvider.gameCard(JSON(fixture("espn_nba_summary"))), index = 0
        func with(_ points: Int) -> GameCard { var new = card; new.state = .playing; new.away.players[index].stats["PTS"] = "\(points)"; return new }
        let match = game("POR", "IND", "2026-12-18T00:00:00Z", .playing, score: (90, 99), period: 4, clock: "4:00")
        let mine = Mine([Follow(id: team("POR").id)])
        let forty = Moment.all(with(38), with(41), in: match, mine: mine)
        #expect(forty.map(\.kind) == [.bigScorer] && forty[0].title == "40 points!" && forty[0].figure == "40" && forty[0].detail == "\(card.away.players[0].name) has 41 for Trail Blazers" && forty[0].cheers)
        #expect(Moment.all(with(41), with(44), in: match, mine: mine).isEmpty && Moment.all(with(48), with(51), in: match, mine: mine)[0].title == "50 points!")
    }
    @Test func reminders() {
        var data = AppData()
        data.follows = [Follow(id: team("OKC").id)]
        let now = time("2026-12-18T23:50:00Z")
        data.keep([game()], isPush: false, at: now)
        let board = Board(data, now: now)
        #expect(board.reminders(lead: 900).map(\.title) == ["Starts in 10 min"] && board.reminders(lead: 900)[0].score == "NBA · 5:30 AM")
        #expect(board.countdowns(soon: 900)[0].begins == "Tip\noff!" && board.countdowns(soon: 900)[0].key == "nba-20261218-OKC-CHA-start")
        data.keep([game("OKC", "CHA", "2026-12-19T00:00:00Z", .postponed)], isPush: false, at: now + 1)
        #expect(Board(data, now: now).reminders(lead: 900).isEmpty)
    }
}

@Suite struct GameNews {
    @Test func lists() {
        let feeds = NewsFeed.wanted([team("LAL"), team("CHA")], espn: true)
        #expect(feeds.map(\.id) == ["The Guardian/sport/los-angeles-lakers", "ESPN/basketball/nba/news?limit=30&team=13", "The Guardian/sport/nba", "ESPN/basketball/nba/news?limit=30&team=30"])
        #expect(NewsFeed.wanted([Catalogue.entry(nba)!], espn: false).map(\.id) == ["The Guardian/sport/nba"])
    }
    /// ESPN's team 86 is Real Madrid in football. In basketball 13 is the Lakers, and in football it is somebody else.
    @Test func numbersAreReadInTheirOwnSport() throws {
        let root = try JSON(Data(#"{"articles":[{"type":"Story","headline":"A quiet win","published":"2026-12-18T10:00:00Z","links":{"web":{"href":"https://www.espn.com/nba/story/1"}},"categories":[{"type":"team","teamId":13}]},{"type":"Story","headline":"Guard joins in a three-team trade","published":"2026-12-18T10:00:00Z","links":{"web":{"href":"https://www.espn.com/nba/story/2"}},"categories":[{"type":"team","teamId":13}]}]}"#.utf8))
        let stories = try NewsProvider.espn(root, NewsFeed(source: .espn, sport: .basketball, path: "basketball/nba/news?limit=30", owner: nba))
        #expect(stories.map(\.about) == [[nba, "basketball/nba/los-angeles-lakers"], [nba, "basketball/nba/los-angeles-lakers"]])
        #expect(stories.map(\.kind) == [.news, .transfer])
    }
}

private func game(_ phase: Game.Phase, score: (home: Int, away: Int)?, period: Int, clock: String, isBreak: Bool, source: Game.Source) -> Game { game("OKC", "CHA", "2026-12-19T00:00:00Z", phase, score: score, period: period, clock: clock, isBreak: isBreak, source: source) }

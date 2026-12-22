import Foundation
import Testing
@testable import ScoreDeckCore

@Suite struct ESPNTests {
    @Test func cricketScorecard() throws {
        let card = try ESPNProvider.cricket(JSON(fixture("espn_cricket_summary")))
        #expect(card.state == .playing && card.teams == ["India", "Sri Lanka"])
        let innings = try #require(card.innings.first)
        #expect(card.innings.count == 1) // the fielding side's empty entry is not an innings
        #expect(innings.team == "India" && innings.runs == 361 && innings.wickets == 5 && innings.extras == 9)
        #expect(innings.batters.map(\.player.name).prefix(3) == ["Rupak Sadedo", "Sikuvin Gusa", "Vimum Koduv"])
        #expect(innings.batters.count == 7)
        let rupak = innings.batters[0]
        #expect(rupak.runs == 179 && rupak.balls == 122 && rupak.sixes == 11 && rupak.dismissal == "c Rirekilaf b Cagodugi")
        #expect(rupak.player.photo?.absoluteString == "https://a.espncdn.com/combiner/i?img=/i/headshots/cricket/players/full/34102.png&w=240&h=240&scale=crop")
        #expect(innings.batters.filter(\.atCrease).map(\.player.name) == ["KL Raton", "Nitoli Kiniv Rasag"])
        #expect(innings.batters.first(where: \.onStrike)?.player.name == "Nitoli Kiniv Rasag")
        #expect(innings.batters.last?.player.photo == nil) // ESPN's blank silhouette is not a photo
        let malenofet = try #require(innings.bowlers.filter(\.bowling).first)
        #expect(malenofet.player.name == "Divakum Malenofet" && malenofet.overs == "10" && malenofet.wickets == 2 && malenofet.runs == 78)
        #expect(innings.bowlers.count == 6)
        #expect(innings.falls.map(\.runs) == [143, 187, 287, 320, 340])
        #expect(card.balls.map(\.id) == card.balls.map(\.id).sorted())
        #expect(card.lastOver.count <= 8 && !card.lastOver.isEmpty)
        #expect(card.squad.count == 22)
    }
    @Test func scorecardUpdatesTheListedMatch() throws {
        let card = try ESPNProvider.cricket(JSON(fixture("espn_cricket_summary")))
        var match = try CricketProvider.parseMatch(fixture("cric_match_info")).value
        match = match.updated(with: card)
        #expect(match.batting?.score == "361/5" && match.batting?.teamIndex == 0 && !match.ended)
        match.teams.reverse()
        #expect(match.updated(with: card).batting?.teamIndex == 1)
    }
    @Test func findsTheSameMatch() throws {
        var match = try CricketProvider.parseMatch(fixture("cric_match_info")).value
        let panel = try JSON(fixture("espn_panel_past"))
        #expect(ESPNProvider.find(match, in: panel) == nil) // the panel is for 13 December
        match.start = time("2026-12-13T08:30:00Z")
        #expect(ESPNProvider.find(match, in: panel) == ESPNRef(sport: .cricket, league: "24286", event: "1529235"))
        #expect(ESPNProvider.day(time("2026-12-18T02:00:00Z")) == "20261217")
    }
    @Test func footballDetail() throws {
        let card = try ESPNProvider.football(JSON(fixture("espn_soccer_summary")))
        #expect(card.state == .over && card.home.name == "Real Madrid" && card.home.score == 5 && card.away.score == 0)
        #expect(card.hasLineups && card.home.formation == "4-2-3-1" && card.home.players.filter(\.starter).count == 11)
        #expect(card.events.first(where: \.isGoal)?.player == "Kesavo Mínaki" && card.events.first(where: \.isGoal)?.kind == "penalty")
        #expect(card.events.filter(\.isGoal).count == 5)
        #expect(card.home.figures["possessionPct"] == "63.7")
    }

    @Test func plainSummaries() {
        #expect(ESPNProvider.plain("Sri Lanka won toss & fielded") == "Sri Lanka won the toss and chose to field")
        #expect(ESPNProvider.plain("Sri Lanka won by 6 wkts (47b rem)") == "Sri Lanka won by 6 wickets with 47 balls left")
    }

    @Test func ballsAreWrittenLikeAScorer() throws {
        func label(_ over: String, _ value: Int, _ text: String, out: Bool = false) throws -> String {
            let raw = #"{"scoreValue":\#(value),"over":{\#(over)},"dismissal":{"dismissal":\#(out)},"shortText":"A to B, \#(text)"}"#
            return try ESPNProvider.delivery(JSON(Data(raw.utf8))).1
        }
        let none = #""byes":0,"legByes":0,"wide":0,"noBall":0"#
        #expect(try label(none, 0, "no run") == "0")
        #expect(try label(none, 2, "2 runs") == "2")
        #expect(try label(none, 4, "FOUR") == "4")
        #expect(try label(none, 6, "SIX") == "6")
        #expect(try label(none, 0, "OUT", out: true) == "W")
        #expect(try label(none, 1, "OUT", out: true) == "W+1")
        #expect(try label(#""legByes":1"#, 1, "1 leg bye") == "1LB")
        #expect(try label(#""byes":4"#, 4, "4 byes") == "4B")
        #expect(try label(#""wide":1"#, 1, "1 wide") == "WD")
        #expect(try label(#""wide":5"#, 5, "5 wide") == "5WD")
        #expect(try label(#""noBall":1"#, 1, "1 no ball") == "NB")
        #expect(try label(#""noBall":1"#, 5, "(no ball) FOUR") == "NB+4")
    }
    @Test func extrasCountInRunsButNotInTheSix() {
        func ball(_ label: String) -> CricketCard.Ball { .init(id: 1, over: 1001, kind: .extra, label: label, text: "") }
        #expect(["0", "4", "W", "W+1", "1LB", "4B", "WD", "5WD", "NB", "NB+4"].map { ball($0).runs } == [0, 4, 0, 1, 1, 4, 1, 5, 1, 5])
        #expect(["1", "W", "1LB", "WD", "2WD", "NB", "NB+4"].map { ball($0).counts } == [true, true, true, false, false, false, false])
    }

    // MARK: Push

    @Test func appliesARealCompressedMessage() throws {
        let text = String(decoding: try fixture("espn_push"), as: UTF8.self)
        let message = try #require(PushMessage(text))
        #expect(message.op == "P" && message.sequence == 2659 && message.topic == "gp-cricket-1529236")
        var document = try JSON(fixture("espn_cricket_summary"))
        let changes = JSON.array(try message.patch().array.filter { $0["path"].string?.contains("statistics") == false })
        #expect(!changes.array.isEmpty)
        try document.apply(patch: changes)
        #expect(document["header"]["competitions"][0]["competitors"][0]["score"].string == "370/5 (46/50 ov)")
        #expect(try ESPNProvider.cricket(document).innings[0].batters.first(where: \.onStrike)?.player.name == "KL Raton")
    }
    @Test func patchOperations() throws {
        var json = try JSON(Data(#"{"a":[1,2,3],"b":{"c/d":1,"e":{"f":true}}}"#.utf8))
        try json.apply(patch: JSON(Data(#"[{"op":"add","path":"/a/1","value":9},{"op":"remove","path":"/a/0"},{"op":"add","path":"/a/-","value":7},{"op":"replace","path":"/b/c~1d","value":"x"},{"op":"add","path":"/b/n","value":null},{"op":"move","from":"/b/e","path":"/g"}]"#.utf8)))
        #expect(json == (try JSON(Data(#"{"a":[9,2,3,7],"b":{"c/d":"x","n":null},"g":{"f":true}}"#.utf8))))
    }
    @Test func refusesAPatchThatDoesNotFit() throws {
        for patch in [#"[{"op":"replace","path":"/a/9","value":1}]"#, #"[{"op":"replace","path":"/x/y","value":1}]"#, #"[{"op":"odd","path":"/a"}]"#] {
            var json = try JSON(Data(#"{"a":[1]}"#.utf8))
            #expect(throws: FetchError.self) { try json.apply(patch: JSON(Data(patch.utf8))) }
        }
    }

    // MARK: Moments

    @Test func momentsFollowThePlay() throws {
        let old = try ESPNProvider.cricket(JSON(fixture("espn_cricket_summary")))
        func next(_ change: (inout CricketCard) -> Void) -> Moment.Kind? {
            var card = old; change(&card)
            return Moment.between(old, card, match: "m")?.kind
        }
        func bowl(_ kind: CricketCard.Ball.Kind, _ card: inout CricketCard) {
            card.balls.append(.init(id: old.balls.last!.id + 10, over: 1045, kind: kind, label: "", text: "A to B, SIX"))
        }
        #expect(next { _ in } == nil)
        #expect(next { bowl(.six, &$0) } == .six)
        #expect(next { bowl(.dot, &$0) } == nil)
        #expect(next { bowl(.wicket, &$0); $0.innings[0].batters[4].out = true; $0.innings[0].batters[4].dismissal = "b Silat" } == .wicket)
        #expect(next { bowl(.four, &$0); $0.innings[0].batters[4].runs = 51 } == .fifty)
        #expect(next { $0.innings[0].batters[1].runs = 102 } == .hundred)
        #expect(next { $0.state = .over; $0.summary = "India won by 20 runs" } == .win)
        #expect(next { $0.state = .over; $0.summary = "Sri Lanka won by 2 wickets" } == nil)
        #expect(next { $0.innings.append($0.innings[0]); $0.innings[1].number = 2 } == nil) // a new innings is not a burst of runs
    }
    @Test func goals() throws {
        let new = try ESPNProvider.football(JSON(fixture("espn_soccer_summary")))
        var old = new; old.home.score = 4
        #expect(Moment.between(old, new, match: "m")?.kind == .goal)
        old = new; old.state = .playing
        #expect(Moment.between(old, new, match: "m")?.title == "Real Madrid win!")
        #expect(Moment.between(new, new, match: "m") == nil)
    }

    // MARK: Refresh

    @Test func espnSparesTheCricketAllowance() {
        let t = RefreshTests(), now = t.now
        let old = t.data(t.live(), fetched: now.addingTimeInterval(-3600))
        #expect(RefreshRules.due(old, now: now, espn: true).contains(.card("m")))
        #expect(!RefreshRules.due(old, now: now, espn: true).contains(.cricketMatch("m")))
        // ESPN could not supply it, so the slower source takes over. The same when it is turned off.
        #expect(RefreshRules.due(old, now: now, espn: true, failing: ["m"]).contains(.cricketMatch("m")))
        #expect(!RefreshRules.due(old, now: now).contains(.card("m")))
    }
    @Test func finishedScorecardStopsPolling() throws {
        let t = RefreshTests(), now = t.now
        var d = t.data(t.live(), fetched: now.addingTimeInterval(-3600))
        var card = try ESPNProvider.cricket(JSON(fixture("espn_cricket_summary")))
        d.cricketCards = ["m": Cached(card, at: now.addingTimeInterval(-10))]
        #expect(!RefreshRules.due(d, now: now, espn: true).contains(.card("m")))
        #expect(d.cricket(now)[0].batting?.runs == 361)
        card.state = .over
        d.cricketCards = ["m": Cached(card, at: now.addingTimeInterval(-9000))]
        #expect(d.cricket(now)[0].ended)
        #expect(!RefreshRules.due(d, now: now, espn: true).contains { $0 == .card("m") || $0 == .cricketMatch("m") })
    }

    @Test func olderScoreNeverReplacesANewerOne() throws {
        let t = RefreshTests(), now = t.now
        var d = t.data(t.live(), fetched: now) // asked for just now
        let card = try ESPNProvider.cricket(JSON(fixture("espn_cricket_summary")))
        let asked = now.addingTimeInterval(-600)
        d.cricketCards = ["m": Cached(card, at: asked)]
        func detail(_ overs: Double, ended: Bool = false) {
            d.matchDetails["m"]?.value.innings = [Innings(teamIndex: 0, runs: 300, wickets: 5, overs: overs)]
            d.matchDetails["m"]?.value.ended = ended
        }
        let overs = try #require(card.innings.last?.overs)
        detail(overs - 5)
        #expect(d.cricket(now)[0].batting?.runs == 361)
        #expect(d.cricketUpdated(d.cricket(now)[0]) == asked)
        detail(overs + 1)
        #expect(d.cricket(now)[0].batting?.runs == 300)
        detail(overs - 5, ended: true)
        #expect(d.cricket(now)[0].ended)
    }

    // MARK: Players

    @Test func careerPrefersTheNewerFigures() throws {
        struct Reply: Decodable { var data: CricketProvider.PlayerDTO }
        let player = try JSONDecoder().decode(Reply.self, from: fixture("cric_player")).data
        let career = CricketProvider.career(player)
        #expect(career.rows.map(\.format) == ["Tests", "ODIs", "T20Is", "IPL"])
        #expect(career.rows[1].runs == "11176" && career.rows[1].hundreds == "32" && career.rows[3].wickets == "15")
        #expect(CricketProvider.matches(player, DateComponents(year: 1988, month: 2, day: 11)) == true)
        #expect(CricketProvider.matches(player, DateComponents(year: 1994, month: 9, day: 5)) == false)
        #expect(CricketProvider.matches(player, nil) == nil)
    }
    @Test func drivers() throws {
        let drivers = try OpenF1Provider.parseDrivers(fixture("of1_drivers"))
        #expect(drivers.count == 3 && drivers[0].name == "Luneb Nidora" && drivers[0].photo != nil)
    }
}

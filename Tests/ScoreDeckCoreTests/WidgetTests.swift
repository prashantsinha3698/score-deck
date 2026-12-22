import Foundation
import Testing
@testable import ScoreDeckCore

@Suite struct WidgetTests {
    let now = time("2026-12-16T11:00:00Z")

    func match(_ id: String, start: Date, runs: Int? = nil, ended: Bool = false) -> CricketMatch {
        CricketMatch(id: id, name: "India vs X, 2nd ODI", format: .odi, status: "", venue: "Pune", start: start, teams: [.init(name: "India", short: "IND"), .init(name: "X", short: "X")],
                     innings: runs.map { [.init(teamIndex: 0, runs: $0, wickets: 2, overs: 20)] } ?? [], started: runs != nil, ended: ended)
    }
    func card(_ runs: Int, _ state: MatchState = .playing) -> CricketCard {
        CricketCard(event: "e", state: state, phase: "Live", summary: "", teams: ["India", "X"],
                    innings: [.init(number: 1, team: "India", runs: runs, wickets: 2, overs: 30, target: 0, extras: 0, runRate: "", isCurrent: true, batters: [], bowlers: [], falls: [])], balls: [], squad: [])
    }
    func data(_ matches: [CricketMatch]) -> AppData {
        var d = AppData()
        d.cricketSearches["India"] = Cached([CricketSeries(id: "s", name: "X tour of India", start: now.addingTimeInterval(-5 * 86400), end: now.addingTimeInterval(9 * 86400), matchCount: 3)], at: now)
        d.seriesMatches["s"] = Cached(matches, at: now.addingTimeInterval(-7200))
        return d
    }
    /// One match in progress with an ESPN score fetched a minute ago, one to come and one finished.
    func busy() -> AppData {
        var d = data([match("old", start: now.addingTimeInterval(-3 * 86400), runs: 250, ended: true), match("on", start: now.addingTimeInterval(-7200)), match("next", start: now.addingTimeInterval(86400)), match("later", start: now.addingTimeInterval(3 * 86400))])
        d.cricketCards = ["on": Cached(card(150), at: now.addingTimeInterval(-60))]
        d.f1Sessions = Cached([F1Session(id: 1, meeting: 1, meetingName: "Bahrain Grand Prix", circuit: "Sakhir", country: "Bahrain", name: "Race", start: now.addingTimeInterval(3600), end: now.addingTimeInterval(7200), cancelled: false)], at: now)
        return d
    }
    func football(_ phase: FootballMatch.Phase, score: Int?) -> FootballMatch {
        FootballMatch(id: "f", competition: "La Liga", kickoff: now.addingTimeInterval(-3000), timeConfirmed: true, phase: phase, home: .init(name: "Real Madrid CF", short: "RMA"), away: .init(name: "Y", short: "Y"), homeScore: score, awayScore: score, source: .footballData)
    }
    func footballCard(_ home: Int) -> FootballCard {
        func side(_ score: Int) -> FootballCard.Side { .init(id: "", name: "", colour: "", score: score, formation: nil, players: [], figures: [:]) }
        return FootballCard(event: "e", state: .playing, phase: "", clock: "50'", home: side(home), away: side(0), events: [])
    }

    @Test func liveMatchLeads() {
        let board = WidgetBoard(busy(), now: now)
        #expect(board.lead?.id == "on")
        #expect(board.on.map(\.id) == ["on"])
        #expect(board.matches(3).map(\.id) == ["on", "next", "later"])
        #expect(board.latest?.id == "old")
        #expect(board.session?.name == "Race")
    }
    @Test func nextFixtureLeadsWhenNothingIsOn() {
        #expect(WidgetBoard(data([match("next", start: now.addingTimeInterval(86400))]), now: now).lead?.id == "next")
        #expect(WidgetBoard(AppData(), now: now).isEmpty)
    }
    @Test func liveEndsFiveMinutesAfterTheScore() throws {
        let fresh = WidgetBoard(busy(), now: now), item = try #require(fresh.on.first)
        #expect(fresh.freshness(item) == .live)
        let old = WidgetBoard(busy(), now: now.addingTimeInterval(241), readAt: now)
        #expect(old.freshness(item) == .old)
        #expect(old.updated(item) == now.addingTimeInterval(-60))
    }
    @Test func slowSourceIsDelayedNeverLive() throws {
        var d = busy()
        d.cricketCards = nil
        d.matchDetails["on"] = Cached(match("on", start: now.addingTimeInterval(-7200), runs: 90), at: now)
        let board = WidgetBoard(d, now: now)
        #expect(board.freshness(try #require(board.on.first)) == .delayed)
    }
    @Test func espnSwitchIsRespected() throws {
        var d = busy()
        d.matchDetails["on"] = Cached(match("on", start: now.addingTimeInterval(-7200), runs: 90), at: now.addingTimeInterval(-600))
        d.usesESPN = false
        let board = WidgetBoard(d, now: now)
        guard case .cricket(let shown) = try #require(board.on.first) else { Issue.record("Not cricket"); return }
        #expect(shown.innings.first?.runs == 90)
        #expect(board.freshness(.cricket(shown)) == .delayed)
        // Finished scorecards stay, as they do in the app.
        d.cricketCards = ["old": Cached(card(260, .over), at: now)]
        #expect(d.allowingForESPNSwitch.cricketCards?["old"] != nil)
    }
    @Test func timeAloneNeverSwapsTheFootballScore() throws {
        var d = AppData()
        d.clubMatches["football/86"] = Cached([football(.live, score: 0)], at: now.addingTimeInterval(-30))
        d.footballCards = ["f": Cached(footballCard(2), at: now.addingTimeInterval(-100))]
        for later in [0.0, 250, 900] {
            let board = WidgetBoard(d, now: now.addingTimeInterval(later), readAt: now), item = try #require(board.on.first)
            guard case .football(let score) = item else { Issue.record("Not football"); return }
            #expect(score.home == 2)
            #expect(board.freshness(item) == (later < 200 ? .live : .old))
        }
    }
    @Test func slowFootballSourceIsDelayedNeverLive() throws {
        var d = AppData()
        for age in [40.0, 400] {
            d.clubMatches["football/86"] = Cached([football(.live, score: 1)], at: now.addingTimeInterval(-age))
            let board = WidgetBoard(d, now: now)
            #expect(board.freshness(try #require(board.on.first)) == .delayed)
        }
    }
    @Test func timelineChangesWhenLiveEndsAndWhenAMatchStarts() {
        let d = busy(), dates = WidgetBoard.moments(d, from: now)
        #expect(dates.first == now)
        #expect(dates == dates.sorted() && Set(dates).count == dates.count)
        #expect(dates.contains(now.addingTimeInterval(240))) // LIVE runs out
        #expect(dates.contains(now.addingTimeInterval(86400))) // "next" starts
        #expect(dates.count < 60)
        // Two matches updated seconds apart share their ticks, but each stops being LIVE on time.
        var two = d
        two.seriesMatches["s"]?.value.append(match("on2", start: now.addingTimeInterval(-7200)))
        two.cricketCards?["on2"] = Cached(card(80), at: now.addingTimeInterval(-40))
        let both = WidgetBoard.moments(two, from: now)
        #expect(both.contains(now.addingTimeInterval(240)) && both.contains(now.addingTimeInterval(260)))
        #expect(both.count <= dates.count + 1)
        #expect(WidgetBoard.nextReading(d, from: now) == now.addingTimeInterval(15 * 60))
        #expect(WidgetBoard.nextReading(data([]), from: now) == now.addingTimeInterval(3600))
    }
    @Test func appAsksForARedrawOnlyWhenItMatters() {
        var watch = WidgetWatch()
        var d = busy()
        func asks(_ seconds: Double) -> Bool { watch.needsRedraw(d, now: now.addingTimeInterval(seconds)) }
        #expect(asks(0))
        #expect(!asks(15))
        d.cricketCards?["on"] = Cached(card(156), at: now.addingTimeInterval(30))
        #expect(!asks(30)) // runs wait their turn
        #expect(asks(60) && !asks(75)) // once a minute while it is live
        #expect(!asks(420) && asks(660)) // no news for over five minutes, so it is not live
        d.usesESPN = false
        #expect(asks(675))
        d.cricketCards?["on"] = Cached(card(200, .over), at: now.addingTimeInterval(680))
        #expect(asks(690)) // the match ended
    }
    @Test func formulaOnePositionsAreLive() {
        var d = busy()
        let race = F1Session(id: 7, meeting: 1, meetingName: "Bahrain Grand Prix", circuit: "Sakhir", country: "Bahrain", name: "Race", start: now - 1800, end: now + 5400, cancelled: false)
        d.f1Sessions = Cached([race], at: now)
        #expect(WidgetBoard(d, now: now).freshness(.session(race)) == .old)
        d.f1Live = Cached(F1Card(session: race, state: .playing, lap: 12, order: ["Max Verstappen", "Lando Norris", "Oscar Piastri"]), at: now - 20)
        #expect(WidgetBoard(d, now: now).positions(race)?.value.lap == 12 && WidgetBoard(d, now: now).freshness(.session(race)) == .live)
        #expect(WidgetBoard(d, now: now + 600).freshness(.session(race)) == .old)
        var watch = WidgetWatch()
        func asks(_ seconds: Double) -> Bool { watch.needsRedraw(d, now: now + seconds) }
        #expect(asks(0))
        #expect(!asks(15))
        d.f1Live?.value.order.swapAt(0, 1)
        #expect(asks(30)) // a new leader goes at once
        d.usesESPN = false
        #expect(WidgetBoard(d, now: now).positions(race) == nil)
    }
    @Test func oldCacheWithoutTheSwitchStillLoads() throws {
        var d = busy(); d.usesESPN = nil
        let loaded = try JSONDecoder().decode(AppData.self, from: JSONEncoder().encode(d))
        #expect(loaded.usesESPN == nil && loaded.allowingForESPNSwitch.cricketCards?["on"] != nil)
    }

    // MARK: Settings of one copy

    private func busyWithFootball() -> AppData {
        var d = busy()
        func team(_ id: Int, _ name: String) -> FootballTeam { .init(name: name, short: String(name.prefix(3)).uppercased(), key: "fd-\(id)") }
        func game(_ id: String, _ home: Int, in seconds: Double, _ phase: FootballMatch.Phase, _ score: Int?, league: String = "La Liga") -> FootballMatch {
            .init(id: id, competition: league, kickoff: now + seconds, timeConfirmed: true, phase: phase, home: team(home, home == 86 ? "Real Madrid" : "Arsenal"), away: team(1, "Other"), homeScore: score, awayScore: score.map { _ in 0 }, source: .footballData)
        }
        d.clubMatches["football/86"] = Cached([game("rm", 86, in: -5400, .live, 1), game("rm-next", 86, in: 2 * 86400, .scheduled, nil), game("rm-old", 86, in: -4 * 86400, .finished, 2)], at: now - 60)
        d.leagueMatches = Cached([game("pl", 57, in: 4 * 3600, .scheduled, nil, league: "Premier League")], at: now)
        d.footballTables["PD"] = Cached((1...20).map { FootballRow(position: $0, team: team($0 == 12 ? 86 : 200 + $0, "Club \($0)"), played: 16, won: 0, drawn: 0, lost: 0, goalDifference: 0, points: 60 - $0) }, at: now)
        return d
    }
    @Test func oneSportShowsNothingElse() {
        let d = busyWithFootball()
        #expect(Set(WidgetBoard(d, now: now).on.map(\.id)) == ["on", "rm"])
        let football = WidgetBoard(d, now: now, choice: .init(sport: .football)), cricket = WidgetBoard(d, now: now, choice: .init(sport: .cricket)), f1 = WidgetBoard(d, now: now, choice: .init(sport: .formula1))
        #expect(football.on.map(\.id) == ["rm"] && football.next.map(\.id) == ["rm-next"] && football.session == nil && football.latest?.id == "rm-old")
        #expect(cricket.on.map(\.id) == ["on"] && cricket.next.map(\.id) == ["next", "later"] && cricket.session == nil)
        #expect(f1.on.isEmpty && f1.next.map(\.id) == ["f1-1"] && f1.lead?.id == "f1-1" && f1.latest == nil && f1.matches(3).count == 1)
    }
    @Test func onlyTheChosenTeamsEvenWhenKeptOffOverview() {
        let d = busyWithFootball()
        // The Premier League starts off Overview, so it is nowhere until a widget asks for it.
        #expect(!WidgetBoard(d, now: now).next.contains { $0.id == "pl" })
        let league = WidgetBoard(d, now: now, choice: .init(only: ["football/PL"]))
        #expect(league.next.map(\.id) == ["pl"] && league.on.isEmpty && !league.hasNoFollows)
        #expect(WidgetBoard(d, now: now, choice: .init(only: ["cricket/india"])).on.map(\.id) == ["on"])
        let gone = WidgetBoard(d, now: now, choice: .init(only: ["football/57"]))
        #expect(gone.isEmpty && gone.hasNoFollows)
        #expect(WidgetBoard.nextReading(d, from: now, choice: .init(only: ["football/PL"])) == now + 3600 && WidgetBoard.moments(d, from: now, choice: .init(only: ["football/PL"])).contains(now + 4 * 3600))
    }
    @Test func severalLiveComeInTheChosenOrder() {
        let d = busyWithFootball()
        func order(_ order: WidgetChoice.Order) -> [String] { WidgetBoard(d, now: now, choice: .init(order: order)).on.map(\.id) }
        // India are followed first. Madrid are in the last minutes, and kicked off after India began.
        #expect(order(.mine) == ["on", "rm"] && order(.closest) == ["rm", "on"] && order(.latest) == ["rm", "on"])
    }
    @Test func progressComparesSports() {
        var chase = match("c", start: now - 5 * 3600, runs: 250)
        #expect(abs(BoardItem.cricket(chase).progress(now) - 0.2) < 0.001) // 20 of 50 overs of the first innings
        chase.innings.append(.init(teamIndex: 1, runs: 240, wickets: 3, overs: 30))
        #expect(BoardItem.cricket(chase).progress(now) > 0.95) // 11 to win
        var game = FootballScore(match: football(.live, score: 1)); game.clock = "90+3'"
        #expect(BoardItem.football(game).progress(now) > 0.9)
        game.clock = "Half-time"
        #expect(BoardItem.football(game).progress(now) == 0.5)
    }
    @Test func tableKeepsTheFollowedTeamInView() throws {
        let d = busyWithFootball()
        #expect(WidgetBoard(d, now: now).table == nil)
        let table = try #require(WidgetBoard(d, now: now, choice: .init(sport: .football, idle: .table)).table)
        #expect(table.title == "La Liga" && table.rows.count == 20)
        let top = table.top(5)
        #expect(top.count == 5 && top.contains { $0.isMine && $0.position == 12 })
        #expect(table.top(15).map(\.position) == Array(1...15))
        #expect(WidgetBoard(d, now: now, choice: .init(only: ["cricket/india"], idle: .table)).table == nil)
    }

    // MARK: My team, Countdown

    private func following(_ ids: [String], _ data: AppData) -> AppData { var d = data; d.follows = ids.map { Follow(id: $0) }; return d }

    @Test func myTeamKnowsItsFormStarsAndTournament() throws {
        var d = following(["cricket/india", "f1"], busy())
        d.seriesMatches["s"]!.value[0].status = "India won by 5 wickets"
        d.rankings = Cached([.t20: RankTable(rows: [RankRow(place: 1, team: "England", matches: 9, points: 9, rating: 269), RankRow(place: 2, team: "India", matches: 9, points: 9, rating: 267)], date: "")], at: now)
        let facts = try #require(TeamFacts(d, id: nil, now: now))
        #expect(facts.entry.id == "cricket/india")
        #expect(facts.form == [.win])
        #expect(facts.stars.map(\.star) == [.gold, .champagne])
        #expect(facts.places == [.init(name: "T20", place: 2)])
        #expect(facts.tournament?.name == "Asia Cup")
        #expect(facts.next.first?.id == "next")
        #expect(TeamFacts(d, id: "football/86", now: now) == nil) // no longer followed
    }
    @Test func myTeamCanBeKeptOffOverview() throws {
        var d = following(["cricket/india"], busy()); d.follows[0].overview = false
        #expect(try #require(TeamFacts(d, id: "cricket/india", now: now)).next.isEmpty == false)
    }
    @Test func countdownWaitsForTheRaceNotPractice() {
        var d = following(["f1"], AppData())
        func session(_ id: Int, _ name: String, _ event: String, hours: Double) -> F1Session { F1Session(id: id, meeting: id, meetingName: event, circuit: "Sakhir", country: "Bahrain", name: name, start: now + hours * 3600, end: now + hours * 3600 + 7200, cancelled: false) }
        d.f1Sessions = Cached([session(1, "Day 1", "Pre-Season Testing", hours: 5), session(2, "Practice 1", "Bahrain Grand Prix", hours: 50), session(3, "Race", "Bahrain Grand Prix", hours: 100)], at: now)
        let board = CountdownBoard(d, now: now)
        #expect(board.item?.id == "f1-3")
        #expect(board.days == 4 && board.hours == 4)
    }
    @Test func countdownToATournament() {
        let d = following(["cricket/india"], busy()), board = CountdownBoard(d, now: now, goal: .tournament)
        #expect(board.tournament?.name == "Asia Cup" && board.country?.id == "cricket/india" && board.item == nil)
        #expect(board.days == 184)
        // A club has no tournament, so its next match stands in.
        #expect(CountdownBoard(following(["football/86"], busyWithFootball()), now: now, goal: .tournament).tournament == nil)
        #expect(CountdownBoard(AppData(), now: now).target == nil || CountdownBoard(following([], AppData()), now: now).target == nil)
    }
    @Test func countdownRedrawsOnTheHour() {
        let board = CountdownBoard(following(["cricket/india"], data([match("next", start: now + 90_000)])), now: now), moments = CountdownBoard.moments(board)
        #expect(board.days == 1 && board.hours == 1)
        #expect(moments.count <= 32 && moments == moments.sorted())
        for moment in moments.dropFirst() { #expect(moment > now && moment <= now + 86400) }
    }
    /// At rest on the desktop a widget is a picture, so the last hour is told in minutes instead of a running clock.
    @Test func countdownTellsTheLastHourInMinutes() {
        let d = following(["cricket/india"], data([match("next", start: now + 5400)]))
        #expect(CountdownBoard(d, now: now).hours == 1)
        #expect(CountdownBoard.moments(CountdownBoard(d, now: now)).contains(now + 5400 - 600))
        #expect(CountdownBoard(d, now: now + 5400 - 600).minutes == 10)
        #expect(CountdownBoard(d, now: now + 5400 - 5).minutes == 1)
    }
}

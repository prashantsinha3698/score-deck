import Foundation
import Testing
@testable import ScoreDeckCore

func fixture(_ name: String) throws -> Data {
    try Data(contentsOf: #require(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures")))
}
func time(_ text: String) -> Date { Dates.iso(text)! }

@Suite struct CricketParsing {
    @Test func liveIndiaMatch() throws {
        let reply = try CricketProvider.parseMatch(fixture("cric_match_info"))
        let match = reply.value
        #expect(match.title == "2nd ODI")
        #expect(match.format == .odi) // matchType is absent in this response
        #expect(match.teams.contains { $0.name == "India" } && !match.isWomen)
        #expect(match.batting?.score == "264/2" && match.batting?.oversText == "33.3" && match.batting?.teamIndex == 0)
        #expect(match.inProgress(time("2026-12-16T11:00:00Z")))
        #expect(!match.inProgress(time("2026-12-18T11:00:00Z")))
        #expect(reply.limit == 100)
    }
    @Test func seriesListing() throws {
        let matches = try CricketProvider.parseSeriesMatches(fixture("cric_sl")).value
        #expect(matches.count == 6)
        #expect(matches.map(\.start) == matches.map(\.start).sorted())
        #expect(matches[0].ended && matches[0].innings.isEmpty)
    }
    @Test func inningsNamingBothTeams() throws {
        let matches = try CricketProvider.parseSeriesMatches(wrap("cric_current")).value
        let bhutan = try #require(matches.first { $0.name.hasPrefix("Bhutan vs Bahrain") })
        #expect(bhutan.innings.map { bhutan.teams[$0.teamIndex].name } == ["Bahrain", "Bhutan"])
        let kerala = try #require(matches.first { $0.name.hasPrefix("Uttar Pradesh vs Kerala") })
        #expect(kerala.innings.map { kerala.teams[$0.teamIndex].name } == ["Uttar Pradesh", "Kerala"])
    }
    /// The current-matches reply holds the same match objects in a plain array.
    private func wrap(_ name: String) throws -> Data {
        var json = try JSONSerialization.jsonObject(with: fixture(name)) as! [String: Any]
        json["data"] = ["matchList": json["data"]!]
        return try JSONSerialization.data(withJSONObject: json)
    }
    @Test func seriesFilterAndDates() throws {
        let series = try CricketProvider.parseSeries(fixture("cric_series_india")).value
        let kept = series.filter { CricketProvider.isSenior($0.name, team: "India") }.map(\.name)
        #expect(kept.contains("Sri Lanka tour of India, 2026") && kept.contains("India Women tour of South Africa, 2026") && kept.contains("Australia tour of India, 2027"))
        #expect(!kept.contains { $0.contains("U19") || $0.contains(" A ") || $0.contains("Softball") || $0.contains("Premier League") })
        let lanka = try #require(series.first { $0.name.hasPrefix("Sri Lanka tour") })
        #expect(lanka.start == time("2026-12-13T00:00:00Z") && lanka.end == time("2026-12-28T00:00:00Z"))
    }
    @Test func tournamentFilter() {
        #expect(CricketProvider.isMajorTournament("ICC Men's Cricket World Cup 2027"))
        #expect(!CricketProvider.isMajorTournament("ICC Under 19 Women's T20 World Cup 2027"))
    }
    @Test func iplUsesSeasonThatHasMatches() throws {
        var data = AppData()
        let now = time("2026-12-16T11:00:00Z")
        data.cricketSearches["Indian Premier League"] = Cached(try CricketProvider.parseSeries(fixture("cric_series_ipl")).value, at: now)
        #expect(data.season(try #require(Catalogue.entry("cricket/ipl")), now)?.name == "Indian Premier League 2026")
    }
    @Test func iplTable() throws {
        let rows = try CricketProvider.parseTable(fixture("cric_points_ipl")).value
        #expect(rows.count == 10)
        #expect(rows.map(\.points) == rows.map(\.points).sorted(by: >))
    }
    @Test func failures() throws {
        #expect(throws: FetchError.notFound) { try CricketProvider.parseMatch(fixture("cric_scorecard")) }
        #expect(throws: FetchError.unauthorized) { try CricketProvider.parseMatch(Data(#"{"status":"failure","reason":"Invalid API Key"}"#.utf8)) }
        #expect(throws: FetchError.badData) { try CricketProvider.parseMatch(Data("<html>".utf8)) }
        #expect(try CricketProvider.parseSeriesMatches(Data(#"{"status":"success","data":{}}"#.utf8)).value.isEmpty)
    }
}

@Suite struct FootballParsing {
    @Test func realMadridFixtures() throws {
        let matches = try FootballDataProvider.parseMatches(fixture("fd_rm"))
        #expect(matches.count == 46 && matches.allSatisfy { Catalogue.club($0.home)?.name == "Real Madrid" || Catalogue.club($0.away)?.name == "Real Madrid" })
        let next = try #require(matches.first { $0.phase == .scheduled })
        #expect(next.home.name == "Deportivo" && next.timeConfirmed && next.homeScore == nil)
        #expect(matches.last?.timeConfirmed == false) // midnight placeholder
        #expect(Set(matches.map(\.competition)) == ["La Liga", "Champions League"])
    }
    @Test func tables() throws {
        let liga = try FootballDataProvider.parseTable(fixture("fd_pd_table"))
        #expect(liga.count == 20 && liga[1].team.key == "fd-86")
        #expect(try FootballDataProvider.parseTable(fixture("fd_cl_table")).count == 36)
    }
    @Test func cupsOnly() throws {
        let next = try SportsDBProvider.parse(fixture("tsdb_next"))
        #expect(next.count == 1 && next[0].competition == "Copa del Rey" && next[0].kickoff == time("2026-12-17T20:00:00Z"))
        #expect(try SportsDBProvider.parse(fixture("tsdb_last")).isEmpty) // a league match
        #expect(try SportsDBProvider.parse(Data(#"{"events":null}"#.utf8)).isEmpty)
    }
    @Test func pitch() throws {
        #expect(try PitchProvider.parseRefs(fixture("pitch_ucl")).count == 144)
        let finished = try PitchProvider.parseLive(fixture("pitch_live"))
        #expect(finished.status == "finished" && !finished.live && finished.homeScore == 5)
        // Hand-written from PitchAPI's published schema: no match was in play when fixtures were captured.
        let live = try PitchProvider.parseLive(Data(#"{"data":{"match_id":"m","status":"started","live":true,"clock":{"period":"2H","minute":67,"added":0,"display":"67'","elapsed_seconds":4020},"score_home":1,"score_away":0,"home_team":{"id":"h","name":"Real Madrid"},"away_team":{"id":"a","name":"X"},"events":[{"type":"goal","minute":45,"added":2,"team_id":"h","player":{"name":"P"}}],"stats":[],"fetched_at":"2026-12-20T21:00:00Z","age_seconds":4,"stale":false}}"#.utf8))
        #expect(live.clock == "67'" && live.events[0].isHome && live.events[0].clock == "45+2'" && live.snapshotAt != nil)
    }
}

@Suite struct FormulaOneParsing {
    @Test func calendar() throws {
        let sessions = try OpenF1Provider.parse(sessions: fixture("of1_sessions27"), meetings: fixture("of1_meetings27"))
        let weekends = OpenF1Provider.weekends(sessions)
        #expect(weekends[0].isTesting)
        let first = try #require(weekends.first { !$0.isTesting })
        #expect(first.name == "Bahrain Grand Prix" && first.sessions.map(\.name) == ["Practice 1", "Sprint Qualifying", "Sprint", "Qualifying", "Race"])
    }
    @Test func standingsAndResult() throws {
        let drivers = try #require(try JolpicaProvider.parseStandings(fixture("f1_drivers")))
        #expect(drivers.season == "2026" && drivers.rows[0].name == "Aleler Kive Adiketego" && drivers.rows[0].detail == "Mercedes")
        #expect(try JolpicaProvider.parseStandings(fixture("f1_constructors"))?.rows.count == 11)
        #expect(try JolpicaProvider.parseStandings(fixture("f1_drivers_empty")) == nil)
        let race = try #require(try JolpicaProvider.parseRace(fixture("f1_results")))
        #expect(race.name == "Abu Dhabi Grand Prix" && race.rows[0].driver == "Malo Vamomekut" && race.rows.last?.position == "–")
    }
}

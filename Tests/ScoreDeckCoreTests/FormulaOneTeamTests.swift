import Foundation
import Testing
@testable import ScoreDeckCore

@Suite struct FormulaOneTeamTests {
    private let now = time("2026-12-10T10:00:00Z")
    private func row(_ driver: String, _ team: String, _ position: String = "1") -> F1RaceResult.Row { .init(id: driver.lowercased(), position: position, driver: "Test \(driver)", team: team, outcome: "", points: "0") }
    private func standing(_ driver: String, _ team: String, _ position: Int = 1) -> F1Standing { F1Standing(id: driver.lowercased(), position: position, name: "Test \(driver)", detail: team, points: "10", wins: "0") }
    private func driver(_ name: String, _ team: String, _ number: Int) -> F1Driver { F1Driver(number: number, acronym: "", name: "Test \(name)", surname: name, team: team, colour: "") }
    private func data(_ follows: [Follow]) -> AppData {
        var data = AppData()
        data.follows = follows
        let race = F1RaceResult(name: "Abu Dhabi Grand Prix", circuit: "Yas Marina", date: time("2026-12-06T00:00:00Z"), rows: [row("Alder", "Ferrari"), row("Birch", "Red Bull"), row("Cedar", "Racing Bulls"), row("Doyle", "Ferrari")])
        let drivers = [standing("Alder", "Ferrari"), standing("Birch", "Red Bull", 2)], teams = ["Mercedes", "Ferrari", "Red Bull"].enumerated().map { F1Standing(id: $1, position: $0 + 1, name: $1, detail: "", points: "\(100 - $0)", wins: "0") }
        data.f1Season = Cached(.init(drivers: F1Standings(season: "2026", round: "24", rows: drivers), constructors: F1Standings(season: "2026", round: "24", rows: teams), lastRace: race), at: now)
        data.f1Drivers = Cached([driver("Alder", "Ferrari", 1), driver("Elmer", "Ferrari", 2), driver("Cedar", "Racing Bulls", 3)], at: now)
        return data
    }

    @Test func everySourcesNames() {
        // Jolpica's, then OpenF1's.
        let names: [(String, F1Team)] = [("RB F1 Team", .racingbulls), ("Red Bull", .redbullracing), ("Alpine F1 Team", .alpine), ("Haas F1 Team", .haasf1team), ("Cadillac F1 Team", .cadillac), ("Aston Martin", .astonmartin), ("McLaren", .mclaren),
                                         ("Racing Bulls", .racingbulls), ("Red Bull Racing", .redbullracing), ("Audi", .audi), ("Mercedes", .mercedes), ("Williams", .williams), ("Ferrari", .ferrari)]
        for (name, team) in names { #expect(F1Team(name) == team, "\(name)") }
        #expect(F1Team("Kick Sauber") == nil)
        for team in F1Team.allCases { #expect(F1Team(team.name) == team && Catalogue.entry(team.id).flatMap(F1Team.init) == team) }
        #expect(Catalogue.racingTeams.count == 11 && Set(Catalogue.racingTeams.map(\.id)).count == 11 && F1Team.redbullracing.id == "f1/red-bull" && F1Team(Catalogue.formula1) == nil)
    }
    @Test func searching() {
        #expect(Catalogue.search("Ferrari").map(\.id) == ["f1/ferrari"])
        #expect(Catalogue.search("red bull", sport: .formula1).map(\.id) == ["f1/red-bull"])
        let all = Catalogue.search("formula", sport: .formula1)
        #expect(all.first?.id == "f1" && all.count == 12)
    }
    @Test func aTeamBringsTheRaces() throws {
        let session = F1Session(id: 7, meeting: 1, meetingName: "Bahrain Grand Prix", circuit: "Sakhir", country: "Bahrain", name: "Race", start: now + 900, end: now + 8100, cancelled: false)
        for ids in [["f1/ferrari"], ["f1", "f1/ferrari"]] {
            var data = data(ids.map { Follow(id: $0) }); data.f1Sessions = Cached([session], at: now)
            let board = Board(data, now: now)
            #expect(data.follows(.formula1) && board.nextSession?.id == 7 && board.upcoming(5).count == 1 && board.reminders(lead: 900).count == 1)
            #expect(data.covering(match: "f1-7", now).map(\.id) == ids)
            #expect(board.matches(of: try #require(Catalogue.entry("f1/ferrari"))).count == 1)
        }
        // Reminders come when either follow wants them.
        var quiet = data([Follow(id: "f1", reminders: false), Follow(id: "f1/ferrari")]); quiet.f1Sessions = Cached([session], at: now)
        #expect(Board(quiet, now: now).reminders(lead: 900).count == 1)
        #expect(Follow(try #require(Catalogue.entry("f1/ferrari"))).notch)
    }
    @Test func whoDrives() {
        var data = data([])
        #expect(data.crew(.ferrari, now) == ["Test Alder", "Test Doyle"]) // Elmer only drove in practice
        // In the new year the last race is old news.
        #expect(data.crew(.ferrari, time("2027-02-20T10:00:00Z")) == ["Test Alder", "Test Elmer"])
        #expect(data.crew(.redbullracing, time("2027-02-20T10:00:00Z")) == ["Test Birch"])
        data.f1Season = nil; data.f1Drivers = nil
        #expect(data.crew(.ferrari, now).isEmpty)
    }
    @Test func whoIsNewsAtTheNotch() {
        #expect(data([Follow(id: "f1")]).driversAtNotch(favourite: "", now).isEmpty)
        #expect(data([Follow(id: "f1")]).driversAtNotch(favourite: "Birch", now) == ["Birch"])
        #expect(data([Follow(id: "f1/ferrari")]).driversAtNotch(favourite: "Alder", now) == ["Alder", "Doyle"])
        #expect(data([Follow(id: "f1/ferrari", notch: false), Follow(id: "f1/racing-bulls")]).driversAtNotch(favourite: "", now) == ["Cedar"])
    }
    @Test func bothDriversAtTheNotch() {
        let session = F1Session(id: 7, meeting: 1, meetingName: "Abu Dhabi Grand Prix", circuit: "", country: "", name: "Race", start: now, end: now + 7200, cancelled: false)
        func follow(_ orders: [(Int, String)], over: Bool = false) -> [Moment] {
            var watch = F1Watch()
            return orders.enumerated().flatMap { index, item in
                watch.read(F1Card(session: session, state: over && index == orders.count - 1 ? .over : .playing, lap: item.0, order: item.1.split(separator: " ").map { "Test \($0)" }), at: now + Double(index) * 15, drivers: ["Doyle", "Alder"])
            }
        }
        let swap = follow([(10, "Fir Gorse Alder Doyle"), (11, "Fir Gorse Doyle Alder"), (11, "Fir Gorse Doyle Alder")])
        #expect(swap.map(\.detail) == ["Doyle moves up to third", "Alder drops to fourth"] && Set(swap.map(\.key)).count == 2)
        // One stays where it was.
        #expect(follow([(10, "Fir Gorse Alder Hazel Doyle"), (11, "Fir Gorse Alder Doyle Hazel"), (11, "Fir Gorse Alder Doyle Hazel")]).map(\.detail) == ["Doyle moves up to fourth"])
        let win = follow([(57, "Alder Fir Gorse Doyle"), (58, "Alder Fir Gorse Doyle")], over: true)
        #expect(win.map(\.cheers) == [true] && win[0].score == "Fir 2nd · Gorse 3rd")
        let far = follow([(57, "Fir Gorse Hazel Alder Doyle"), (58, "Fir Gorse Hazel Alder Doyle")], over: true)
        #expect(far.map(\.cheers) == [false] && far[0].score == "Alder 4th · Doyle 5th")
        #expect(follow([(57, "Fir Gorse Doyle Alder"), (58, "Fir Gorse Doyle Alder")], over: true)[0].score == "Gorse 2nd · Doyle 3rd")
    }
    @Test func theLastRaceKnowsTheTeam() {
        let base = data([]).f1Season!.value
        var season = base
        season.drivers.rows.append(standing("Cedar", "Red Bull", 9)) // stood in there for one race
        #expect(JolpicaProvider.placed(season).drivers.rows.map(\.detail) == ["Ferrari", "Red Bull", "Racing Bulls"])
        season.lastRace = nil
        #expect(JolpicaProvider.placed(season).drivers.rows.last?.detail == "Red Bull")
    }
    @Test func widgetTables() {
        func table(_ ids: String...) -> WidgetTable? { WidgetBoard(data(ids.map { Follow(id: $0) }), now: now, choice: .init(idle: .table)).table }
        #expect(table("f1/ferrari")?.title == "2026 teams" && table("f1/ferrari")?.rows.map(\.isMine) == [false, true, false])
        #expect(table("f1", "f1/red-bull")?.title == "2026 drivers" && table("f1", "f1/red-bull")?.rows.map(\.isMine) == [false, true])
        #expect(table("f1")?.rows.contains(where: \.isMine) == false)
    }
    @Test func headlines() {
        func story(_ title: String, _ sport: Sport = .formula1) -> Story { Story(title: title, link: URL(string: "https://www.theguardian.com/\(title.count)")!, published: now - 3600, source: .guardian, sport: sport, kind: .news, about: sport == .formula1 ? ["f1"] : []) }
        var data = data([Follow(id: "f1/ferrari"), Follow(id: "f1/racing-bulls")])
        data.news = ["a": Cached([story("Ferrari find pace at last"), story("Doyle’s engine gives up again"), story("Red Bull name a new boss"), story("Racing Bulls bring a new floor"), story("Doyle scores a hundred", .cricket)], at: now)]
        let about = Dictionary(uniqueKeysWithValues: data.stories(now).map { ($0.title, $0.about) })
        #expect(about["Ferrari find pace at last"] == ["f1", "f1/ferrari"] && about["Red Bull name a new boss"] == ["f1"] && about["Racing Bulls bring a new floor"] == ["f1", "f1/racing-bulls"] && about["Doyle scores a hundred"] == [])
        #expect(about["Doyle’s engine gives up again"] == ["f1", "f1/ferrari"])
        #expect(data.stories(now).first { $0.title.hasPrefix("Ferrari") }.flatMap(data.face)?.id == "f1/ferrari")
        // One pair of lists, however many teams.
        #expect(NewsFeed.wanted([Catalogue.formula1] + Catalogue.racingTeams, espn: true).count == 2)
    }
}

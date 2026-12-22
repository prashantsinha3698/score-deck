import Foundation
import Testing
@testable import ScoreDeckCore

/// Sessions from the Abu Dhabi weekend of 4 to 6 December 2026. The laps in between are made up, because no race could be recorded live.
@Suite struct FormulaOneTests {
    private func session(_ name: String = "Race", start: String = "2026-12-06T13:00:00Z", meeting: String = "Abu Dhabi Grand Prix") -> F1Session {
        F1Session(id: 7, meeting: 1, meetingName: meeting, circuit: "Yas Marina Circuit", country: "United Arab Emirates", name: name, start: time(start), end: time(start) + 7200, cancelled: false)
    }
    private let lights = time("2026-12-06T13:03:00Z")
    private func card(_ lap: Int, _ order: String, state: MatchState = .playing, session name: String = "Race") -> F1Card {
        F1Card(session: session(name), state: state, lap: lap, order: order.split(separator: " ").map { ["NOR": "Luneb Nidora", "VER": "Malo Vamomekut", "HAM": "Limid Hagodopu", "PIA": "Oniri Pudefep", "ANT": "Kive Adiketego"][$0]! })
    }
    /// Reads a list of cards 15 seconds apart.
    private func follow(_ cards: [F1Card], drivers: [String] = [], laps: Int? = nil, every gap: TimeInterval = 15) -> [Moment] {
        var watch = F1Watch()
        return cards.enumerated().flatMap { watch.read($1, at: lights + Double($0) * gap, drivers: drivers, laps: laps) }
    }

    @Test func readsTheRightSession() throws {
        let board = try JSON(fixture("espn_f1"))
        let race = try ESPNProvider.formulaOne(board, session())
        #expect(race.state == .over && race.lap == 58 && race.order.count == 22 && race.order.prefix(3) == ["Malo Vamomekut", "Oniri Pudefep", "Kive Adiketego"])
        #expect(try ESPNProvider.formulaOne(board, session("Qualifying", start: "2026-12-05T14:00:00Z")).order.first == "Inenu Hopeto")
        #expect(throws: FetchError.notFound) { try ESPNProvider.formulaOne(board, session("Sprint", start: "2026-12-05T10:00:00Z")) }
        #expect(throws: FetchError.notFound) { try ESPNProvider.formulaOne(board, session(start: "2027-03-14T15:00:00Z")) } // last year's race
    }
    @Test func theRaceStartsOnItsFirstLap() {
        let all = follow([card(0, "VER NOR", state: .before), card(0, "VER NOR"), card(1, "VER NOR"), card(2, "VER NOR")])
        #expect(all.map(\.kind) == [.lightsOut] && all[0].title == "Lights out!" && all[0].detail == "The race has started" && all[0].score == "Abu Dhabi Grand Prix" && all[0].sport == .formula1)
    }
    @Test func qualifyingStartsWithoutLaps() {
        let all = follow([card(0, "VER NOR", state: .before, session: "Qualifying"), card(0, "VER NOR", session: "Qualifying"), card(3, "NOR VER", session: "Qualifying"), card(3, "NOR VER", session: "Qualifying"), card(9, "NOR VER PIA", state: .over, session: "Qualifying")])
        #expect(all.map(\.kind) == [.lightsOut, .pole]) // the fastest time changes hands too often to show
        #expect(all[0].title == "Green light!" && all[0].detail == "Qualifying has started" && all[0].key == "f1-7-start")
        #expect(all[1].title == "Pole!" && all[1].detail == "Nidora takes pole position" && all[1].score == "Vamomekut 2nd · Pudefep 3rd")
    }
    @Test func aNewLeaderMustStayAhead() {
        let all = follow([card(10, "VER NOR PIA"), card(11, "NOR VER PIA"), card(12, "NOR VER PIA"), card(13, "NOR VER PIA")])
        #expect(all.map(\.kind) == [.newLeader] && all[0].detail == "Nidora takes the lead" && all[0].score == "Vamomekut is second · Lap 12")
        // A pit stop that is over by the next reading.
        #expect(follow([card(10, "VER NOR PIA"), card(11, "NOR VER PIA"), card(11, "VER NOR PIA"), card(12, "VER NOR PIA")]).isEmpty)
    }
    @Test func followsYourDriver() {
        let all = follow([card(10, "VER NOR PIA HAM"), card(11, "VER NOR HAM PIA"), card(11, "VER NOR HAM PIA"), card(12, "VER NOR PIA HAM"), card(12, "VER NOR PIA HAM")], drivers: ["Hagodopu"])
        #expect(all.map(\.title) == ["Up to 3rd", "Down to 4th"] && all.map(\.detail) == ["Hagodopu moves up to third", "Hagodopu drops to fourth"] && all.map(\.succeeded) == [true, false] && all[0].figure == "3")
        #expect(follow([card(10, "VER NOR HAM"), card(11, "VER HAM NOR"), card(11, "VER HAM NOR")]).isEmpty)
        // Taking the lead has a card of its own.
        #expect(follow([card(10, "VER HAM"), card(11, "HAM VER"), card(11, "HAM VER")], drivers: ["Hagodopu"]).map(\.kind) == [.newLeader])
        #expect(follow([card(10, "HAM VER"), card(11, "VER HAM"), card(11, "VER HAM")], drivers: ["Hagodopu"]).map(\.kind) == [.newLeader])
    }
    @Test func theLastLapsAndTheWinner() {
        let all = follow([card(52, "VER NOR PIA"), card(53, "VER NOR PIA"), card(54, "VER NOR PIA"), card(58, "VER NOR PIA"), card(58, "VER NOR PIA", state: .over)], drivers: ["Vamomekut"], laps: 58)
        #expect(all.map(\.kind) == [.lastLaps, .chequered])
        #expect(all[0].title == "5 laps to go" && all[0].detail == "Vamomekut leads, Nidora is second")
        #expect(all[1].title == "Winner!" && all[1].detail == "Vamomekut wins the Abu Dhabi Grand Prix" && all[1].score == "Nidora 2nd · Pudefep 3rd" && all[1].cheers)
        #expect(follow([card(52, "VER NOR"), card(57, "VER NOR")], laps: 58).map(\.title) == ["Last lap"]) // some laps were missed
        #expect(follow([card(52, "VER NOR"), card(57, "VER NOR")]).isEmpty) // the length is not known
        #expect(follow([card(18, "VER NOR PIA", session: "Sprint"), card(19, "VER NOR PIA", state: .over, session: "Sprint")]).map(\.detail) == ["Vamomekut wins the sprint"])
    }
    /// What happened while the app was closed, asleep or cut off is old news.
    @Test func gapsStayQuiet() {
        #expect(follow([card(10, "VER NOR"), card(40, "NOR VER"), card(58, "NOR VER", state: .over)], every: 120).isEmpty)
        #expect(follow([card(58, "VER NOR", state: .over)]).isEmpty)
    }
    @Test func raceLengthsComeFromTheLastTwoYears() throws {
        let laps = try JolpicaProvider.laps([JolpicaProvider.parseRaces(fixture("f1_winners2026")), JolpicaProvider.parseRaces(fixture("f1_winners2025"))])
        #expect(laps["Abu Dhabi Grand Prix"] == 58)
        #expect(laps["Canadian Grand Prix"] == 70) // 2026 was cut short at 68
        #expect(laps["Spanish Grand Prix"] == 57) // moved from Barcelona to Madrid
    }
    @Test func theTitleRace() {
        func table(_ round: String, _ rows: (String, String)...) -> F1Standings { F1Standings(season: "2026", round: round, rows: rows.enumerated().map { F1Standing(id: $1.0, position: $0 + 1, name: $1.0, detail: "", points: $1.1, wins: "0") }) }
        let old = table("5", ("Malo Vamomekut", "100"), ("Luneb Nidora", "98"))
        let moment = Moment.titleRace(old, table("6", ("Luneb Nidora", "123"), ("Malo Vamomekut", "112.5")), match: "f1-7")
        #expect(moment?.detail == "Nidora leads the championship" && moment?.score == "10.5 points ahead of Vamomekut" && moment?.kind == .titleRace)
        #expect(Moment.titleRace(old, table("6", ("Luneb Nidora", "113"), ("Malo Vamomekut", "112")), match: "m")?.score == "1 point ahead of Vamomekut")
        #expect(Moment.titleRace(old, table("6", ("Luneb Nidora", "113"), ("Malo Vamomekut", "113")), match: "m")?.score == "Level on points with Vamomekut")
        #expect(Moment.titleRace(old, table("6", ("Malo Vamomekut", "125"), ("Luneb Nidora", "116")), match: "m") == nil)
        #expect(Moment.titleRace(old, table("5", ("Luneb Nidora", "123"), ("Malo Vamomekut", "112")), match: "m") == nil)
    }

    private func board(_ before: TimeInterval, _ name: String = "Race") -> Board {
        var data = AppData(); data.f1Sessions = Cached([session(name)], at: lights)
        return Board(data, now: session().start - before)
    }
    @Test func remindsAndCountsDown() throws {
        var quiet = board(900).data
        quiet.follows = [Follow(id: "f1", reminders: false)]
        #expect(Board(quiet, now: board(900).now).reminders(lead: 900).isEmpty && board(900, "Practice 1").reminders(lead: 900).isEmpty)
        let reminder = try #require(board(900).reminders(lead: 900).first)
        #expect(reminder.title == "Starts in 15 min" && reminder.detail == "Abu Dhabi Grand Prix" && reminder.score == "Race · 6:30 PM" && reminder.sport == .formula1)
        // The published time is when the cars set off on the formation lap, so the lights still get their own card.
        #expect(try #require(board(12).countdowns(soon: 16).first).key == "f1-7-formation")
        #expect(try #require(board(12, "Qualifying").countdowns(soon: 16).first).key == "f1-7-start")
        #expect(board(12).fixtures.isEmpty) // the calendar button is for matches
    }
    @Test func readsPositionsOnlyWhenItMatters() {
        func jobs(_ before: TimeInterval, _ name: String = "Race", espn: Bool = true, read: F1Card? = nil) -> [Job] {
            var data = board(before, name).data; let now = session().start - before
            data.f1Live = read.map { Cached($0, at: now - 60) }
            return RefreshRules.due(data, now: now, espn: espn).filter { [.f1Live, .f1Laps].contains($0) }
        }
        #expect(jobs(3600) == [.f1Laps] && jobs(-600) == [.f1Live, .f1Laps])
        #expect(jobs(-600, "Practice 1").isEmpty && jobs(-600, espn: false).isEmpty)
        #expect(jobs(-600, "Qualifying") == [.f1Live])
        #expect(jobs(-8000) == [.f1Live, .f1Laps]) // a red flag can make it run late
        #expect(jobs(-8000, read: card(58, "VER NOR", state: .over)) == [.f1Laps])
        #expect(jobs(-7200 - 4 * 3600).contains(.f1Live) == false)
    }
    @Test func cardsFit() {
        for name in ["Australian", "Saudi Arabian", "United States"] {
            let card = F1Card(session: session(meeting: "\(name) Grand Prix"), state: .playing, lap: 50, order: ["Aleler Kive Adiketego", "Malo Vamomekut", "Nuka Hábasoved"])
            var over = card; over.state = .over
            #expect(follow([card, over])[0].lines.allSatisfy { $0.count <= 44 })
        }
        #expect(Moment.headline("5 laps to go") == "5 laps\nto go" && Moment.headline("Winner!") == "Winner!" && Moment.headline("Down to 11th") == "Down\nto 11th")
    }
}

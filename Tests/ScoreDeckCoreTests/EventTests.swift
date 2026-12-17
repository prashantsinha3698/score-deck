import Foundation
import Testing
@testable import ScoreDeckCore

/// Everything beyond boundaries, wickets and goals.
@Suite struct EventTests {
    // MARK: Football, from Atlético Madrid v Real Madrid on 12 March 2025, which went to penalties

    /// The match as the feed had it after some of its events, announcements and kicks.
    private func night(events: Int = .max, spoken: Int = .max, kicks: Int = .max, state: String? = nil) throws -> FootballCard {
        var root = try #require(JSONSerialization.jsonObject(with: fixture("espn_soccer_shootout")) as? [String: Any])
        root["keyEvents"] = Array((root["keyEvents"] as! [Any]).prefix(events))
        root["commentary"] = Array((root["commentary"] as! [Any]).prefix(spoken))
        var left = kicks
        // Kicks alternate, so take them in order of their ids.
        let teams = root["shootout"] as! [[String: Any]]
        let order = teams.flatMap { $0["shots"] as! [[String: Any]] }.sorted { ($0["shotNumber"] as! Int, "\($0["id"]!)") < ($1["shotNumber"] as! Int, "\($1["id"]!)") }
        left = min(left, order.count)
        let taken = Set(order.prefix(left).map { "\($0["id"]!)" })
        root["shootout"] = teams.map { team in var team = team; team["shots"] = (team["shots"] as! [[String: Any]]).filter { taken.contains("\($0["id"]!)") }; return team }
        var card = try ESPNProvider.football(JSON(JSONSerialization.data(withJSONObject: root)))
        card.state = state == "over" ? .over : .playing
        return card
    }
    private func replay() throws -> [Moment] {
        let count = (try JSONSerialization.jsonObject(with: fixture("espn_soccer_shootout")) as! [String: Any])["keyEvents"] as! [Any]
        return try (0..<count.count).flatMap { Moment.all(try night(events: $0, spoken: 0, kicks: 0), try night(events: $0 + 1, spoken: 0, kicks: 0), match: "m") }
    }

    @Test func aWholeMatchInOrder() throws {
        let kinds = try replay().map(\.kind)
        #expect(kinds.filter { ![.yellow, .substitution].contains($0) } == [.start, .pause, .resume, .penaltyMissed, .extraTime, .pause, .resume, .shootOut])
        #expect(kinds.count { $0 == .yellow } == 8)
        #expect(kinds.count { $0 == .substitution } == 11)
    }
    @Test func bookingsAndChangesNameThePlayers() throws {
        let all = try replay()
        let yellow = try #require(all.first { $0.kind == .yellow })
        #expect(yellow.detail == "Améfiruv Tólunisob (14) is booked" && yellow.score == "Real Madrid · 39'")
        let sub = try #require(all.first { $0.detail.hasPrefix("On: Bidani Dóga") })
        #expect(sub.detail == "On: Bidani Dóga (21)" && sub.score == "Off: Rabilup (11) · Real Madrid 79'")
        #expect(all.contains { $0.kind == .substitution && $0.score.contains("Famufeg Mepid (23), injured") })
    }
    @Test func changesMadeTogetherShareACard() throws {
        let both = Moment.all(try night(events: 6, spoken: 0, kicks: 0), try night(events: 8, spoken: 0, kicks: 0), match: "m")
        #expect(both.map(\.title) == ["2 substitutions"])
        #expect(both[0].detail == "On: Eponote Camelived, Luriv Válened" && both[0].score.contains("Off: Améfiruv Tólunisob, Liru Mirifi"))
    }
    @Test func commentaryAddsPenaltiesAndAddedTime() throws {
        let all = Moment.all(try night(spoken: 0, kicks: 0), try night(kicks: 0), match: "m")
        let given = try #require(all.first { $0.kind == .penaltyGiven })
        #expect(given.detail == "Awarded to Real Madrid" && given.score.contains("Cúsepag Lafupub"))
        #expect(all.filter { $0.kind == .addedTime }.map(\.figure) == ["+4", "+2"]) // none for "0 minutes"
    }
    @Test func shootOutCountsEachKick() throws {
        let start = try night(kicks: 0), end = try night()
        #expect(start.shootOutScore == nil)
        let score = try #require(end.shootOutScore)
        #expect(score.home == 2 && score.away == 4)
        let kicks = Moment.all(start, end, match: "m")
        #expect(kicks.allSatisfy { $0.kind == .kick } && kicks.count == end.kicks?.count)
        #expect(kicks.last?.score == "Penalties: Atlético Madrid 2–4 Real Madrid")
        #expect(Moment.all(end, end, match: "m").isEmpty)
        #expect(!end.events.contains { $0.player == "Jóraro Amikada" && $0.kind == "penalty" }) // a kick is not a goal
    }
    @Test func winningOnPenaltiesIsAWin() throws {
        let result = try #require(Moment.all(try night(), try night(state: "over"), match: "m").first)
        #expect(result.kind == .win && result.cheers && result.score == "4–2 on penalties")
    }
    @Test func aGoalTakenAway() throws {
        var old = try night(); let new = old
        old.home.score! += 1
        #expect(Moment.all(old, new, match: "m").map(\.kind) == [.noGoal])
    }
    @Test func cardsSavedByAnOlderVersionStayQuiet() throws {
        var old = try night(); let new = old
        old.notices = nil; old.kicks = nil
        #expect(Moment.all(old, new, match: "m").isEmpty)
        var plain = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(new)) as? [String: Any])
        plain["notices"] = nil; plain["kicks"] = nil
        #expect(try JSONDecoder().decode(FootballCard.self, from: JSONSerialization.data(withJSONObject: plain)).notices == nil)
    }
    @Test func injuriesNameThePlayer() throws {
        let text = #"{"header":{"id":"9","competitions":[{"competitors":[{"homeAway":"home","team":{"id":"1","displayName":"A"}},{"homeAway":"away","team":{"id":"2","displayName":"B"}}],"status":{"type":{"state":"in"}}}]},"keyEvents":["#
            + #"{"id":"1","type":{"type":"start-delay"},"text":"Delay in match because of an injury Costinha (Brighton and Hove Albion).","clock":{"displayValue":"90'+2'"}},"#
            + #"{"id":"2","type":{"type":"start-delay"},"text":"Delay in match for a drinks break."},{"id":"3","type":{"type":"start-delay"}}]}"#
        let notices = try #require(try ESPNProvider.football(JSON(Data(text.utf8))).notices)
        #expect(notices.map(\.kind) == [.injury, .drinks, .delay] && notices[0].about == "Costinha" && notices[0].clock == "90+2'")
    }

    // MARK: Cricket. The notes are the feed's own words.

    private func after(_ note: String) throws -> [Moment] {
        var old = try ESPNProvider.cricket(JSON(fixture("espn_cricket_summary"))); old.notes = []
        var new = old; new.notes = [.init(id: "1", text: note)]
        return Moment.all(old, new, match: "m")
    }
    @Test(arguments: [
        ("Rain: Pakistan Women - 0/1 in 0.3 overs (Muneeba Ali 0)", Moment.Pause.rain), ("Wet Ground: India - 10/0 in 2.0 overs (RG Sadedo 5)", .wetGround), ("Bad Light : India - 260/3 in 71.3 overs", .badLight),
        ("Drinks: India - 112/0 in 16.0 overs (RG Sadedo 69, Sikuvin Gusa 42)", .drinks), ("Lunch: India - 109/1 in 29.0 overs", .lunch), ("Tea : India - 200/2 in 55.0 overs", .tea),
        ("Innings Break: India - 397/8 in 50.0 overs (MA Starc 1)", .innings), ("Match Delayed: England - 0/0", .delay), ("Toss delayed due to wet outfield", .wetGround), ("Match reduced to 45 overs per side", .delay),
    ])
    func breaks(note: String, pause: Moment.Pause) throws { #expect(try after(note).map(\.pause) == [pause]) }

    @Test func aBreakSaysTheScore() throws {
        let drinks = try #require(try after("Drinks: India - 112/0 in 16.0 overs (RG Sadedo 69, Sikuvin Gusa 42)").first)
        #expect(drinks.detail == "India 112/0" && drinks.score == "16 overs")
    }
    @Test(arguments: [("Upheld", true, "Review successful"), ("Struck down", false, "Review unsuccessful"), ("Struck down - Umpires Call", false, "Umpire's call")])
    func reviews(outcome: String, won: Bool, title: String) throws {
        let review = try #require(try after("Over 33.4: Review by Sri Lanka (Bowling), Decision Challenged - Wicket, Umpire - J Madanagopal, Batter - RG Sadedo (\(outcome))").first)
        #expect(review.kind == .review && review.succeeded == won && review.title == title && review.detail == "Sri Lanka reviewed against RG Sadedo")
    }
    @Test func landmarks() throws {
        #expect(try after("India: 100 runs in 14.5 overs (89 balls), Extras 1").map(\.detail) == ["India reach 100 in 14.5 overs"])
        #expect(try after("India: 150 runs in 20.1 overs (121 balls), Extras 1").isEmpty)
        let stand = try #require(try after("3rd Wicket: 100 runs in 64 balls (RG Sadedo 57, Isate Kudiri 36, Ex 7)").first)
        #expect(stand.kind == .partnership && stand.detail == "RG Sadedo 57, Isate Kudiri 36")
        let hurt = try #require(try after("Isate Kudiri retired hurt on 16* from 277/3 to 302/4").first)
        #expect(hurt.kind == .injury && hurt.title == "Retired hurt" && hurt.detail == "Isate Kudiri leaves the field")
        #expect(try after("Powerplay 1: Overs 0.1 - 10.0 (Mandatory - 80 runs, 0 wicket)").isEmpty)
    }
    @Test func fiveWickets() throws {
        var old = try ESPNProvider.cricket(JSON(fixture("espn_cricket_summary"))); var new = old
        old.innings[0].bowlers[0].wickets = 4; new.innings[0].bowlers[0].wickets = 5
        #expect(Moment.all(old, new, match: "m").map(\.kind) == [.fiveWickets])
    }
    @Test func theSamePauseFromTwoPlacesShowsOnce() throws {
        var old = try ESPNProvider.cricket(JSON(fixture("espn_cricket_summary"))); old.notes = []
        old.phase = "Live"; let innings = try #require(old.innings.last)
        var new = old; new.phase = "Innings break"
        new.notes = [.init(id: "1", text: "Innings Break: \(innings.team) - \(innings.runs)/\(innings.wickets) in 50.0 overs (x)")]
        let all = Moment.all(old, new, match: "m")
        #expect(all.map(\.pause) == [.innings, .innings] && Set(all.map(\.key)).count == 1)
    }
    @Test func everyMatchEndsOnce() throws {
        let old = try ESPNProvider.cricket(JSON(fixture("espn_cricket_summary"))); var new = old
        new.state = .over
        for (summary, title) in [("Sri Lanka won by 3 wickets", "Match over"), ("Match drawn", "Match drawn"), ("Match abandoned without a ball bowled", "Match abandoned"), ("India won by 36 runs", "India win!"), ("IND won by 5 wickets", "India win!")] {
            new.winner = summary.hasPrefix("IND ") ? "India" : nil // ESPN names the winner, and may shorten the summary
            new.summary = summary; new.phase = "Result"
            #expect(Moment.all(old, new, match: "m").map(\.title) == [title])
        }
    }

    // MARK: Before a match

    private let start = time("2026-12-20T08:30:00Z")
    private func board(_ before: TimeInterval) -> Board {
        var data = AppData()
        data.clubMatches["football/86"] = Cached([FootballMatch(id: "f", competition: "La Liga", kickoff: start, timeConfirmed: true, phase: .scheduled, home: .init(name: "Real Madrid", short: "RMA"), away: .init(name: "Osasuna", short: "OSA"), homeScore: nil, awayScore: nil, source: .footballData)], at: start - 600)
        return Board(data, now: start - before)
    }
    @Test func remindsOnceItIsNear() throws {
        #expect(board(16 * 60).reminders(lead: 900).isEmpty)
        let moment = try #require(board(900).reminders(lead: 900).first)
        #expect(moment.title == "Starts in 15 min" && moment.detail == "Real Madrid v Osasuna" && moment.score == "La Liga · 2:00 PM")
        #expect(board(7 * 60).reminders(lead: 900).first?.title == "Starts in 7 min") // the Mac was asleep earlier
        #expect(board(7 * 60).reminders(lead: 900).first?.key == moment.key)
        #expect(board(30).reminders(lead: 900).isEmpty) // the countdown is next
    }
    @Test func countsDownToTheStart() throws {
        #expect(board(60).countdowns(soon: 16).isEmpty)
        let moment = try #require(board(12).countdowns(soon: 16).first)
        #expect(moment.until == start && moment.isFootball)
        #expect(board(-1).countdowns(soon: 16).isEmpty)
    }
    @Test func noCountdownWhenTheFeedSaysItIsDelayed() throws {
        var card = try ESPNProvider.football(JSON(fixture("espn_soccer_summary")))
        var late = board(12)
        for (state, phase, count) in [(MatchState.before, "Scheduled", 1), (.before, "Delayed", 0), (.before, "Postponed", 0), (.playing, "First Half", 0)] {
            card.state = state; card.phase = phase
            var data = late.data; data.footballCards = ["f": Cached(card, at: start)]
            late = Board(data, now: start - 12)
            #expect(late.countdowns(soon: 16).count == count)
        }
    }
    @Test func theFeedDoesNotRepeatACountdown() throws {
        var queue = MomentQueue(); let count = try #require(board(10).countdowns(soon: 16).first)
        queue.add([count], at: start - 10)
        #expect(queue.next(start - 10, blocked: false)?.kind == .countdown)
        let feed = Moment(match: "f", kind: .start, title: "Kick-off!", detail: "", key: "f-start")
        queue.add([feed], at: start + 40)
        #expect(queue.next(start + 40, blocked: false) == nil)
        // Unless nobody saw the countdown.
        var hidden = MomentQueue(); hidden.add([count], at: start - 10)
        #expect(hidden.next(start - 5, blocked: true) == nil && hidden.next(start + 1, blocked: false) == nil)
        hidden.add([feed], at: start + 40)
        #expect(hidden.next(start + 40, blocked: false)?.kind == .start)
    }
    @Test func theNextEventIsTheEarliest() {
        func next(session days: Double) -> Board {
            var data = board(86400).data
            let begins = start + days * 86400
            data.f1Sessions = Cached([F1Session(id: 1, meeting: 1, meetingName: "Pre-Season Testing", circuit: "Sakhir", country: "Bahrain", name: "Day 1", start: begins, end: begins + 3600, cancelled: false)], at: start)
            return Board(data, now: start - 86400)
        }
        #expect(next(session: 60).upcoming(1).map(\.date) == [start]) // the match, not the session two months later
        #expect(next(session: -0.5).upcoming(1).map(\.date) == [start - 43200])
        #expect(next(session: 60).upcoming(2).count == 2)
    }
    @Test func calendarEntries() throws {
        let match = try #require(board(86400).fixtures.first)
        #expect(match.title == "Real Madrid v Osasuna" && match.end == start + 7200 && !match.isAllDay)
        var test = try CricketProvider.parseMatch(fixture("cric_match_info")).value
        test.format = .test; test.ended = false; test.start = start
        let days = try #require(Fixture(.cricket(test)))
        #expect(days.isAllDay && days.end.timeIntervalSince(days.start) == 4 * 86400)
    }
}

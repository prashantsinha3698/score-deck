import Foundation
import Testing
@testable import ScoreDeckCore

@Suite struct MomentTests {
    /// Adds a ball to the innings being played.
    private func bowl(_ card: inout CricketCard, _ kind: CricketCard.Ball.Kind, _ label: String, text: String = "Malenofet to Raton, FOUR") {
        let last = card.balls.last!
        card.balls.append(.init(id: last.id + 10, over: last.over, kind: kind, label: label, text: text))
    }
    private func cricket() throws -> CricketCard { try ESPNProvider.cricket(JSON(fixture("espn_cricket_summary"))) }
    private func football() throws -> FootballCard { try ESPNProvider.football(JSON(fixture("espn_soccer_summary"))) }

    @Test func nothingHappened() throws {
        let card = try cricket()
        #expect(Moment.all(card, card, match: "m").isEmpty)
    }
    @Test func severalBallsInOneUpdateAllCount() throws {
        let old = try cricket(); var new = old
        bowl(&new, .four, "4"); bowl(&new, .dot, "0"); bowl(&new, .six, "6")
        #expect(Moment.all(old, new, match: "m").map(\.kind) == [.four, .six])
    }
    @Test func aFourThatBringsUpFiftyShowsBoth() throws {
        var old = try cricket(); old.innings[0].batters[5].runs = 48
        var new = old; new.innings[0].batters[5].runs = 52
        bowl(&new, .four, "4")
        let all = Moment.all(old, new, match: "m")
        #expect(all.map(\.kind) == [.four, .fifty])
        #expect(Moment.main(all)?.kind == .fifty) // the app's own banner shows one
    }
    @Test(arguments: [(49, 50, "Fifty!"), (99, 101, "100 up!"), (146, 152, "150 up!"), (199, 200, "200 up!")])
    func milestones(before: Int, after: Int, title: String) throws {
        var old = try cricket(); old.innings[0].batters[5].runs = before
        var new = old; new.innings[0].batters[5].runs = after
        #expect(Moment.all(old, new, match: "m").map(\.title) == [title])
    }
    @Test func noBalls() throws {
        let old = try cricket(); var new = old
        bowl(&new, .extra, "NB+4", text: "Malenofet to Raton, no ball"); bowl(&new, .extra, "WD")
        let all = Moment.all(old, new, match: "m")
        #expect(all.map(\.kind) == [.noBall] && all[0].detail == "Malenofet bowls a no-ball, plus 4 runs")
        #expect(Moment.main(all) == nil)
    }
    /// The feed writes "bowler to batter", which reads as if the bowler hit it.
    @Test func boundariesBelongToTheBatter() throws {
        let old = try cricket(); var new = old
        bowl(&new, .six, "6", text: "Hurakobeg to Koduv, SIX"); bowl(&new, .four, "4", text: "Hurakobeg to de Kock, FOUR"); bowl(&new, .six, "6", text: "")
        #expect(Moment.all(old, new, match: "m").map(\.detail) == ["Koduv hits a six off Hurakobeg", "de Kock hits a four off Hurakobeg", "\(new.innings[0].team) hit a six"])
    }
    /// The ball reached the rope, but not off the bat.
    @Test func byesAreNotTheBatters() throws {
        let old = try cricket(); var new = old
        bowl(&new, .extra, "4LB", text: "Hurakobeg to Koduv, 4 leg byes"); bowl(&new, .extra, "4B", text: "Hurakobeg to Koduv, 4 byes"); bowl(&new, .extra, "1LB", text: "Hurakobeg to Koduv, 1 leg bye")
        let all = Moment.all(old, new, match: "m")
        #expect(all.map(\.kind) == [.four, .four] && all.map(\.title) == ["Four leg byes", "Four byes"] && all[0].detail == "The ball reaches the rope off Koduv's pads")
    }
    @Test func aNoBallBelongsToTheBowler() throws {
        let old = try cricket(); var new = old
        bowl(&new, .extra, "NB", text: "Malenofet to Raton, no ball"); bowl(&new, .extra, "NB+1", text: "Malenofet to Raton, no ball")
        #expect(Moment.all(old, new, match: "m").map(\.detail) == ["Malenofet bowls a no-ball", "Malenofet bowls a no-ball, plus 1 run"])
    }
    @Test func milestonesAndWicketsAreSentences() throws {
        var old = try cricket(); let index = try #require(old.innings[0].batters.firstIndex { !$0.out }), name = old.innings[0].batters[index].player.name
        old.innings[0].batters[index].runs = 48; old.innings[0].bowlers[0].wickets = 4
        var new = old; new.innings[0].batters[index].runs = 52; new.innings[0].batters[index].balls = 40
        #expect(Moment.all(old, new, match: "m").map(\.detail) == ["\(name) is on 52 off 40 balls"])
        var out = new; out.innings[0].batters[index].out = true; out.innings[0].batters[index].dismissal = "b Malenofet"; out.innings[0].bowlers[0].wickets = 5; out.innings[0].bowlers[0].runs = 27
        #expect(Moment.all(new, out, match: "m").map(\.detail) == ["\(name) is out for 52 off 40", "\(out.innings[0].bowlers[0].player.name) has 5 for 27"])
        new.innings[0].batters[index].runs = 0; out.innings[0].batters[index].runs = 0; out.innings[0].bowlers[0].wickets = 4
        #expect(Moment.all(new, out, match: "m").map(\.detail) == ["\(name) is out for a duck"])
    }
    @Test func ownGoalsAndLostGoalsAreClear() throws {
        let new = try football(); var old = new
        let goal = try #require(new.events.last { $0.kind == "goal" })
        old.events.removeAll { $0 == goal }
        if goal.isHome { old.home.score! -= 1 } else { old.away.score! -= 1 }
        var was = new, now = old; was.state = .playing; now.state = .playing
        #expect(Moment.all(was, now, match: "m").map(\.detail) == ["\(goal.isHome ? new.home.name : new.away.name)'s goal does not count"])
        var own = new; own.events[try #require(new.events.firstIndex(of: goal))].kind = "own_goal"
        #expect(Moment.all(old, own, match: "m").map(\.detail) == ["\(goal.player) scores an own goal"])
    }
    @Test(arguments: [("b Silat", Moment.Dismissal.bowled), ("c Koduv b Silat", .caught), ("c & b Jusako", .caught), ("c †Raton b Silat", .caught), ("lbw b Bebeme", .lbw),
                      ("run out (Jusako)", .runOut), ("st †Raton b Jusako", .stumped), ("hit wicket b Silat", .hitWicket), ("c sub (Koduv) b Silat", .caught), ("run out (Jusako/†Raton)", .runOut), ("obstructing the field", .other), ("timed out", .other)])
    func dismissals(text: String, expected: Moment.Dismissal) { #expect(Moment.Dismissal(text) == expected) }

    @Test func wicketsSayWhoAndHow() throws {
        let old = try cricket(); var new = old
        bowl(&new, .wicket, "W")
        let index = try #require(old.innings[0].batters.firstIndex { !$0.out })
        new.innings[0].batters[index].out = true; new.innings[0].batters[index].dismissal = "b Malenofet"
        let wicket = try #require(Moment.all(old, new, match: "m").first)
        #expect(wicket.kind == .wicket && wicket.dismissal == .bowled)
        #expect(wicket.detail.hasPrefix(old.innings[0].batters[index].player.name) && wicket.score.hasPrefix("b Malenofet · India "))
        #expect(!wicket.cheers) // India lost it
    }
    @Test func aWicketWaitsForWhoAndHow() throws {
        let start = try cricket(), index = try #require(start.innings[0].batters.firstIndex { !$0.out })
        var ball = start; bowl(&ball, .wicket, "W")
        #expect(Moment.all(start, ball, match: "m").isEmpty)
        var out = ball; out.innings[0].batters[index].out = true; out.innings[0].batters[index].dismissal = "out"
        #expect(Moment.all(ball, out, match: "m").isEmpty)
        var known = out; known.innings[0].batters[index].dismissal = "lbw b Malenofet"
        #expect(Moment.all(out, known, match: "m").map(\.dismissal) == [.lbw])
        #expect(Moment.all(known, known, match: "m").isEmpty)
        var hurt = start; hurt.innings[0].batters[index].out = true; hurt.innings[0].batters[index].dismissal = "retired hurt"
        #expect(Moment.all(start, hurt, match: "m").isEmpty)
    }
    /// The feed can mark a batter out while the line still says "not out", and fill in the catch later.
    @Test(arguments: ["not out", "out", ""]) func aWicketWaitsForHowItFell(unfinished: String) throws {
        var old = try cricket(); let index = try #require(old.innings[0].batters.firstIndex { !$0.out })
        old.innings[0].batters[index].dismissal = "not out"
        var marked = old; marked.innings[0].batters[index].out = true; marked.innings[0].batters[index].dismissal = unfinished
        #expect(Moment.all(old, marked, match: "m").isEmpty)
        var full = marked; full.innings[0].batters[index].dismissal = "c Koduv b Silat"
        let all = Moment.all(marked, full, match: "m")
        #expect(all.map(\.kind) == [.wicket] && all[0].dismissal == .caught && all[0].score.hasPrefix("c Koduv b Silat"))
        #expect(Moment.all(full, full, match: "m").isEmpty)
    }
    /// "b Silat" first, and the catcher's name a moment later.
    @Test func aWicketIsPutRight() throws {
        let start = try cricket(), index = try #require(start.innings[0].batters.firstIndex { !$0.out })
        func out(_ how: String) -> CricketCard { var card = start; card.innings[0].batters[index].out = true; card.innings[0].batters[index].dismissal = how; return card }
        let first = Moment.all(start, out("b Silat"), match: "m"), second = Moment.all(out("b Silat"), out("c Koduv b Silat"), match: "m")
        #expect(first.map(\.corrects) == [false] && second.map(\.corrects) == [true] && second.first?.dismissal == .caught && second.first?.key == first.first?.key)
        #expect(Moment.all(out("c Koduv b Silat"), out("c Raton b Silat"), match: "m").isEmpty) // only the catcher changed
        // It takes the place of the one waiting, and is not news once that has been shown.
        var queue = MomentQueue(); let now = Date.now
        queue.add(first, at: now); queue.add(second, at: now)
        #expect(queue.next(now, blocked: false)?.dismissal == .caught && queue.isEmpty)
        queue.add(second, at: now)
        #expect(queue.isEmpty)
    }
    @Test(arguments: [("c", "c Koduv b Silat", true), ("bowled", "b Silat", true), ("st", "st †Raton b Silat", true), ("run out", "run out (Jusako)", true), ("hit wicket", "hit wicket b Silat", true), ("not out", "not out", true),
                      ("c", "b Silat", false), ("bowled", "c Koduv b Silat", false), ("c", "not out", false), ("not out", "b Silat", false), ("obstruct field", "obstructing the field", true)])
    func aHalfWrittenLineIsNotBelieved(label: String, how: String, agree: Bool) { #expect(ESPNProvider.agree(label, how) == agree) }
    @Test func aCorrectedBallCounts() throws {
        var old = try cricket(); bowl(&old, .runs, "1")
        var new = old; new.balls[new.balls.count - 1].kind = .extra; new.balls[new.balls.count - 1].label = "NB"
        #expect(Moment.all(old, new, match: "m").map(\.kind) == [.noBall])
    }
    @Test func confettiIsOnlyForOurSide() throws {
        var old = try cricket(); var new = old
        bowl(&new, .six, "6")
        #expect(Moment.all(old, new, match: "m")[0].cheers)
        old.innings[0].team = "Sri Lanka"; new.innings[0].team = "Sri Lanka"
        #expect(!Moment.all(old, new, match: "m")[0].cheers)
        let index = try #require(new.innings[0].batters.firstIndex { !$0.out })
        new.innings[0].batters[index].out = true; new.innings[0].batters[index].dismissal = "b Malenofet"
        #expect(Moment.all(old, new, match: "m")[1].cheers)
        // Nobody to favour, as in an IPL match.
        old.teams = ["Mumbai Indians", "Chennai Super Kings"]; new.teams = old.teams
        #expect(Moment.all(old, new, match: "m").map(\.cheers) == [true, false])
    }
    @Test func goalsNameTheScorer() throws {
        let new = try football(); var old = new
        let goal = try #require(new.events.last { $0.kind == "goal" && $0.isHome == (new.home.name == "Real Madrid") })
        old.events.removeAll { $0 == goal }
        if goal.isHome { old.home.score! -= 1 } else { old.away.score! -= 1 }
        let moment = try #require(Moment.all(old, new, match: "m").first)
        #expect(moment.kind == .goal && moment.detail == "\(goal.player) scores for Real Madrid" && moment.score.hasPrefix("\(goal.clock) · ") && moment.cheers)
    }
    @Test func penalties() throws {
        let new = try football(); var old = new
        let goal = try #require(new.events.first { $0.kind == "penalty" })
        old.events.removeAll { $0 == goal }
        if goal.isHome { old.home.score! -= 1 } else { old.away.score! -= 1 }
        #expect(Moment.all(old, new, match: "m").map(\.kind) == [.penalty])
    }
    @Test func corners() throws {
        let old = try football(); var new = old
        new.home.figures["wonCorners"] = String(Int(old.home.figures["wonCorners"]!)! + 1)
        let corner = Moment.all(old, new, match: "m")
        #expect(corner.map(\.kind) == [.corner] && corner[0].detail == "\(new.home.name) win a corner")
        #expect(Moment.all(new, old, match: "m").isEmpty) // a corrected count is not a corner
        var unknown = old; unknown.home.figures["wonCorners"] = nil
        #expect(Moment.all(unknown, new, match: "m").isEmpty) // the count appearing is not one either
    }

    // MARK: Taking turns at the notch

    private func moment(_ key: String, _ kind: Moment.Kind = .four) -> Moment { Moment(match: "m", kind: kind, title: "", detail: "", key: key) }
    @Test func momentsTakeTurnsAndNeverRepeat() {
        let start = Date.now; var queue = MomentQueue()
        queue.add([moment("a"), moment("b")], at: start)
        queue.add([moment("a")], at: start)
        #expect(queue.next(start, blocked: false)?.key == "a")
        #expect(queue.next(start + 3, blocked: false)?.key == "b")
        #expect(queue.next(start + 6, blocked: false) == nil && queue.isEmpty)
    }
    @Test func waitsForTheOtherIslandThenGivesUp() {
        let start = Date.now; var queue = MomentQueue()
        queue.add([moment("a")], at: start)
        #expect(queue.next(start + 5, blocked: true) == nil && !queue.isEmpty)
        #expect(queue.next(start + 8, blocked: false)?.key == "a")
        queue.add([moment("b")], at: start)
        #expect(queue.next(start + 20, blocked: false) == nil && queue.isEmpty) // too old to show
    }

    // MARK: Sharing the notch. Sizes are from this Mac with Vorssaint 3.4.6.

    private let screen = CGRect(x: 0, y: 0, width: 1512, height: 982)
    @Test func surroundsARestingIsland() {
        let place = NotchPlace(screen: screen, notch: CGSize(width: 185, height: 32), islands: [CGRect(x: 629, y: 0, width: 253, height: 32), CGRect(x: 0, y: 942, width: 40, height: 40)])
        #expect(place == NotchPlace(top: 32, width: 253, isBusy: false))
    }
    @Test func aWideNoticeIsNotInTheWay() {
        #expect(!NotchPlace(screen: screen, notch: CGSize(width: 185, height: 32), islands: [CGRect(x: 549, y: 0, width: 450, height: 32)]).isBusy)
    }
    @Test func waitsWhileTheIslandIsOpen() {
        #expect(NotchPlace(screen: screen, notch: CGSize(width: 185, height: 32), islands: [CGRect(x: 500, y: 0, width: 512, height: 360)]).isBusy)
    }
    @Test func growsFromTheNotchAlone() {
        #expect(NotchPlace(screen: screen, notch: CGSize(width: 185, height: 32), islands: []) == NotchPlace(top: 32, width: 185, isBusy: false))
    }
    @Test func startsAtTheTopEdgeWithoutANotch() {
        #expect(NotchPlace(screen: screen, notch: CGSize(width: 0, height: 24), islands: []) == NotchPlace(top: 0, width: 0, isBusy: false))
    }
}

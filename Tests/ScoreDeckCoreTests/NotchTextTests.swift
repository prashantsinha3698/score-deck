import Testing
@testable import ScoreDeckCore

/// The notch card's words must stay short enough for the space beside and below the camera.
@Suite struct NotchTextTests {
    @Test(arguments: [("Six!", "Six!"), ("Wicket!", "Wicket!"), ("100 up!", "100 up!"), ("Yellow card", "Yellow\ncard"), ("Starts in 15 min", "In\n15\u{A0}min"), ("Starts in 1 hr", "In 1\u{A0}hr"), ("Review successful", "Review\nwon"),
                      ("Real Madrid win!", "Madrid\nwin!"), ("150 partnership", "150\nstand"), ("3 substitutions", "3 subs"), ("Penalty shoot-out", "Shoot-out"), ("Half-time in extra time", "Half-time"), ("Last 15 minutes", "Last\n15\u{A0}min")])
    func headlines(title: String, expected: String) { #expect(Moment.headline(title) == expected) }

    @Test func everyPauseIsShort() {
        for pause in Moment.Pause.allCases { #expect(Moment.headline(pause.title).split(separator: "\n").allSatisfy { $0.count <= 9 }, "\(pause)") }
    }
    @Test func shortFactsStayTogether() {
        #expect(Moment(match: "m", kind: .wicket, title: "", detail: "Pavona Nosinoru, 42 off 51", score: "b Silat · Sri Lanka 112/4").lines == ["Pavona Nosinoru, 42 off 51", "b Silat · Sri Lanka 112/4"])
        #expect(Moment(match: "m", kind: .corner, title: "", detail: "Real Madrid").lines == ["Real Madrid"])
    }
    @Test func longOnesBreakBetweenFactsOrNames() {
        #expect(Moment(match: "m", kind: .substitution, title: "", detail: "On: Bidani Dóga (21)", score: "Off: Vátotuka Jótiri (7), injured · Real Madrid 78'").lines == ["On: Bidani Dóga (21)", "Off: Vátotuka Jótiri (7), injured", "Real Madrid 78'"])
        #expect(Moment(match: "m", kind: .substitution, title: "", detail: "On: Eponote Camelived, Luriv Válened, Evesufi").lines == ["On: Eponote Camelived, Luriv Válened", "Evesufi"])
    }
    @Test func aLongSentenceBreaksNearTheMiddle() {
        #expect(Moment(match: "m", kind: .goal, title: "", detail: "Telap Adikedasi-Agudam scores for Real Madrid").lines == ["Telap Adikedasi-Agudam", "scores for Real Madrid"])
        #expect(Moment(match: "m", kind: .toss, title: "", detail: "Sri Lanka won the toss and chose to field").lines.count == 1)
    }
}

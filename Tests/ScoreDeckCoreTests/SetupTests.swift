import ScoreDeckCore
import Testing

struct SetupTests {
    @Test func keysAreAskedForOnlyWhenNeeded() {
        #expect(SetupStep.steps(needsKeys: true) == SetupStep.allCases)
        #expect(SetupStep.steps(needsKeys: false) == [.hello, .teams, .live, .places, .ready])
    }
    @Test func aStepThatNoLongerAppliesMovesOn() {
        let steps = SetupStep.steps(needsKeys: false)
        #expect(SetupStep.keys.place(in: steps) == 3)
        #expect(steps[SetupStep.keys.place(in: steps)] == .places)
        #expect(SetupStep.ready.place(in: steps) == 4)
    }
    /// Quitting halfway saves the name, so it must be readable again.
    @Test func everyStepCanBeSaved() {
        for step in SetupStep.allCases { #expect(SetupStep(rawValue: step.rawValue) == step) }
    }
}

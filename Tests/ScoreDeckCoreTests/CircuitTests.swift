import Foundation
import Testing
@testable import ScoreDeckCore

@Suite struct CircuitTests {
    @Test(arguments: ["Melbourne", "Shanghai", "Suzuka", "Sakhir", "Jeddah", "Miami", "Montreal", "Monte Carlo", "Catalunya", "Spielberg", "Silverstone", "Spa-Francorchamps", "Hungaroring", "Zandvoort", "Monza", "Madring", "Baku", "Singapore", "Austin",
                      "Mexico City", "Interlagos", "Las Vegas", "Lusail", "Yas Marina Circuit", "Algarve International Circuit", "Istanbul", "Imola"])
    func everyRaceHasItsOutline(name: String) { #expect(Circuit.named(name) != nil) }

    @Test func theRightCircuit() throws {
        #expect(Circuit.named("Catalunya")?.place == "Barcelona" && Circuit.named("Madring")?.place == "Madrid" && Circuit.named("Monte Carlo")?.name == "Circuit de Monaco")
        #expect(Circuit.named("Silverstone")?.length == 5891 && Circuit.named("Silverstone")?.firstRace == 1950)
        #expect(Circuit.named("Atlantis") == nil && Circuit.named("") == nil)
        #expect(Circuit.all.count == 40 && Circuit.all.allSatisfy { $0.outline.count > 60 })
    }
    @Test func aLapIsEvenAndSlowsForCorners() throws {
        let lap = try #require(Circuit.named("Monza")).lap(400)
        let steps = zip(lap, lap.dropFirst() + [lap[0]]).map { hypot($1.x - $0.x, $1.y - $0.y) }
        #expect(lap.count == 400 && steps.max()! < 9 && steps.max()! / (steps.reduce(0, +) / 400) < 1.2)
        let times = Circuit.times(lap)
        #expect(times.count == 401 && times.first == 0 && times.last == 1 && zip(times, times.dropFirst()).allSatisfy(<))
        let gaps = zip(times, times.dropFirst()).map { $1 - $0 }
        #expect(gaps.max()! > gaps.min()! * 1.5)
    }
}

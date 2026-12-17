/// The steps of the welcome, in order. The names are saved, so keep them.
public enum SetupStep: String, CaseIterable, Sendable {
    case hello, teams, live, keys, places, ready

    /// Formula 1 needs no key, so someone who follows only that never sees the step about them.
    public static func steps(needsKeys: Bool) -> [SetupStep] { allCases.filter { $0 != .keys || needsKeys } }
    /// A step that has just stopped applying counts as the one after it.
    public func place(in steps: [SetupStep]) -> Int { steps.firstIndex(of: self) ?? steps.firstIndex { Self.allCases.firstIndex(of: $0)! > Self.allCases.firstIndex(of: self)! } ?? 0 }
}

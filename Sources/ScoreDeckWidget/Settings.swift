import AppIntents
import ScoreDeckCore

/// What Edit offers when you right-click the widget. Every copy on the desktop keeps its own.
struct ChooseScores: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Choose what to show"
    static let description = IntentDescription("Pick the sport, teams and layout for this widget.")

    @Parameter(title: "Show", default: .everything) var show: Shown
    @Parameter(title: "Teams and leagues") var only: [FollowedThing]?
    @Parameter(title: "When several are live", default: .mine) var order: LiveOrder
    @Parameter(title: "When nothing is live", default: .next) var idle: IdleView
    @Parameter(title: "Style", default: .standard) var style: WidgetStyle
    @Parameter(title: "Theme", default: .auto) var theme: WidgetTheme
    @Parameter(title: "Transparency", default: 60, controlStyle: .slider, inclusiveRange: (0, 100)) var clear: Double

    static var parameterSummary: some ParameterSummary {
        When(\.$style, .equalTo, .transparent) {
            When(\.$show, .equalTo, .chosen) { Summary("Show \(\.$show)") { \.$only; \.$order; \.$idle; \.$style; \.$theme; \.$clear } } otherwise: { Summary("Show \(\.$show)") { \.$order; \.$idle; \.$style; \.$theme; \.$clear } }
        } otherwise: {
            When(\.$show, .equalTo, .chosen) { Summary("Show \(\.$show)") { \.$only; \.$order; \.$idle; \.$style; \.$theme } } otherwise: { Summary("Show \(\.$show)") { \.$order; \.$idle; \.$style; \.$theme } }
        }
    }

    var choice: WidgetChoice {
        // Nothing ticked yet means everything, so the widget is never blank while you choose.
        let only = show == .chosen && only?.isEmpty == false ? Set(only!.map(\.id)) : nil
        return WidgetChoice(sport: show.sport, only: only, order: order.order, idle: idle.idle)
    }
}

enum Shown: String, AppEnum {
    case everything, cricket, football, basketball, formula1, chosen
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Show"
    static let caseDisplayRepresentations: [Shown: DisplayRepresentation] = [.everything: "Everything I follow", .cricket: "Only cricket", .football: "Only football", .basketball: "Only basketball", .formula1: "Only Formula 1", .chosen: "Only these teams or leagues"]
    var sport: Sport? { switch self { case .cricket: .cricket; case .football: .football; case .basketball: .basketball; case .formula1: .formula1; default: nil } }
}

enum LiveOrder: String, AppEnum {
    case mine, closest, latest
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "When several are live"
    static let caseDisplayRepresentations: [LiveOrder: DisplayRepresentation] = [.mine: "My order", .closest: "Closest to finishing", .latest: "Latest to start"]
    var order: WidgetChoice.Order { switch self { case .mine: .mine; case .closest: .closest; case .latest: .latest } }
}

enum IdleView: String, AppEnum {
    case next, result, table
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "When nothing is live"
    static let caseDisplayRepresentations: [IdleView: DisplayRepresentation] = [.next: "Next match", .result: "Latest result", .table: "Table"]
    var idle: WidgetChoice.Idle { switch self { case .next: .next; case .result: .result; case .table: .table } }
}

/// Something followed in the app, offered in Edit.
struct FollowedThing: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Team or league"
    static let defaultQuery = FollowedQuery()
    let id: String
    let name: String
    let about: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)", subtitle: "\(about)") }
    init?(_ id: String) {
        guard let entry = Catalogue.entry(id) else { return nil }
        self.id = id; name = entry.name; about = entry.about
    }
}

struct FollowedQuery: EntityStringQuery {
    func entities(for ids: [String]) async throws -> [FollowedThing] { ids.compactMap(FollowedThing.init) }
    func suggestedEntities() async throws -> [FollowedThing] { Scores.read().follows.compactMap { FollowedThing($0.id) } }
    /// Only what is followed has scores saved.
    func entities(matching words: String) async throws -> [FollowedThing] {
        let found = Set(Catalogue.search(words).map(\.id))
        return try await suggestedEntities().filter { found.contains($0.id) }
    }
}

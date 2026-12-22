import AppIntents
import ScoreDeckBoards
import ScoreDeckCore
import SwiftUI
import WidgetKit

struct ChooseRankings: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Choose a ranking"
    static let description = IntentDescription("Pick the ICC ranking and the look of this widget.")
    @Parameter(title: "Ranking", default: .t20) var kind: RankingChoice
    @Parameter(title: "Style", default: .standard) var style: WidgetStyle
    @Parameter(title: "Theme", default: .auto) var theme: WidgetTheme
    @Parameter(title: "Transparency", default: 60, controlStyle: .slider, inclusiveRange: (0, 100)) var clear: Double

    static var parameterSummary: some ParameterSummary {
        When(\.$style, .equalTo, .transparent) { Summary("Show \(\.$kind)") { \.$style; \.$theme; \.$clear } } otherwise: { Summary("Show \(\.$kind)") { \.$style; \.$theme } }
    }
}

enum RankingChoice: String, AppEnum {
    case test, odi, t20, womensODI, womensT20
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Ranking"
    static let caseDisplayRepresentations: [RankingChoice: DisplayRepresentation] = [.test: "Men's Test", .odi: "Men's ODI", .t20: "Men's T20", .womensODI: "Women's ODI", .womensT20: "Women's T20"]
    var kind: RankKind { switch self { case .test: .test; case .odi: .odi; case .t20: .t20; case .womensODI: .womensODI; case .womensT20: .womensT20 } }
}

struct RankingsWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "rankings", intent: ChooseRankings.self, provider: Rankings()) { entry in WidgetBoardView(.rankings, entry: entry) }
            .configurationDisplayName("ICC rankings")
            .description("The best Test, ODI or T20 sides, with the countries you follow picked out. Right-click it and choose Edit to pick one and a style.")
            .supportedFamilies([.systemMedium, .systemLarge]).contentMarginsDisabled()
    }
}

struct Rankings: AppIntentTimelineProvider {
    private func entry(_ settings: ChooseRankings) -> ScoresEntry {
        ScoresEntry.rankings(Scores.read(), settings.kind.kind, look: Skin(settings.style, settings.theme, settings.clear), pictures: Scores.pictures)
    }
    func placeholder(in context: Context) -> ScoresEntry { ScoresEntry() }
    func snapshot(for settings: ChooseRankings, in context: Context) async -> ScoresEntry { entry(settings) }
    func timeline(for settings: ChooseRankings, in context: Context) async -> Timeline<ScoresEntry> { Timeline(entries: [entry(settings)], policy: .after(.now.addingTimeInterval(6 * 3600))) }
}

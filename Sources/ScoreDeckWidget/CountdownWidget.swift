import AppIntents
import ScoreDeckBoards
import ScoreDeckCore
import SwiftUI
import WidgetKit

struct ChooseCountdown: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Choose a countdown"
    static let description = IntentDescription("Pick what to count down to and the look of this widget.")
    @Parameter(title: "Count down to", default: .match) var goal: CountdownGoal
    @Parameter(title: "Team or league") var team: FollowedThing?
    @Parameter(title: "Style", default: .standard) var style: WidgetStyle
    @Parameter(title: "Theme", default: .auto) var theme: WidgetTheme
    @Parameter(title: "Transparency", default: 60, controlStyle: .slider, inclusiveRange: (0, 100)) var clear: Double

    static var parameterSummary: some ParameterSummary {
        When(\.$style, .equalTo, .transparent) { Summary("Count down to \(\.$goal)") { \.$team; \.$style; \.$theme; \.$clear } } otherwise: { Summary("Count down to \(\.$goal)") { \.$team; \.$style; \.$theme } }
    }
}

enum CountdownGoal: String, AppEnum {
    case match, tournament
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Count down to"
    static let caseDisplayRepresentations: [CountdownGoal: DisplayRepresentation] = [.match: "Next match or race", .tournament: "Next tournament"]
}

struct CountdownWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "countdown", intent: ChooseCountdown.self, provider: Countdowns()) { entry in WidgetBoardView(.countdown, entry: entry) }
            .configurationDisplayName("Countdown")
            .description("How long until the next match, race or tournament. Right-click it and choose Edit to pick which one and a style.")
            .supportedFamilies([.systemSmall]).contentMarginsDisabled()
    }
}

struct Countdowns: AppIntentTimelineProvider {
    private func entries(_ settings: ChooseCountdown, _ data: AppData, at dates: [Date]? = nil) -> [ScoresEntry] {
        ScoresEntry.countdown(data, to: settings.goal == .match ? .match : .tournament, settings.team?.id, at: dates, look: Skin(settings.style, settings.theme, settings.clear), pictures: Scores.pictures)
    }
    func placeholder(in context: Context) -> ScoresEntry { ScoresEntry() }
    func snapshot(for settings: ChooseCountdown, in context: Context) async -> ScoresEntry { entries(settings, Scores.read(), at: [.now]).first ?? ScoresEntry() }
    func timeline(for settings: ChooseCountdown, in context: Context) async -> Timeline<ScoresEntry> {
        Timeline(entries: entries(settings, Scores.read()), policy: .after(.now.addingTimeInterval(3 * 3600)))
    }
}

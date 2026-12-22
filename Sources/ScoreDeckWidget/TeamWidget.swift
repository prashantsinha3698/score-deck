import AppIntents
import ScoreDeckBoards
import ScoreDeckCore
import SwiftUI
import WidgetKit

struct ChooseTeam: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Choose a team"
    static let description = IntentDescription("Pick the team and the look of this widget.")
    @Parameter(title: "Team") var team: FollowedThing?
    @Parameter(title: "Style", default: .standard) var style: WidgetStyle
    @Parameter(title: "Theme", default: .auto) var theme: WidgetTheme
    @Parameter(title: "Transparency", default: 60, controlStyle: .slider, inclusiveRange: (0, 100)) var clear: Double

    static var parameterSummary: some ParameterSummary {
        When(\.$style, .equalTo, .transparent) { Summary("Show \(\.$team)") { \.$style; \.$theme; \.$clear } } otherwise: { Summary("Show \(\.$team)") { \.$style; \.$theme } }
    }
}

struct TeamWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "team", intent: ChooseTeam.self, provider: TeamScores()) { entry in WidgetBoardView(.team, entry: entry) }
            .configurationDisplayName("My team")
            .description("One team's score, next match, form, stars and ranking. Right-click it and choose Edit to pick the team and a style.")
            .supportedFamilies([.systemSmall, .systemMedium]).contentMarginsDisabled()
    }
}

struct TeamScores: AppIntentTimelineProvider {
    private func entries(_ settings: ChooseTeam, _ data: AppData, at dates: [Date]) -> [ScoresEntry] {
        ScoresEntry.team(data, settings.team?.id, at: dates, look: Skin(settings.style, settings.theme, settings.clear), pictures: Scores.pictures)
    }
    private static func choice(_ settings: ChooseTeam, _ data: AppData) -> WidgetChoice { WidgetChoice(only: [TeamFacts(data, id: settings.team?.id, now: .now)?.entry.id ?? ""]) }
    func placeholder(in context: Context) -> ScoresEntry { ScoresEntry() }
    func snapshot(for settings: ChooseTeam, in context: Context) async -> ScoresEntry { entries(settings, Scores.read(), at: [.now]).first ?? ScoresEntry() }
    func timeline(for settings: ChooseTeam, in context: Context) async -> Timeline<ScoresEntry> {
        let data = Scores.read(), now = Date.now, choice = Self.choice(settings, data)
        return Timeline(entries: entries(settings, data, at: WidgetBoard.moments(data, from: now, choice: choice)), policy: .after(WidgetBoard.nextReading(data, from: now, choice: choice)))
    }
}

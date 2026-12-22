import AppIntents
import ScoreDeckCore
import ScoreDeckUI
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
        AppIntentConfiguration(kind: "countdown", intent: ChooseCountdown.self, provider: Countdowns()) { entry in CountdownView(entry: entry).skinned(entry) }
            .configurationDisplayName("Countdown")
            .description("How long until the next match, race or tournament. Right-click it and choose Edit to pick which one and a style.")
            .supportedFamilies([.systemSmall]).contentMarginsDisabled()
    }
}

struct Countdowns: AppIntentTimelineProvider {
    private func entries(_ settings: ChooseCountdown, _ data: AppData, at dates: [Date]? = nil) -> [ScoresEntry] {
        func board(_ now: Date) -> CountdownBoard { CountdownBoard(data, now: now, goal: settings.goal == .match ? .match : .tournament, only: settings.team?.id) }
        let boards = (dates ?? CountdownBoard.moments(board(.now))).map(board), teams = data.following.map(\.entry).filter { settings.team == nil || $0.id == settings.team?.id }
        let pictures = Pictures(data, [], items: boards.compactMap(\.item), teams: boards.first?.country.map { [$0] } ?? [], folder: Scores.pictures)
        return boards.map { ScoresEntry(date: $0.now, pictures: pictures, style: settings.style, theme: settings.theme, clear: settings.clear / 100, countdown: $0, hasNoFollows: teams.isEmpty) }
    }
    func placeholder(in context: Context) -> ScoresEntry { ScoresEntry() }
    func snapshot(for settings: ChooseCountdown, in context: Context) async -> ScoresEntry { entries(settings, Scores.read(), at: [.now]).first ?? ScoresEntry() }
    func timeline(for settings: ChooseCountdown, in context: Context) async -> Timeline<ScoresEntry> {
        Timeline(entries: entries(settings, Scores.read()), policy: .after(.now.addingTimeInterval(3 * 3600)))
    }
}

struct CountdownView: View {
    @Environment(\.skin) private var skin
    let entry: ScoresEntry
    var body: some View {
        if let board = entry.countdown, let target = board.target {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .top, spacing: 6) {
                    if skin.showsBadges {
                        if let tournament = board.tournament { CupMark(tournament.cup, height: 34).widgetAccentable() }
                        else if let item = board.item { ForEach(item.sides, id: \.name) { TeamPicture(name: $0.name, short: $0.short, entry: entry, size: 28) } }
                        Spacer(minLength: 0)
                        if let country = board.country { TeamPicture(name: country.name, short: country.short, entry: entry, size: 22) }
                    } else { Text(board.item?.competition ?? board.country?.name ?? "").font(.caption).foregroundStyle(.secondary).lineLimit(1) }
                }
                Spacer(minLength: 0)
                Left(board: board, target: target)
                Spacer(minLength: 0)
                let title = board.item?.shortTitle ?? board.tournament?.name ?? "", weight = skin.style == .minimal ? Font.Weight.regular : .semibold
                ViewThatFits(in: .horizontal) { Text(title).font(.callout.weight(weight)); Text(title).font(.caption.weight(weight)); Text(board.item?.codes ?? title).font(.callout.weight(weight)).minimumScaleFactor(0.65) }.lineLimit(1).fixedSize(horizontal: false, vertical: true)
                Text(board.item?.start(entry.date) ?? board.tournament?.dates ?? "").font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.75).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        } else { EmptyBoard(isOpenNeeded: false, words: entry.hasNoFollows ? nil : "Nothing to count down to yet") }
    }
}

/// Days and hours. In the last day, a clock that macOS keeps running by itself, or hours and then minutes where the widget is a picture and cannot run.
private struct Left: View {
    @Environment(\.skin) private var skin
    let board: CountdownBoard
    let target: Date
    var body: some View {
        if board.isOn { Text("On now").font(.title2.weight(.bold)).foregroundStyle(skin.accent).widgetAccentable() }
        else if board.item != nil, board.days == 0, !skin.isPicture {
            let clock = Text(timerInterval: board.now...target, countsDown: true).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            if isTiled { clock.font(.system(size: 23, weight: .bold, design: numbers)).foregroundStyle(PlateLook(skin).ink).padding(.horizontal, 9).padding(.vertical, 6).modifier(PlateBack(size: 20)).widgetAccentable() }
            else { clock.font(.system(size: 34, weight: skin.style == .minimal ? .thin : .bold)).widgetAccentable() }
        } else {
            HStack(alignment: isTiled ? .top : .firstTextBaseline, spacing: isTiled ? 8 : 5) {
                if board.item == nil || board.days > 0 { number(board.days, board.days == 1 ? "day" : "days") }
                if board.item != nil, board.days == 0, board.hours == 0 { number(board.minutes, "min") }
                else if board.item != nil { number(board.hours, isTiled ? "hrs" : "h", isSecond: board.days > 0) }
            }
            .accessibilityElement(children: .combine)
        }
    }
    private var isTiled: Bool { skin.style != .minimal && skin.style != .transparent }
    private var numbers: Font.Design { skin.style == .classic ? .serif : .rounded }
    @ViewBuilder private func number(_ value: Int, _ unit: String, isSecond: Bool = false) -> some View {
        if skin.hasPlates {
            VStack(alignment: .leading, spacing: 2) { Plates(value < 10 ? "0\(value)" : "\(value)", size: board.item != nil && board.days > 99 ? 19 : 24); Text(unit).font(.caption2).foregroundStyle(.secondary) }
        } else if isTiled {
            VStack(spacing: 0) {
                Text("\(value)").font(.system(size: 23, weight: .bold, design: .rounded)).monospacedDigit().contentTransition(.numericText(countsDown: true))
                Text(unit).font(.system(size: 9, weight: .semibold)).opacity(0.75)
            }
            .foregroundStyle(PlateLook(skin).ink).frame(minWidth: 46, minHeight: 44).padding(.horizontal, value > 99 ? 6 : 0).modifier(PlateBack(size: 23)).widgetAccentable()
        } else {
            let size: CGFloat = isSecond ? 24 : 46
            Text("\(value)").font(.system(size: size, weight: skin.style == .minimal ? .thin : .bold, design: skin.style == .minimal ? .default : .rounded)).monospacedDigit().contentTransition(.numericText(countsDown: true)).fixedSize().widgetAccentable()
            Text(unit).font(.caption).foregroundStyle(.secondary)
        }
    }
}

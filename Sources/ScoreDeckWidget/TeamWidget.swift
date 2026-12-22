import AppIntents
import ScoreDeckCore
import ScoreDeckUI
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
        AppIntentConfiguration(kind: "team", intent: ChooseTeam.self, provider: TeamScores()) { entry in TeamView(entry: entry).skinned(entry) }
            .configurationDisplayName("My team")
            .description("One team's score, next match, form, stars and ranking. Right-click it and choose Edit to pick the team and a style.")
            .supportedFamilies([.systemSmall, .systemMedium]).contentMarginsDisabled()
    }
}

struct TeamScores: AppIntentTimelineProvider {
    private func entries(_ settings: ChooseTeam, _ data: AppData, at dates: [Date]) -> [ScoresEntry] {
        let first = dates.first ?? .now, facts = TeamFacts(data, id: settings.team?.id, now: first), choice = Self.choice(settings, data)
        let boards = dates.map { WidgetBoard(data, now: $0, readAt: first, choice: choice) }
        let pictures = Pictures(data, boards, items: facts?.next ?? [], teams: [facts?.entry].compactMap { $0 }, folder: Scores.pictures)
        return boards.map { ScoresEntry(date: $0.now, board: $0, pictures: pictures, style: settings.style, theme: settings.theme, clear: settings.clear / 100, facts: facts) }
    }
    private static func choice(_ settings: ChooseTeam, _ data: AppData) -> WidgetChoice { WidgetChoice(only: [TeamFacts(data, id: settings.team?.id, now: .now)?.entry.id ?? ""]) }
    func placeholder(in context: Context) -> ScoresEntry { ScoresEntry() }
    func snapshot(for settings: ChooseTeam, in context: Context) async -> ScoresEntry { entries(settings, Scores.read(), at: [.now]).first ?? ScoresEntry() }
    func timeline(for settings: ChooseTeam, in context: Context) async -> Timeline<ScoresEntry> {
        let data = Scores.read(), now = Date.now, choice = Self.choice(settings, data)
        return Timeline(entries: entries(settings, data, at: WidgetBoard.moments(data, from: now, choice: choice)), policy: .after(WidgetBoard.nextReading(data, from: now, choice: choice)))
    }
}

struct TeamView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ScoresEntry
    var body: some View {
        if let facts = entry.facts { if family == .systemSmall { SmallTeam(entry: entry, facts: facts) } else { MediumTeam(entry: entry, facts: facts) } }
        else { EmptyBoard(isOpenNeeded: false) }
    }
}

/// The Classic board is dark green all day, so its stars always take their brighter night colours.
private struct WidgetStars: View {
    @Environment(\.skin) private var skin
    @Environment(\.colorScheme) private var scheme
    let facts: TeamFacts
    let size: CGFloat
    var body: some View { TitleStars(facts.stars, size: size).environment(\.colorScheme, skin.style == .classic && !skin.isPlain ? .dark : scheme).widgetAccentable() }
}

struct SmallTeam: View {
    @Environment(\.skin) private var skin
    let entry: ScoresEntry
    let facts: TeamFacts
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                TeamPicture(name: facts.entry.name, short: facts.entry.short, entry: entry, size: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(facts.entry.name).font(.callout.weight(.bold)).lineLimit(facts.stars.isEmpty ? 2 : 1).minimumScaleFactor(0.75)
                    WidgetStars(facts: facts, size: 9)
                }
            }
            Spacer(minLength: 0)
            if let item = entry.board.on.first {
                if case .session(let session) = item {
                    Text(session.meetingName).font(.callout.weight(.semibold)).lineLimit(2)
                    Text(session.name).font(.caption).foregroundStyle(.secondary)
                } else { Lines(item: item, entry: entry, size: 19, short: true) }
                Spacer(minLength: 0)
                if entry.board.freshness(item) == .old, !item.note.isEmpty { Text(item.note).font(.caption2).foregroundStyle(.secondary).lineLimit(1) } else { Age(item: item, board: entry.board) }
            } else if let item = facts.next.first(where: { $0.date > entry.date }) {
                Heading("Next up")
                Text(facts.rival(in: item)).font(skin.style == .minimal ? .title2.weight(.light) : .headline).lineLimit(2).minimumScaleFactor(0.7)
                Text(item.start(entry.date)).font(.caption.weight(.semibold)).foregroundStyle(skin.colour(item.sport)).lineLimit(1).minimumScaleFactor(0.75).widgetAccentable()
                if !facts.form.isEmpty { Spacer(minLength: 0); Form(results: facts.form) }
            } else if let tournament = facts.tournament {
                Heading("Next tournament")
                Text(tournament.name).font(.headline).lineLimit(2)
                Text(tournament.dates).font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.75)
                if !facts.form.isEmpty { Spacer(minLength: 0); Form(results: facts.form) }
            } else if let item = entry.board.latest {
                Heading("Latest result")
                Lines(item: item, entry: entry, size: 19, short: true)
            } else { Text("No fixtures yet").font(.caption).foregroundStyle(.secondary) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

struct MediumTeam: View {
    @Environment(\.skin) private var skin
    let entry: ScoresEntry
    let facts: TeamFacts
    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                TeamPicture(name: facts.entry.name, short: facts.entry.short, entry: entry, size: 42)
                Text(facts.entry.name).font(skin.style == .minimal ? .title2.weight(.light) : .headline).lineLimit(2).minimumScaleFactor(0.75)
                WidgetStars(facts: facts, size: 11)
                Spacer(minLength: 0)
                Form(results: facts.form)
            }
            .frame(width: 104, alignment: .leading).frame(maxHeight: .infinity, alignment: .topLeading)
            skin.line.frame(width: skin.hasPlates ? 1 : 0.5)
            VStack(alignment: .leading, spacing: 0) {
                let next = facts.next.filter { $0.date > entry.date }
                if let item = entry.board.on.first { PlayingRow(item: item, entry: entry, notes: true, isCompact: true) }
                else if let item = next.first { group("Next up", item) }
                else if let tournament = facts.tournament {
                    Heading("Next tournament")
                    Text(tournament.name).font(.callout.weight(.semibold)).padding(.top, 3)
                    Text(tournament.dates).font(.caption2).foregroundStyle(.secondary)
                } else if entry.board.latest == nil { Text("No fixtures yet").font(.caption).foregroundStyle(.secondary) }
                Spacer(minLength: 2)
                if let item = entry.board.latest { if entry.board.on.isEmpty { group("Latest result", item); Spacer(minLength: 2) } }
                else if entry.board.on.isEmpty, next.count > 1 { group("After that", next[1]); Spacer(minLength: 2) }
                if !facts.places.isEmpty { Rule(); Standing(places: facts.places).padding(.top, 4) }
                else if let tournament = facts.tournament, let days = tournament.days(entry.date), days > 0, !next.isEmpty {
                    Rule(); Text("\(tournament.name) in \(days) days").font(.caption.weight(.medium)).lineLimit(1).padding(.top, 6)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
    private func group(_ title: String, _ item: BoardItem) -> some View { VStack(alignment: .leading, spacing: 2) { Heading(title); RivalRow(item: item, entry: entry, facts: facts) } }
}

/// The other side only, because the widget is all about one team: "v France".
struct RivalRow: View {
    @Environment(\.skin) private var skin
    let item: BoardItem
    let entry: ScoresEntry
    let facts: TeamFacts
    /// A circuit's name as well would not fit.
    private var event: String { if case .session(let session) = item { session.name } else { item.competition } }
    var body: some View {
        HStack(spacing: 8) {
            if skin.showsBadges { ForEach(facts.rivals(in: item), id: \.name) { TeamPicture(name: $0.name, short: $0.short, entry: entry, size: 22) } }
            else { Capsule().fill(skin.colour(item.sport)).frame(width: 2.5, height: 26).widgetAccentable() }
            VStack(alignment: .leading, spacing: 1) {
                Text(facts.rival(in: item)).font(.callout).lineLimit(1).minimumScaleFactor(0.7)
                Text(item.outcome(for: facts.entry).map { $0 == .win ? "Won" : $0 == .loss ? "Lost" : "Drew" } ?? event).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 2)
            Text(item.isResult ? item.sides.map { "\($0.short) \($0.score ?? "")" }.joined(separator: "\n") : item.start(entry.date).replacing(", ", with: "\n"))
                .font(.caption2).monospacedDigit().multilineTextAlignment(.trailing).foregroundStyle(item.isResult ? .primary : .secondary).fixedSize()
        }
        // Names may shrink to fit the width, never because the widget is short.
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}

/// "Test 4   ODI 1   T20 2"
struct Standing: View {
    @Environment(\.skin) private var skin
    let places: [TeamFacts.Place]
    var body: some View {
        HStack(spacing: 12) {
            ForEach(places) { place in
                HStack(spacing: 5) {
                    Text(place.name).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    if skin.hasPlates { Plates("\(place.place)", size: 11) } else { Text("\(place.place)").font(.callout.weight(.bold)).monospacedDigit().foregroundStyle(skin.accent).widgetAccentable() }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// The last five results. Letters, not colour alone, say how each one went.
struct Form: View {
    @Environment(\.skin) private var skin
    let results: [Outcome]
    var body: some View {
        if !results.isEmpty {
            HStack(spacing: 3) {
                ForEach(Array(results.enumerated()), id: \.offset) { _, outcome in
                    Text(outcome.rawValue).font(.system(size: 9, weight: .heavy, design: .rounded)).fontWidth(.standard).foregroundStyle(isFilled ? AnyShapeStyle(.white) : AnyShapeStyle(outcome == .win ? skin.ink : skin.soft))
                        .frame(width: 16, height: 16).background(isFilled ? colour(outcome) : outcome == .win ? skin.ink.opacity(0.18) : .clear, in: .rect(cornerRadius: skin.hasPlates ? 2.5 : 8))
                        .overlay { if !isFilled { RoundedRectangle(cornerRadius: skin.hasPlates ? 2.5 : 8).strokeBorder(skin.line, lineWidth: 0.5) } }
                }
            }
            .accessibilityElement(children: .ignore).accessibilityLabel("Last \(results.count): " + results.map { $0 == .win ? "won" : $0 == .loss ? "lost" : "drew" }.joined(separator: ", "))
        }
    }
    private var isFilled: Bool { !skin.isPlain && skin.style != .minimal && skin.style != .classic }
    private func colour(_ outcome: Outcome) -> Color { Color(hex: outcome == .win ? "1F8A5B" : outcome == .loss ? "C22750" : "6F6880") }
}

extension TeamFacts {
    /// The other side, or both when this is a whole league.
    func rivals(in item: BoardItem) -> [Side] {
        guard entry.kind == .team else { return item.sides }
        let isMine: [Bool] = switch item {
        case .cricket(let match): match.teams.map { entry.isTeam($0.name) }
        case .football(let score): [score.match.home, score.match.away].map { Catalogue.club($0)?.id == entry.id }
        case .game(let score): [score.game.home, score.game.away].map { $0.team == entry.id }
        case .session: [false]
        }
        return zip(item.sides, isMine).filter { !$1 }.map(\.0)
    }
    /// "v Sri Lanka", because the widget already has the team's own name at the top.
    func rival(in item: BoardItem) -> String {
        if case .session = item { return item.title }
        let rivals = rivals(in: item)
        guard rivals.count == 1 else { return item.title }
        if case .game(let score) = item { return "v \((score.game.home.team == entry.id ? score.game.away : score.game.home).nick)" }
        // "India Women v South Africa Women" says it twice.
        return "v \(entry.isWomen ? rivals[0].name.replacing(" Women", with: "") : rivals[0].name)"
    }
}

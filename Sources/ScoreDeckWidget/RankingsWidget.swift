import AppIntents
import ScoreDeckCore
import ScoreDeckUI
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
        AppIntentConfiguration(kind: "rankings", intent: ChooseRankings.self, provider: Rankings()) { entry in RankingsBoard(entry: entry).skinned(entry) }
            .configurationDisplayName("ICC rankings")
            .description("The best Test, ODI or T20 sides, with the countries you follow picked out. Right-click it and choose Edit to pick one and a style.")
            .supportedFamilies([.systemMedium, .systemLarge]).contentMarginsDisabled()
    }
}

/// One ranking, ready to draw.
struct Ranking {
    let kind: RankKind
    let table: RankTable?
    /// The followed countries, as the table names them.
    let mine: Set<String>
    /// The top, with the last line given to a followed country that is further down.
    func rows(_ count: Int) -> [RankRow] {
        guard let table else { return [] }
        let top = Array(table.rows.prefix(count))
        guard !top.contains(where: { mine.contains($0.team) }), let own = table.rows.first(where: { mine.contains($0.team) }) else { return top }
        return top.dropLast() + [own]
    }
}

struct Rankings: AppIntentTimelineProvider {
    private func entry(_ settings: ChooseRankings) -> ScoresEntry {
        let data = Scores.read(), kind = settings.kind.kind, nations = data.following.map(\.entry).filter(\.isNation)
        let ranking = Ranking(kind: kind, table: data.rankings?.value[kind], mine: Set(nations.filter { $0.isWomen == kind.isWomens }.map(\.country)))
        return ScoresEntry(date: .now, pictures: Pictures(data, [], cricketers: ranking.rows(10).map(\.team), folder: Scores.pictures), style: settings.style, theme: settings.theme, clear: settings.clear / 100, ranking: ranking, hasNoFollows: nations.isEmpty)
    }
    func placeholder(in context: Context) -> ScoresEntry { ScoresEntry() }
    func snapshot(for settings: ChooseRankings, in context: Context) async -> ScoresEntry { entry(settings) }
    func timeline(for settings: ChooseRankings, in context: Context) async -> Timeline<ScoresEntry> { Timeline(entries: [entry(settings)], policy: .after(.now.addingTimeInterval(6 * 3600))) }
}

struct RankingsBoard: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.skin) private var skin
    let entry: ScoresEntry
    var body: some View {
        if let ranking = entry.ranking, let table = ranking.table {
            let isLarge = family == .systemLarge
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(ranking.kind.isWomens ? "Women's" : "Men's") \(ranking.kind.name) rankings").font(isLarge ? .headline : .caption.weight(.semibold)).foregroundStyle(isLarge ? .primary : .secondary).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 4)
                    Text("Rating").font(.caption2).foregroundStyle(.secondary)
                }
                Spacer(minLength: 3)
                ForEach(ranking.rows(isLarge ? 10 : 5)) { row in
                    let isMine = ranking.mine.contains(row.team)
                    HStack(spacing: 8) {
                        if skin.hasPlates { Plates("\(row.place)", size: isLarge ? 13 : 10.5).frame(width: isLarge ? 27 : 21, alignment: .trailing) }
                        else { Text("\(row.place)").font(.caption).foregroundStyle(isMine ? .primary : .secondary).frame(width: 18, alignment: .trailing) }
                        TeamPicture(name: row.team, short: String(row.team.prefix(3)).uppercased(), entry: entry, size: isLarge ? 22 : 17)
                        Text(row.team).lineLimit(1)
                        if row.climbed != 0 { Image(systemName: row.climbed > 0 ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill").font(.system(size: 7)).foregroundStyle(row.climbed > 0 ? skin.colour(.cricket) : skin.live).accessibilityLabel(row.climbed > 0 ? "Up \(row.climbed)" : "Down \(-row.climbed)") }
                        Spacer(minLength: 4)
                        Text("\(row.rating)").fontWeight(.semibold)
                    }
                    .font(isLarge && skin.style == .minimal ? .title3.weight(.light) : .callout).fontWeight(isMine ? .bold : nil).foregroundStyle(isMine ? skin.accent : skin.ink).monospacedDigit()
                    .padding(.horizontal, 5).padding(.vertical, isLarge && skin.style == .minimal ? 1.5 : isLarge ? 3 : 1)
                    .background { if isMine, skin.style != .minimal { RoundedRectangle(cornerRadius: skin.hasPlates ? 2 : 7).fill(skin.accent.opacity(0.14)) } }
                    .padding(.horizontal, -5).widgetAccentable(isMine).accessibilityElement(children: .combine)
                    Spacer(minLength: 0)
                }
                if isLarge, !table.date.isEmpty { Text("ICC list of \(table.date), from Wikipedia").font(.caption2).foregroundStyle(.secondary) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            VStack(spacing: 8) {
                CupMark(.globe, height: 40)
                Text(entry.hasNoFollows ? "Follow a national cricket team in ScoreDeck to load the rankings" : "Open ScoreDeck to load the rankings").font(.caption).multilineTextAlignment(.center).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

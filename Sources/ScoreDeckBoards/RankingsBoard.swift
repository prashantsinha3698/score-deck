import ScoreDeckCore
import ScoreDeckUI
import SwiftUI
import WidgetKit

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

struct RankingsBoard: View {
    @Environment(\.boardSize) private var family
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

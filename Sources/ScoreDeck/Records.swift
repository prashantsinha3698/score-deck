import ScoreDeckCore
import ScoreDeckUI
import SwiftUI

/// Every title a team has won: a shelf of cups, then the years.
struct HonoursView: View {
    @Environment(Store.self) private var store
    @Environment(\.accessibilityReduceMotion) private var still
    let entry: CatalogueEntry
    /// The cups are put on the shelf once each time the app runs.
    private static var seen = Set<String>()
    @State private var standing = 0
    var body: some View {
        let titles = store.data.honours.titles(of: entry)
        VStack(alignment: .leading, spacing: 14) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 104, maximum: 190), spacing: 0)], spacing: 18) {
                ForEach(Array(titles.enumerated()), id: \.element.id) { index, haul in cup(haul, isUp: index < standing) }
            }
            .padding(.top, 20).padding(.bottom, 14).padding(.horizontal, 14)
            .background { LinearGradient(colors: [Theme.marigold.opacity(0.1), .clear], startPoint: .top, endPoint: .bottom) }
            .background(Theme.card).clipShape(.rect(cornerRadius: 12)).overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.line) }
            Card {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(titles.enumerated()), id: \.element.id) { index, haul in
                        if index > 0 { Divider().padding(.vertical, 9) }
                        years(haul)
                    }
                }
            }
            Source(text: "Major titles up to \(date)")
        }
        .onAppear {
            let isNew = Self.seen.insert(entry.id).inserted
            guard isNew, !still else { standing = titles.count; return }
            Task { for index in 1...max(1, titles.count) { standing = index; try? await Task.sleep(for: .milliseconds(titles.count > 6 ? 60 : 110)) } }
        }
    }
    private var date: String { store.data.honours.checked.map { When.day($0, now: .distantPast) } ?? store.data.honours.date }
    private func cup(_ haul: Honours.Haul, isUp: Bool) -> some View {
        VStack(spacing: 7) {
            CupMark(haul.competition.cup, height: 76).offset(y: isUp ? 0 : 26).opacity(isUp ? 1 : 0).animation(still ? nil : .spring(duration: 0.5, bounce: 0.35), value: isUp)
                .frame(maxWidth: .infinity)
                // Neighbours touch, so these make one shelf along each row.
                .background(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 3).offset(y: 3) }
            Text("\(haul.years.count)").font(.system(.title2, design: .rounded).weight(.bold)).monospacedDigit().padding(.top, 2)
            Text(haul.competition.name).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center).lineLimit(2).padding(.horizontal, 4)
        }
        .frame(maxHeight: .infinity, alignment: .top).accessibilityElement(children: .ignore).accessibilityLabel("\(haul.competition.name), won \(haul.years.count) \(haul.years.count == 1 ? "time" : "times")")
    }
    private func years(_ haul: Honours.Haul) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text(haul.competition.name).fontWeight(.medium).frame(width: 178, alignment: .leading)
            Text(haul.years.map { $0.label + ($0.isShared ? " (shared)" : "") }.joined(separator: ",  ")).monospacedDigit().foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Where facts from Wikipedia came from, which its licence asks for.
private struct Source: View {
    let text: String
    var page: URL?
    var body: some View {
        HStack(spacing: 4) {
            Text("\(text).")
            if let page { Link("From Wikipedia", destination: page).pointerStyle(.link) } else { Text("From Wikipedia") }
            Link("(CC BY-SA)", destination: URL(string: "https://creativecommons.org/licenses/by-sa/4.0/")!).pointerStyle(.link)
        }
        .font(.caption).foregroundStyle(.secondary).tint(Theme.accent)
    }
}

/// A country's place in each of the ICC's lists. Choose one to see all of it.
struct RankingsView: View {
    @Environment(Store.self) private var store
    let entry: CatalogueEntry
    @State private var chosen: RankKind?
    @State private var showsAll = false
    var body: some View {
        let ranks = store.data.ranks(of: entry)
        if let open = ranks.first(where: { $0.kind == chosen }) ?? ranks.first(where: { $0.row != nil }) ?? ranks.first {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) { ForEach(ranks, id: \.kind) { rank in tile(rank.kind, rank.row, isOn: rank.kind == open.kind) } }
                table(open.table, open.row).id(open.kind).transition(.opacity)
                Source(text: "\(open.kind.name) ranking\(open.table.date.isEmpty ? "" : ", \(open.table.date)")", page: RankingsProvider.page(open.kind))
            }
        } else { EmptyNote(text: store.isRefreshing ? "Loading the rankings…" : "The rankings have not loaded yet.") }
    }
    private func tile(_ kind: RankKind, _ row: RankRow?, isOn: Bool) -> some View {
        Button { withAnimation(.snappy(duration: 0.25)) { chosen = kind; showsAll = false } } label: {
            VStack(alignment: .leading, spacing: 2) {
                HStack { Text(kind.name).font(.callout.weight(.semibold)).foregroundStyle(isOn ? AnyShapeStyle(Theme.field) : AnyShapeStyle(.secondary)); Spacer(minLength: 4); if let row { Climb(places: row.climbed) } }
                Text(row.map { "\($0.place)" } ?? "–").font(.system(size: 40, weight: .bold, design: .rounded)).monospacedDigit()
                Text(row.map { "\($0.rating) rating" } ?? "Not ranked").font(.caption).foregroundStyle(.secondary).monospacedDigit()
            }
            .padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .background(isOn ? AnyShapeStyle(LinearGradient(colors: [Theme.field.opacity(0.24), Theme.field.opacity(0.06)], startPoint: .topLeading, endPoint: .bottomTrailing)) : AnyShapeStyle(.clear))
            .background(Theme.card).clipShape(.rect(cornerRadius: 12)).overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(isOn ? AnyShapeStyle(Theme.field.opacity(0.7)) : AnyShapeStyle(Theme.line)) }
            .contentShape(.rect)
        }
        .buttonStyle(.plain).pointerStyle(.link)
        .accessibilityLabel("\(kind.name), \(row.map { "ranked \($0.place), rating \($0.rating)" } ?? "not ranked")").accessibilityAddTraits(isOn ? .isSelected : [])
    }
    private func table(_ table: RankTable, _ mine: RankRow?) -> some View {
        let top = max(12, min(20, mine?.place ?? 0)), rows = showsAll ? table.rows : Array(table.rows.prefix(top)), isFar = !showsAll && (mine?.place ?? 0) > top
        return Card {
            VStack(alignment: .leading, spacing: 10) {
                Grid(alignment: .trailing, horizontalSpacing: 18, verticalSpacing: 7) {
                    TableHeader(team: "Team", columns: ["Matches", "Points", "Rating"])
                    ForEach(rows + (isFar ? [mine!] : [])) { row in
                        let isMine = row == mine
                        GridRow {
                            HStack(spacing: 8) {
                                Text("\(row.place)").foregroundStyle(isMine ? .primary : .secondary).frame(width: 26, alignment: .trailing)
                                TeamBadge(badge: Badge(cricketer: row.team), short: String(row.team.prefix(3)).uppercased(), size: 22)
                                Text(row.team).lineLimit(1)
                                Climb(places: row.climbed)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading).marksRow(isMine)
                            Text("\(row.matches)").foregroundStyle(.secondary); Text("\(row.points)").foregroundStyle(.secondary)
                            Text("\(row.rating)").fontWeight(isMine ? .bold : .semibold).marksRow(isMine)
                        }
                        .fontWeight(isMine ? .bold : nil)
                    }
                }
                .monospacedDigit().showsMarkedRow(Theme.field)
                if table.rows.count > top { Button(showsAll ? "Show fewer" : "Show all \(table.rows.count)") { showsAll.toggle() }.buttonStyle(.plain).foregroundStyle(Theme.accent).pointerStyle(.link) }
            }
        }
    }
}

/// Places gained or lost since the last list.
struct Climb: View {
    let places: Int
    var body: some View {
        if places != 0 {
            HStack(spacing: 1) { Image(systemName: places > 0 ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill").font(.system(size: 7)); Text("\(abs(places))").font(.caption.weight(.semibold)).monospacedDigit() }
                .foregroundStyle(places > 0 ? Theme.field : Theme.hoop).accessibilityElement(children: .ignore).accessibilityLabel(places > 0 ? "up \(places)" : "down \(-places)")
        }
    }
}

/// The next tournament a country is in or could still reach.
struct NextTournament: View {
    @Environment(Store.self) private var store
    let entry: CatalogueEntry
    let tournament: Tournament
    var body: some View {
        HStack(spacing: 16) {
            CupMark(tournament.cup, height: 58)
            VStack(alignment: .leading, spacing: 4) {
                Text(isOn ? "On now" : "Next tournament").font(.caption.weight(.bold)).foregroundStyle(entry.sport.colour)
                Text(tournament.name).font(.title3.weight(.semibold)).lineLimit(1)
                HStack(spacing: 5) {
                    ForEach(tournament.hosts, id: \.self) { TeamBadge(badge: Badge(country: $0), short: String($0.prefix(3)).uppercased(), size: 17) }
                    Text(tournament.hosts.count > 2 ? tournament.dates : "\(tournament.hosts.formatted(.list(type: .and))), \(tournament.dates)").font(.callout).foregroundStyle(.secondary).lineLimit(1)
                }
                .help("In \(tournament.hosts.formatted(.list(type: .and)))")
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 4) {
                if let days = tournament.days(store.now), days > 0 {
                    HStack(alignment: .firstTextBaseline, spacing: 4) { Text("\(days)").font(.system(size: 30, weight: .bold, design: .rounded)).monospacedDigit().contentTransition(.numericText(countsDown: true)); Text(days == 1 ? "day" : "days").font(.callout).foregroundStyle(.secondary) }
                }
                if let place { Text(place.words).font(.caption.weight(.semibold)).padding(.horizontal, 8).padding(.vertical, 3).background(place.isIn ? entry.sport.colour.opacity(0.18) : Color.secondary.opacity(0.14), in: .capsule).fixedSize() }
            }
        }
        .padding(16)
        .background(LinearGradient(colors: [Theme.marigold.opacity(0.13), .clear], startPoint: .leading, endPoint: .trailing))
        .background(Theme.card).clipShape(.rect(cornerRadius: 14)).overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.line) }
        .accessibilityElement(children: .combine)
    }
    private var isOn: Bool { tournament.days(store.now).map { $0 <= 0 } ?? false }
    private var place: (words: String, isIn: Bool)? {
        switch tournament.place(of: entry) { case .host: ("Hosts", true); case .qualified: ("Qualified", true); case .open: ("Not qualified yet", false); case nil: nil }
    }
}

import ScoreDeckCore
import ScoreDeckUI
import SwiftUI

/// Where a team stands, and its car, which drives in along the bottom of the page's heading.
struct RacingHeader: View {
    @Environment(Store.self) private var store
    let team: F1Team
    var body: some View {
        if let table = store.data.f1Season?.value.constructors, let row = table.rows.first(where: { F1Team($0.name) == team }) {
            HStack(alignment: .top, spacing: 26) {
                item("P\(row.position)", "\(table.season) teams"); item(row.points, "points"); item(row.wins, row.wins == "1" ? "win" : "wins")
                if let gap = gap(table.rows, row) { item(gap.points, gap.words) }
            }
        }
    }
    private func item(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) { Text(value).font(.system(.title2, design: .rounded).weight(.bold)).monospacedDigit(); Text(label).font(.caption).foregroundStyle(.secondary).lineLimit(1) }.accessibilityElement(children: .combine)
    }
    /// To the team above, or from the leader to second place.
    private func gap(_ rows: [F1Standing], _ row: F1Standing) -> (points: String, words: String)? {
        guard let place = rows.firstIndex(of: row), let mine = Double(row.points), let other = rows.indices.contains(place == 0 ? 1 : place - 1) ? rows[place == 0 ? 1 : place - 1] : nil, let theirs = Double(other.points) else { return nil }
        let gap = abs(mine - theirs)
        return (gap == gap.rounded() ? "\(Int(gap))" : "\(gap)", place == 0 ? "ahead of \(other.name)" : gap == 0 ? "level with \(other.name)" : "behind \(other.name)")
    }
}

/// A strip of road. The car arrives when the page opens, and a click sends it round again.
struct RacingRoad: View {
    let colour: Color
    @State private var place = 0.0
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        GeometryReader { space in
            ZStack(alignment: .bottomLeading) {
                Rectangle().fill(Theme.plum.gradient).frame(height: 16)
                    .overlay { Line().stroke(Theme.cream.opacity(0.35), style: .init(lineWidth: 1.5, dash: [10, 12])).frame(height: 1.5) }
                Button { drive() } label: { RaceCar(colour: colour).frame(width: 100, height: 35).contentShape(.rect) }
                    .buttonStyle(.plain).pointerStyle(.link).accessibilityLabel("The team's car")
                    .offset(x: -110 + (still ? 1 : place) * (space.size.width - 20), y: -5)
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .frame(height: 42).clipped().onAppear { drive() }
    }
    private func drive() {
        guard !still else { return }
        place = 0
        withAnimation(.timingCurve(0.2, 0.6, 0.2, 1, duration: 1.9).delay(0.15)) { place = 1 }
    }
    private struct Line: Shape { func path(in box: CGRect) -> Path { var path = Path(); path.move(to: CGPoint(x: 0, y: box.midY)); path.addLine(to: CGPoint(x: box.maxX, y: box.midY)); return path } }
}

/// The team's drivers side by side. Click one for more.
struct RacingCrew: View {
    @Environment(Store.self) private var store
    let team: F1Team
    var body: some View {
        let names = store.data.crew(team, store.now)
        if !names.isEmpty {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) { ForEach(names, id: \.self) { name in DriverButton(name: name) { card(name) } } }
        }
    }
    private func card(_ name: String) -> some View {
        let driver = store.driver(name), season = store.data.f1Season?.value, standing = season?.drivers.row(name), result = season?.lastRace?.rows.first { $0.driver == name }, colour = Color(hex: team.colour)
        func row(showsNumber: Bool) -> some View { HStack(spacing: 14) {
            Portrait(url: driver?.photo, fallback: Portrait.initials(name), colour: colour, size: 72).overlay { Circle().strokeBorder(colour, lineWidth: 2.5) }
            VStack(alignment: .leading, spacing: 3) {
                Text(name).font(.headline).lineLimit(2).multilineTextAlignment(.leading)
                TitleStars(store.data.honours.stars(driver: name), size: 13)
                if let standing { Text("P\(standing.position), \(standing.points) \(standing.points == "1" ? "point" : "points")\(standing.wins == "0" ? "" : ", \(standing.wins) \(standing.wins == "1" ? "win" : "wins")")").font(.callout).monospacedDigit() }
                if let result { Text("Last race: \(Int(result.position) == nil ? result.outcome.lowercased() : "P\(result.position)")").font(.caption).foregroundStyle(.secondary) }
            }
            Spacer(minLength: 0)
            if showsNumber, let driver { Text("\(driver.number)").font(.system(size: 52, weight: .heavy, design: .rounded)).italic().foregroundStyle(colour.mix(with: .primary, by: 0.3)).fixedSize().accessibilityHidden(true) }
        } }
        return ViewThatFits(in: .horizontal) { row(showsNumber: true); row(showsNumber: false) }
        .padding(14).frame(maxHeight: .infinity)
        .background(Theme.card).clipShape(.rect(cornerRadius: 12)).overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.line) }
    }
}

/// Each race weekend opens to show its sessions.
struct RaceCalendar: View {
    @Environment(Store.self) private var store
    @State private var open: String?
    var body: some View {
        let weekends = store.weekends.filter { $0.end > store.now }
        if weekends.isEmpty { EmptyNote(text: "No races are left on the calendar.") }
        VStack(spacing: 8) {
            ForEach(weekends) { weekend in
                Fold(isOpen: $open.opens("\(weekend.id)")) {
                    TeamBadge(badge: Badge(country: weekend.country), short: weekend.country, size: 30)
                    VStack(alignment: .leading, spacing: 1) { Text(weekend.name).fontWeight(.medium); Text(weekend.circuit).font(.caption).foregroundStyle(.secondary) }
                    Spacer()
                    if let circuit = Circuit.named(weekend.circuit) { TrackOutline(circuit: circuit).frame(width: 46, height: 30) }
                    Text(When.day(weekend.sessions.last(where: \.isRace)?.start ?? weekend.start, now: store.now)).foregroundStyle(.secondary).monospacedDigit().frame(minWidth: 84, alignment: .trailing)
                } content: { SessionList(weekend: weekend) }
            }
        }
    }
}

import ScoreDeckCore
import ScoreDeckUI
import SwiftUI

/// Finds teams and leagues: a tab for each sport, and leagues that open to show their teams. A click follows or unfollows.
struct FollowPicker: View {
    @Binding var chosen: [Follow]
    @State private var words = ""
    @State private var sport = Sport.cricket
    @State private var open: String?
    /// The continent whose football teams are listed.
    @State private var continent = "UEFA"
    /// The last one followed, which gets a little confetti.
    @State private var cheered: String?
    /// For drawing the pages from a script.
    init(chosen: Binding<[Follow]>, sport: Sport = .cricket, open: String? = nil) { _chosen = chosen; _sport = State(initialValue: sport); _open = State(initialValue: open) }

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search", text: $words, prompt: Text("Search every team and league")).textFieldStyle(.plain).labelsHidden()
                if !words.isEmpty { Button("Clear", systemImage: "xmark.circle.fill") { words = "" }.labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(.secondary) }
            }
            .padding(.horizontal, 12).padding(.vertical, 8).background(Theme.card, in: .capsule).overlay { Capsule().strokeBorder(Theme.line) }
            if words.isEmpty {
                PageTabs(items: Sport.allCases.map { sport in .init(value: sport, title: sport.rawValue, symbol: sport.symbol, colour: sport.colour, count: count(sport)) }, selection: $sport, fills: true)
            }
            if !chosen.isEmpty { tray }
            ScrollView {
                VStack(spacing: 8) {
                    if !words.isEmpty { results } else {
                        switch sport {
                        case .cricket: nations; ForEach(leagues) { league($0) }
                        case .football: countries; ForEach(leagues) { league($0) }
                        case .basketball: ForEach(leagues) { league($0) }
                        case .formula1: formula1
                        }
                    }
                }
                .padding(.bottom, 14)
            }
            .scrollIndicators(.automatic)
        }
        .padding([.top, .horizontal], 16).background(Theme.background).tint(Theme.accent)
        // One league needs no list to choose from.
        .onChange(of: sport) { open = sport == .basketball ? "basketball/nba" : nil }
    }

    // MARK: Parts

    private var leagues: [CatalogueEntry] { Catalogue.all.filter { $0.sport == sport && $0.kind == .league } }
    private func count(_ sport: Sport) -> Int { chosen.count { Catalogue.entry($0.id)?.sport == sport } }
    private func isChosen(_ entry: CatalogueEntry) -> Bool { chosen.contains { $0.id == entry.id } }
    private func toggle(_ entry: CatalogueEntry) {
        withAnimation(.spring(duration: 0.3, bounce: 0.3)) {
            if isChosen(entry) { chosen.removeAll { $0.id == entry.id }; cheered = nil } else { chosen.append(Follow(entry)); cheered = entry.id }
        }
    }

    /// Everything chosen, so nothing is lost inside a closed league. A click takes one out.
    private var tray: some View {
        HStack(spacing: 10) {
            Text("Following").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            ScrollView(.horizontal) {
                HStack(spacing: 6) { ForEach(chosen.compactMap { Catalogue.entry($0.id) }) { entry in TrayBadge(entry: entry) { toggle(entry) } } }.padding(.vertical, 2)
            }
            .scrollIndicators(.never)
        }
    }

    private var nations: some View {
        let men = Catalogue.all.filter { $0.isNation && !$0.isWomen }
        return Fold(isOpen: $open.opens("nations")) {
            Image(systemName: "globe.asia.australia.fill").font(.title2).foregroundStyle(Theme.field).frame(width: 34, height: 34)
            title("National teams", "\(men.count) countries, men and women")
            picked(Catalogue.all.filter(\.isNation))
        } content: {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 215), spacing: 8)], spacing: 8) {
                ForEach(men) { country($0) }
            }
        }
    }
    private func country(_ team: CatalogueEntry) -> some View {
        HStack(spacing: 8) {
            EntryBadge(entry: team, size: 28)
            Text(team.name).lineLimit(1).minimumScaleFactor(0.7).help(team.name)
            Spacer(minLength: 2)
            chip("Men", team)
            if let women = Catalogue.entry(team.id + "-women") { chip("Women", women) }
        }
        .padding(8).background(.quaternary.opacity(0.3), in: .rect(cornerRadius: 10))
    }
    /// Two hundred football teams, a continent at a time.
    private var countries: some View {
        let all = Catalogue.all.filter(\.isFootballNation)
        return Fold(isOpen: $open.opens("countries")) {
            Image(systemName: "globe.europe.africa.fill").font(.title2).foregroundStyle(Theme.sky).frame(width: 34, height: 34)
            title("National teams", "\(all.count { !$0.isWomen }) countries, men and women")
            picked(all)
        } content: {
            VStack(spacing: 10) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 6)], spacing: 6) {
                    ForEach(Catalogue.confederations, id: \.code) { place in
                        let isOn = place.code == continent
                        Button { withAnimation(.snappy(duration: 0.2)) { continent = place.code } } label: {
                            Text(place.name).font(.callout.weight(isOn ? .semibold : .regular)).lineLimit(1).minimumScaleFactor(0.8).padding(.horizontal, 8).padding(.vertical, 5).frame(maxWidth: .infinity)
                                .foregroundStyle(isOn ? AnyShapeStyle(Theme.sky) : AnyShapeStyle(.primary)).background(isOn ? AnyShapeStyle(Theme.sky.opacity(0.16)) : AnyShapeStyle(.quaternary.opacity(0.3)), in: .capsule).contentShape(.capsule)
                        }
                        .buttonStyle(.plain).pointerStyle(.link).accessibilityAddTraits(isOn ? .isSelected : [])
                    }
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 215), spacing: 8)], spacing: 8) { ForEach(Catalogue.footballNations(in: continent).sorted { $0.name.localizedCompare($1.name) == .orderedAscending }) { country($0) } }
            }
        }
    }
    private func chip(_ text: String, _ entry: CatalogueEntry) -> some View {
        let isOn = isChosen(entry)
        return Button { toggle(entry) } label: {
            Text(text).font(.caption.weight(isOn ? .semibold : .regular)).padding(.horizontal, 8).padding(.vertical, 4).fixedSize()
                .foregroundStyle(isOn ? AnyShapeStyle(.white) : AnyShapeStyle(.primary)).background(isOn ? AnyShapeStyle(Theme.six) : AnyShapeStyle(.quaternary.opacity(0.6)), in: .capsule)
        }
        .buttonStyle(.plain).pointerStyle(.link).modifier(Cheer(isOn: cheered == entry.id)).accessibilityLabel(entry.name).accessibilityAddTraits(isOn ? .isSelected : [])
    }

    @ViewBuilder private func league(_ league: CatalogueEntry) -> some View {
        let teams = Catalogue.all.filter { $0.league == league.id }
        let follow = FollowButton(isOn: isChosen(league), name: league.name) { toggle(league) }.modifier(Cheer(isOn: cheered == league.id))
        if teams.isEmpty {
            // The Champions League's clubs are in their own leagues.
            HStack(spacing: 10) { Color.clear.frame(width: 12, height: 1); EntryBadge(entry: league, size: 34); title(league.name, "Clubs are under their own leagues"); Spacer(minLength: 0); follow }
                .padding(.horizontal, 12).padding(.vertical, 9).background(Theme.card, in: .rect(cornerRadius: 12)).overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.line) }
        } else {
        Fold(isOpen: $open.opens(league.id)) {
            EntryBadge(entry: league, size: 34)
            title(league.name, "\(teams.count) teams" + (league.sport == .football ? " · \(league.about.replacing("Football league, ", with: ""))" : ""))
            picked(teams)
        } extra: { follow } content: {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)], spacing: 8) { ForEach(teams) { team in TeamTile(entry: team, isOn: isChosen(team)) { toggle(team) }.modifier(Cheer(isOn: cheered == team.id)) } }
        }
        }
    }
    private func title(_ name: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 1) { Text(name).fontWeight(.medium).lineLimit(1); Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
    }
    /// The badges chosen inside a closed section.
    @ViewBuilder private func picked(_ entries: [CatalogueEntry]) -> some View {
        let mine = entries.filter(isChosen)
        if !mine.isEmpty {
            HStack(spacing: -4) { ForEach(mine.prefix(4)) { EntryBadge(entry: $0, size: 20) } }
            if mine.count > 4 { Text("+\(mine.count - 4)").font(.caption).foregroundStyle(.secondary) }
        }
    }

    private var formula1: some View {
        let f1 = Catalogue.formula1
        return Card {
            VStack(spacing: 14) {
                Image(systemName: "flag.checkered").font(.system(size: 44)).foregroundStyle(Theme.sun).symbolEffect(.bounce, value: isChosen(f1))
                VStack(spacing: 2) { Text("Formula 1").font(.title2.weight(.semibold)); Text("Every race, sprint and qualifying session, with both championships.").foregroundStyle(.secondary) }
                FollowButton(isOn: isChosen(f1), name: f1.name) { toggle(f1) }.controlSize(.large).modifier(Cheer(isOn: cheered == f1.id))
                Divider()
                Text("Or follow a team. It brings every session too, with its own page and its drivers at the notch.").font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)], spacing: 8) { ForEach(Catalogue.racingTeams) { team in TeamTile(entry: team, isOn: isChosen(team)) { toggle(team) }.modifier(Cheer(isOn: cheered == team.id)) } }
                Text("Choose a favourite driver in Settings, Notch.").font(.caption).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder private var results: some View {
        let found = Catalogue.search(words)
        if found.isEmpty {
            ContentUnavailableView("No team called “\(words)”", systemImage: "magnifyingglass", description: Text("ScoreDeck covers 15 cricket nations, 12 T20 leagues, 217 football nations, 10 football leagues and their clubs, the NBA, and Formula 1 and its teams."))
        } else {
            VStack(spacing: 0) {
                ForEach(Array(found.prefix(60).enumerated()), id: \.element.id) { index, entry in
                    if index > 0 { Divider() }
                    HStack(spacing: 10) {
                        EntryBadge(entry: entry, size: 28)
                        title(entry.name, entry.about)
                        Spacer(minLength: 0)
                        FollowButton(isOn: isChosen(entry), name: entry.name) { toggle(entry) }.modifier(Cheer(isOn: cheered == entry.id))
                    }
                    .padding(.vertical, 7)
                }
            }
            .padding(.horizontal, 12).background(Theme.card, in: .rect(cornerRadius: 12)).overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.line) }
        }
    }
}

struct FollowButton: View {
    let isOn: Bool
    let name: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Label(isOn ? "Following" : "Follow", systemImage: isOn ? "checkmark" : "plus").font(.callout.weight(.medium)).contentTransition(.symbolEffect(.replace)).fixedSize()
                .padding(.horizontal, 10).padding(.vertical, 5)
                .foregroundStyle(isOn ? AnyShapeStyle(.white) : AnyShapeStyle(Theme.accent)).background(isOn ? AnyShapeStyle(Theme.six) : AnyShapeStyle(Theme.accent.opacity(0.14)), in: .capsule)
        }
        .buttonStyle(.plain).pointerStyle(.link).accessibilityLabel(isOn ? "Stop following \(name)" : "Follow \(name)")
    }
}

private struct TeamTile: View {
    let entry: CatalogueEntry
    let isOn: Bool
    let action: () -> Void
    @State private var hovering = false
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                EntryBadge(entry: entry, size: 30).scaleEffect(hovering && !still ? 1.12 : 1)
                // The league's heading already says these are women's teams.
                Text(entry.name.replacing(" Women", with: "")).font(.callout).lineLimit(2).multilineTextAlignment(.leading).minimumScaleFactor(0.85)
                Spacer(minLength: 0)
                if isOn { Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.accent).transition(.scale.combined(with: .opacity)) }
            }
            .padding(.horizontal, 8).frame(height: 46)
            .background(isOn ? AnyShapeStyle(Theme.accent.opacity(0.14)) : AnyShapeStyle(.quaternary.opacity(hovering ? 0.6 : 0.3)), in: .rect(cornerRadius: 10))
            .overlay { if isOn { RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.accent.opacity(0.6)) } }
            .contentShape(.rect)
        }
        .buttonStyle(.plain).pointerStyle(.link).onHover { inside in withAnimation(.spring(duration: 0.25, bounce: 0.4)) { hovering = inside } }
        .help(entry.name).accessibilityLabel(entry.name).accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

private struct TrayBadge: View {
    let entry: CatalogueEntry
    let remove: () -> Void
    @State private var hovering = false
    var body: some View {
        Button(action: remove) {
            EntryBadge(entry: entry, size: 26).opacity(hovering ? 0.35 : 1)
                .overlay { if hovering { Image(systemName: "xmark").font(.caption.weight(.bold)) } }
                // Men and women share a flag.
                .overlay(alignment: .bottomTrailing) { if entry.isWomen, !hovering { Text("W").font(.system(size: 8, weight: .heavy)).foregroundStyle(.white).frame(width: 12, height: 12).background(Theme.six, in: .circle).offset(x: 3, y: 2) } }
        }
        .buttonStyle(.plain).onHover { hovering = $0 }.help("Stop following \(entry.name)").accessibilityLabel("Stop following \(entry.name)")
        .transition(.scale.combined(with: .opacity))
    }
}

/// A small burst of confetti around something just followed.
private struct Cheer: ViewModifier {
    let isOn: Bool
    @Environment(\.accessibilityReduceMotion) private var still
    func body(content: Content) -> some View {
        content.zIndex(isOn ? 1 : 0).overlay { if isOn, !still { Confetti().frame(width: 300, height: 200).scaleEffect(0.5).frame(width: 0, height: 0).allowsHitTesting(false) } }
    }
}

struct EntryBadge: View {
    @Environment(Store.self) private var store
    let entry: CatalogueEntry
    var size: CGFloat = 24
    var body: some View {
        if entry.kind == .sport { Image(systemName: entry.sport.symbol).font(.system(size: size * 0.62)).foregroundStyle(entry.sport.colour).frame(width: size, height: size).accessibilityHidden(true) }
        else { TeamBadge(badge: store.badge(entry), short: entry.short, size: size) }
    }
}

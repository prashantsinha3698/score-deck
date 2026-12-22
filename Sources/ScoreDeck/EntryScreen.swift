import ScoreDeckCore
import ScoreDeckUI
import SwiftUI

/// Everything about one followed team or league.
struct EntryScreen: View {
    @Environment(Store.self) private var store
    let entry: CatalogueEntry
    @State var tab = PageTab.fixtures
    var body: some View {
        let all = store.matches(of: entry), on = all.filter(store.isOn), next = all.filter(store.isNext), done = Array(all.filter(\.isResult).reversed())
        let stories = store.showsNews ? store.data.stories(store.now).filter { $0.about.contains(entry.id) } : []
        Page {
            EntryHeader(entry: entry, results: done)
            SourceNotice(lanes: [], providers: entry.isFootballNation ? [] : store.neededKeys.filter { $0.sport == entry.sport })
            if let racing { RacingCrew(team: racing) }
            if !on.isEmpty { LiveCards(items: on) } else if let first = next.first { NextUp(item: first) }
            if let tournament = Tournament.next(for: entry, store.now) { NextTournament(entry: entry, tournament: tournament) }
            VStack(alignment: .leading, spacing: 14) {
                PageTabs(items: [.init(value: .fixtures, title: racing == nil ? "Fixtures" : "Calendar", symbol: "calendar", colour: entry.sport.colour), .init(value: .results, title: racing == nil ? "Results" : "Last race", symbol: "checkmark.seal", colour: entry.sport.colour)]
                         + (hasTable ? [.init(value: .tables, title: racing != nil ? "Championship" : entry.isFootballNation ? "Group" : "Table", symbol: "list.number", colour: entry.sport.colour)] : [])
                         + (entry.isNation ? [.init(value: .rankings, title: "Rankings", symbol: "trophy", colour: entry.sport.colour)] : [])
                         + (hasHonours ? [.init(value: .honours, title: "Honours", symbol: "star", colour: entry.sport.colour)] : [])
                         + (stories.isEmpty ? [] : [.init(value: .news, title: "News", symbol: "newspaper", colour: entry.sport.colour, count: stories.count { $0.published > store.now.addingTimeInterval(-86400) })]), selection: $tab)
                switch tab {
                case .tables where hasTable: table
                case .rankings where entry.isNation: RankingsView(entry: entry)
                case .honours where hasHonours: HonoursView(entry: entry)
                case .results where racing != nil: lastRace
                case .news where !stories.isEmpty: StoryDays(stories: Array(stories.prefix(20)), showsBadge: entry.kind == .league)
                case .results: if done.isEmpty { EmptyNote(text: store.isRefreshing ? "Loading results…" : "No recent results.") } else { DayList(items: Array(done.prefix(20))) }
                case .fixtures where racing != nil: RaceCalendar()
                default: if next.isEmpty { EmptyNote(text: store.isRefreshing ? "Loading fixtures…" : entry.isFootballNation ? (store.usesESPN ? "No fixtures have been announced." : "National teams' fixtures come from ESPN, which is off in Settings, Sources.") : "No fixtures yet.") } else { DayList(items: Array(next.prefix(20))) }
                }
            }
        }
    }
    private var racing: F1Team? { F1Team(entry) }
    @ViewBuilder private var lastRace: some View {
        if let race = store.data.f1Season?.value.lastRace { Section(title: race.name, note: When.day(race.date, now: store.now)) { RaceTable(race: race) } } else { EmptyNote(text: "The last race has not loaded yet.") }
    }
    private var hasHonours: Bool { !store.data.honours.titles(of: entry).isEmpty }
    private var group: (cup: String, table: GroupTable, fetched: Date)? { store.data.group(of: entry, store.now) }
    private var league: CatalogueEntry? { entry.kind == .league ? entry : entry.league.flatMap(Catalogue.entry) }
    private var hasTable: Bool {
        if racing != nil { return store.data.f1Season != nil }
        if entry.isFootballNation { return group != nil }
        guard let league else { return false }
        if entry.sport == .basketball { return store.data.gameTables?[league.id]?.value.isEmpty == false }
        return league.code.map { store.data.footballTables[$0] != nil } ?? (store.data.cricketTables[league.id]?.value.rows.isEmpty == false)
    }
    @ViewBuilder private var table: some View {
        if racing != nil, let season = store.data.f1Season?.value {
            Section(title: "\(season.constructors.season) constructors", note: "After round \(season.constructors.round)") { TitleRace(rows: season.constructors.rows, isTeams: true); StandingsTable(rows: season.constructors.rows) }
        } else if let group {
            Section(title: "\(group.cup), \(group.table.name)") { Card { LeagueTable(rows: group.table.rows, open: entry) } }
            Text(When.ago(group.fetched, now: store.now)).font(.caption).foregroundStyle(.secondary)
        } else if let league, let table = store.data.gameTables?[league.id] {
            // A team's own conference, or both on the league's page.
            let groups = Dictionary(grouping: table.value, by: \.group).sorted { $0.key < $1.key }.filter { entry.group == nil || entry.group == $0.key }
            ForEach(groups, id: \.key) { group, rows in Section(title: "\(group) Conference") { Card { GameTable(rows: rows, open: entry) } } }
            Text(When.ago(table.fetchedAt, now: store.now)).font(.caption).foregroundStyle(.secondary)
        } else if let league, let code = league.code, let rows = store.data.footballTables[code] {
            Card { LeagueTable(rows: rows.value, open: entry) }
            Text(When.ago(rows.fetchedAt, now: store.now)).font(.caption).foregroundStyle(.secondary)
        } else if let league, let table = store.data.cricketTables[league.id] {
            Card { CricketLeagueTable(rows: table.value.rows, open: entry) }
            Text(table.value.end > store.now ? When.ago(table.fetchedAt, now: store.now) : "Season over").font(.caption).foregroundStyle(.secondary)
        }
    }
}

private struct EntryHeader: View {
    @Environment(Store.self) private var store
    @Environment(\.accessibilityReduceMotion) private var still
    let entry: CatalogueEntry
    let results: [BoardItem]
    @State private var arrived = false
    @State private var starsUp = 0
    @State private var hasNewStar = false
    private var stars: [Honours.Stars] { store.data.honours.stars(of: entry) }
    /// They land one by one after the badge. One won since this page was last open brings confetti.
    private func raiseStars() async {
        let count = stars.reduce(0) { $0 + $1.years.count }, key = "starsSeen", seen = UserDefaults.standard.dictionary(forKey: key) as? [String: Int] ?? [:]
        guard count > 0 else { return }
        try? await Task.sleep(for: .milliseconds(starsUp == 0 ? 280 : 0))
        for place in starsUp..<max(starsUp, TitleStars.drawn(stars)) {
            withAnimation(.spring(duration: 0.4, bounce: 0.55)) { starsUp = place + 1 }
            try? await Task.sleep(for: .milliseconds(90))
        }
        hasNewStar = seen[entry.id].map { $0 < count } ?? false
        if seen[entry.id] != count { UserDefaults.standard.set(seen.merging([entry.id: count]) { $1 }, forKey: key) }
    }
    var body: some View {
        @Bindable var store = store
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 18) {
                EntryBadge(entry: entry, size: 78).scaleEffect(arrived || still ? 1 : 0.6).rotationEffect(.degrees(arrived || still ? 0 : -10))
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 10) {
                        Text(entry.name).font(.system(.largeTitle, design: .rounded).weight(.bold)).lineLimit(2).minimumScaleFactor(0.7)
                        TitleStars(stars, size: 17, shown: still ? .max : starsUp)
                            .overlay { if hasNewStar, !still { Confetti().frame(width: 300, height: 200).scaleEffect(0.6).frame(width: 0, height: 0).allowsHitTesting(false) } }
                    }
                    Text(entry.about).foregroundStyle(.secondary)
                    if !form.isEmpty { FormDots(results: form).padding(.top, 4) }
                }
                Spacer(minLength: 0)
                if let follow = $store.follows.first(where: { $0.wrappedValue.id == entry.id }) {
                    Menu {
                        Toggle("Show on Overview", isOn: follow.overview)
                        Toggle("Show at the notch", isOn: follow.notch)
                        Toggle(racing == nil ? "Remind me before matches" : "Remind me before races", isOn: follow.reminders)
                        Divider()
                        Button("Stop following", systemImage: "minus.circle", role: .destructive) { store.follows.removeAll { $0.id == entry.id } }
                    } label: { Label("Options", systemImage: "slider.horizontal.3") }
                        .menuStyle(.button).buttonStyle(.bordered).fixedSize().frame(maxHeight: .infinity, alignment: .top)
                }
            }
            if let racing { RacingHeader(team: racing).padding(.leading, 96) }
        }
        .padding(20).padding(.bottom, racing == nil ? 0 : 36).fixedSize(horizontal: false, vertical: true)
        .overlay(alignment: .bottom) { if racing != nil { RacingRoad(colour: colour) } }
        .background {
            ZStack(alignment: .trailing) {
                LinearGradient(colors: [colour.opacity(0.28), colour.opacity(0.04)], startPoint: .topLeading, endPoint: .bottomTrailing)
                // A league's logo sits on a tile, which would look like a box here.
                if entry.kind == .team, racing == nil { EntryBadge(entry: entry, size: 230).opacity(0.1).rotationEffect(.degrees(-12)).offset(x: 10) }
            }
        }
        .background(Theme.card).clipShape(.rect(cornerRadius: 16)).overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.line) }
        .onAppear { withAnimation(.spring(duration: 0.6, bounce: 0.5)) { arrived = true } }
        .task(id: stars.map(\.years.count)) { await raiseStars() }
    }
    private var racing: F1Team? { F1Team(entry) }
    private var colour: Color { racing.map { Color(hex: $0.colour) } ?? entry.sport.colour }
    private var form: [(item: BoardItem, outcome: Outcome)] { results.compactMap { item in item.outcome(for: entry).map { (item, $0) } }.prefix(5).reversed() }
}

/// The last five results, oldest first. Click one for its scorecard.
private struct FormDots: View {
    @Environment(Store.self) private var store
    let results: [(item: BoardItem, outcome: Outcome)]
    var body: some View {
        HStack(spacing: 5) {
            Text("Form").font(.caption).foregroundStyle(.secondary)
            ForEach(results, id: \.item.id) { item, outcome in
                Button { if let route = item.route { store.path = [route] } } label: {
                    Text(outcome.rawValue).font(.system(size: 11, weight: .heavy, design: .rounded)).foregroundStyle(.white).frame(width: 22, height: 22)
                        .background(outcome == .win ? Color(hex: "1F8A5B") : outcome == .loss ? Color(hex: "C22750") : Color(hex: "6F6880"), in: .circle)
                }
                .buttonStyle(.plain).pointerStyle(.link).help(words(item)).accessibilityLabel("\(outcome == .win ? "Won" : outcome == .loss ? "Lost" : "Drew"), \(words(item))")
            }
        }
    }
    private func words(_ item: BoardItem) -> String {
        switch item {
        case .cricket(let match): "\(match.teams.map(\.name).joined(separator: " v ")), \(match.status)"
        case .football(let score): "\(score.match.home.name) \(score.home ?? 0) – \(score.away ?? 0) \(score.match.away.name)"
        case .game(let score): "\(score.game.home.name) \(score.game.home.score ?? 0) – \(score.game.away.score ?? 0) \(score.game.away.name)"
        case .session: ""
        }
    }
}

/// The next match, with the time left ticking down.
struct NextUp: View {
    @Environment(Store.self) private var store
    let item: BoardItem
    @State private var hovering = false
    var body: some View {
        if let route = item.route { Button { store.path = [route] } label: { card }.buttonStyle(.plain).pointerStyle(.link).onHover { hovering = $0 } } else { card }
    }
    private var card: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 18) { Official(item.sport); words; Spacer(minLength: 12); Countdown(to: item.date) }
            VStack(alignment: .leading, spacing: 14) { HStack(spacing: 18) { Official(item.sport); words; Spacer(minLength: 0) }; Countdown(to: item.date) }
        }
        .padding(16)
        .background(LinearGradient(colors: [item.sport.colour.opacity(0.22), Theme.accent.opacity(0.1)], startPoint: .leading, endPoint: .trailing))
        .background(Theme.card).clipShape(.rect(cornerRadius: 14)).overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(hovering ? AnyShapeStyle(item.sport.colour.opacity(0.7)) : AnyShapeStyle(Theme.line)) }
        .contentShape(.rect)
    }
    private var words: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Next up").font(.caption.weight(.bold)).foregroundStyle(item.sport.colour)
            HStack(spacing: 8) {
                ForEach(Array(sides.enumerated()), id: \.offset) { index, side in
                    if index > 0 { Text("v").foregroundStyle(.secondary) }
                    TeamBadge(badge: side.badge, short: side.short, size: 30)
                    Text(side.name).font(.title3.weight(.semibold)).lineLimit(1)
                }
            }
            Text("\(detail) · \(item.isTimeKnown ? When.full(item.date, now: store.now) : "\(When.day(item.date, now: store.now)), time TBC")").font(.callout).foregroundStyle(.secondary).lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }
    private var detail: String { switch item { case .cricket(let match): match.title; case .football(let score): score.match.competition; case .game(let score): score.game.note.isEmpty ? Catalogue.entry(score.game.league)?.name ?? "" : score.game.note; case .session(let session): session.name } }
    private var sides: [(name: String, short: String, badge: Badge)] {
        switch item {
        case .cricket(let match): match.teams.map { ($0.name, $0.short, store.badge($0)) }
        case .football(let score): [score.match.home, score.match.away].map { ($0.name, $0.short, store.badge($0)) }
        case .game(let score): [score.game.home, score.game.away].map { ($0.nick, $0.short, Badge($0)) }
        case .session(let session): [(session.meetingName, session.country, Badge(country: session.country))]
        }
    }
}

/// Days, hours, minutes and seconds on scoreboard tiles.
struct Countdown: View {
    let to: Date
    @Environment(\.accessibilityReduceMotion) private var still
    init(to: Date) { self.to = to }
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let left = max(0, Int(to.timeIntervalSince(context.date).rounded(.up)))
            HStack(spacing: 5) {
                if left >= 86400 { tile(left / 86400, "days") }
                tile(left / 3600 % 24, "hrs"); tile(left / 60 % 60, "min")
                // Seconds matter only on the day.
                if left < 86400 { tile(left % 60, "sec") }
            }
            // Rolling the digits every second redraws the whole page and costs about 30% of a processor core.
            .animation(still ? nil : .snappy(duration: 0.3), value: left / 60)
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("Starts \(When.until(to, now: .now))")
    }
    private func tile(_ number: Int, _ unit: String) -> some View {
        VStack(spacing: 0) {
            Text(String(format: "%02d", number)).font(.system(size: 22, weight: .bold, design: .rounded)).monospacedDigit().contentTransition(.numericText(countsDown: true))
            Text(unit).font(.system(size: 9, weight: .semibold)).opacity(0.7)
        }
        .foregroundStyle(Theme.cream).frame(width: 46, height: 46).background(Theme.plum.gradient, in: .rect(cornerRadius: 9)).overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(.white.opacity(0.12)) }
    }
}

import ScoreDeckCore
import ScoreDeckUI
import SwiftUI

enum Screen: String, CaseIterable, Identifiable {
    case overview = "Overview", cricket = "Cricket", football = "Football", basketball = "Basketball", formula1 = "Formula 1", news = "News"
    // The sidebar selection is a Screen, so the row identity must be one too.
    var id: Self { self }
    var symbol: String { switch self { case .overview: "square.grid.2x2"; case .cricket: Sport.cricket.symbol; case .football: Sport.football.symbol; case .basketball: Sport.basketball.symbol; case .formula1: Sport.formula1.symbol; case .news: "newspaper" } }
    var sport: Sport? { switch self { case .overview, .news: nil; case .cricket: .cricket; case .football: .football; case .basketball: .basketball; case .formula1: .formula1 } }
    /// Overview, the sports that something is followed in, and News.
    @MainActor static func shown(_ store: Store) -> [Screen] { allCases.filter { $0 == .news ? store.showsNews && !store.follows.isEmpty : $0.sport.map(store.data.follows) ?? true } }
    var colour: Color { switch self { case .overview: Theme.accent; case .cricket: Sport.cricket.colour; case .football: Sport.football.colour; case .basketball: Sport.basketball.colour; case .formula1: Sport.formula1.colour; case .news: Theme.ball } }
}

/// What the sidebar can select: a main page, or one team or league by its catalogue id.
enum Place: RawRepresentable, Hashable {
    case screen(Screen), entry(String)
    init?(rawValue: String) { self = Screen(rawValue: rawValue).map(Place.screen) ?? .entry(rawValue) }
    var rawValue: String { switch self { case .screen(let screen): screen.rawValue; case .entry(let id): id } }
    /// The page whose colours and shortcuts apply.
    var entry: CatalogueEntry? { if case .entry(let id) = self { Catalogue.entry(id) } else { nil } }
    @MainActor func isShown(_ store: Store) -> Bool { switch self { case .screen(let screen): Screen.shown(store).contains(screen); case .entry(let id): store.follows.contains { $0.id == id } && entry != nil } }
}

struct MainWindow: View {
    @Environment(Store.self) private var store
    @AppStorage("screen") private var place = Place.screen(.overview)
    @AppStorage("cricketOpen") private var cricketOpen = true
    @AppStorage("footballOpen") private var footballOpen = true
    @AppStorage("basketballOpen") private var basketballOpen = true
    @State private var columns = NavigationSplitViewVisibility.automatic
    var body: some View {
        @Bindable var store = store
        NavigationSplitView(columnVisibility: $columns) {
            List(selection: Binding(get: { Optional(place) }, set: { open($0 ?? .screen(.overview)) })) {
                ForEach(Screen.shown(store)) { screen in
                    let entries = entries(screen)
                    let isOpen = screen == .cricket ? $cricketOpen : screen == .basketball ? $basketballOpen : $footballOpen
                    label(screen, isOpen: entries.isEmpty ? nil : isOpen)
                    if isOpen.wrappedValue { ForEach(entries) { label($0) } }
                }
            }
            .navigationSplitViewColumnWidth(min: 190, ideal: 220, max: 280)
        } detail: {
            NavigationStack(path: $store.path) {
                Group {
                    switch place {
                    case .screen(.cricket): CricketScreen()
                    case .screen(.football): FootballScreen()
                    case .screen(.basketball): BasketballScreen()
                    case .screen(.formula1): FormulaOneScreen()
                    case .screen(.news): NewsScreen()
                    case .screen(.overview): OverviewScreen()
                    case .entry: if let entry = place.entry { EntryScreen(entry: entry).id(entry.id) } else { OverviewScreen() }
                    }
                }
                .navigationTitle(place.entry?.name ?? (place.isShown(store) ? place.rawValue : Screen.overview.rawValue))
                .toolbar { MainButtons() }
                .navigationDestination(for: MatchRoute.self) { MatchDetail(route: $0).toolbar { MainButtons() } }
            }
            .onChange(of: place) { store.path = [] }
            .onChange(of: store.follows, initial: true) { if !place.isShown(store) { place = .screen(.overview) } }
            .onChange(of: store.showsNews) { if !place.isShown(store) { place = .screen(.overview) } }
        }
        .sheet(isPresented: Binding { store.setup != nil } set: { if !$0 { store.setup = nil } }) { Welcome().environment(store).interactiveDismissDisabled() }
        .onChange(of: store.tour) { _, stop in
            // Each stop needs what it points at to be on screen.
            switch stop {
            case .overview: columns = .all; open(.screen(.overview)); store.path = []
            case .team: if let team = TourStop.team(store) { withAnimation(.snappy) { cricketOpen = true; footballOpen = true; basketballOpen = true }; open(team) }
            default: break
            }
        }
        .frame(minWidth: 720, minHeight: 480)
        .tint(Theme.accent)
        .onAppear { store.isWindowOpen = true }.onDisappear { store.isWindowOpen = false }
    }
    /// The teams and leagues under a sport. Formula 1 is one thing, so it has none.
    private func entries(_ screen: Screen) -> [CatalogueEntry] {
        guard let sport = screen.sport, sport != .formula1 else { return [] }
        return store.data.following.map(\.entry).filter { $0.sport == sport }
    }
    /// Choosing a sport also shows its teams. Only the arrow folds them away.
    private func open(_ new: Place) {
        place = new
        withAnimation(.snappy) {
            if new == .screen(.cricket) { cricketOpen = true }
            if new == .screen(.football) { footballOpen = true }
            if new == .screen(.basketball) { basketballOpen = true }
        }
    }
    // Plain rows, not a DisclosureGroup: clicking the name of one folds it and never opens the page.
    private func label(_ item: Screen, isOpen: Binding<Bool>?) -> some View {
        let isOn = place == .screen(item)
        return HStack(spacing: 4) {
            Button { withAnimation(.snappy) { isOpen?.wrappedValue.toggle() } } label: {
                Image(systemName: "chevron.right").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
                    .rotationEffect(.degrees(isOpen?.wrappedValue == true ? 90 : 0)).frame(width: 14, height: 20).contentShape(.rect)
            }
            .buttonStyle(.plain).opacity(isOpen == nil ? 0 : 1).disabled(isOpen == nil).accessibilityHidden(isOpen == nil)
            .accessibilityLabel(isOpen?.wrappedValue == true ? "Hide \(item.rawValue) teams" : "Show \(item.rawValue) teams")
            Label { Text(item.rawValue) } icon: { Image(systemName: item.symbol).foregroundStyle(isOn ? AnyShapeStyle(.primary) : AnyShapeStyle(item.colour)) }
        }
            .tourStop(.overview, when: item == .overview, edge: .trailing).tourStop(.team, when: TourStop.team(store) == .screen(item))
            .badge(isLive(item) ? live(isOn) : nil).tag(Place.screen(item))
    }
    private func label(_ entry: CatalogueEntry) -> some View {
        let isOn = place == .entry(entry.id)
        return Label {
            ViewThatFits(in: .horizontal) { Text(entry.name).lineLimit(1); Text(entry.brief).lineLimit(1) }.frame(maxWidth: .infinity, alignment: .leading)
        } icon: { EntryBadge(entry: entry, size: 18) }
            .padding(.leading, 28).accessibilityLabel(entry.name)
            .tourStop(.team, when: TourStop.team(store) == .entry(entry.id), edge: .trailing)
            .badge(store.matches(of: entry).contains(where: store.isLive) ? live(isOn) : nil).tag(Place.entry(entry.id)).help(entry.name)
    }
    private func live(_ isOn: Bool) -> Text { Text("Live").foregroundStyle(isOn ? AnyShapeStyle(.primary) : AnyShapeStyle(Theme.ball)) }
    private func isLive(_ item: Screen) -> Bool {
        switch item {
        case .cricket: store.cricketOn.contains(where: store.isLive)
        case .football: store.footballOn.contains(where: \.isLive)
        case .basketball: store.gamesOn.contains(where: \.isLive)
        default: false
        }
    }
}

/// Refresh and Settings, at the top right of every screen.
struct MainButtons: ToolbarContent {
    var body: some ToolbarContent {
        ToolbarItem { RefreshButton().tourStop(.refresh) }
        ToolbarItem { SettingsLink { Label("Settings", systemImage: "gearshape") }.help("Settings (Command-comma)").tourStop(.settings) }
    }
}

struct RefreshButton: View {
    @Environment(Store.self) private var store
    var body: some View {
        Button { Task { await store.refreshManually() } } label: {
            if store.isRefreshing { ProgressView().controlSize(.small) } else { Label("Refresh", systemImage: "arrow.clockwise") }
        }
        .disabled(store.isRefreshing).keyboardShortcut("r").help("Refresh scores")
    }
}

/// A match in progress. Click it for the scorecard or line-ups.
struct LiveCard: View {
    @Environment(Store.self) private var store
    let item: BoardItem
    var body: some View {
        if let route = item.route {
            Button { store.path = [route] } label: {
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        BoardCard(item: item)
                        Label(item.sport == .cricket ? "Full scorecard" : item.sport == .basketball ? "Box score and statistics" : "Line-ups and statistics", systemImage: "chevron.right").labelStyle(TrailingIcon()).font(.callout).foregroundStyle(Theme.accent)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                }
                    .contentShape(.rect)
            }
            .buttonStyle(.plain).pointerStyle(.link).celebrates(item.id, store)
        } else { Card { BoardCard(item: item) } }
    }
}

/// The first few matches as cards, and a busy afternoon's others as a list.
struct LiveCards: View {
    let items: [BoardItem]
    var body: some View {
        ForEach(items.prefix(RefreshRules.closely)) { LiveCard(item: $0) }
        if items.count > RefreshRules.closely { BoardList(items: Array(items.dropFirst(RefreshRules.closely))) }
    }
}

struct NothingFollowed: View {
    @Environment(\.openSettings) private var openSettings
    var body: some View {
        Card {
            HStack {
                Text("You are not following anything yet.").foregroundStyle(.secondary)
                Spacer()
                Button("Choose teams") { openSettings(); NSApp.activate() }
            }
        }
    }
}

struct TrailingIcon: LabelStyle {
    func makeBody(configuration: Configuration) -> some View { HStack(spacing: 4) { configuration.title; configuration.icon } }
}

struct OverviewScreen: View {
    @Environment(Store.self) private var store
    var body: some View {
        Page {
            SourceNotice(lanes: [], providers: store.neededKeys)
            let on = store.onNow
            if store.follows.isEmpty { NothingFollowed() }
            if !on.isEmpty {
                Section(title: "On now") { LiveCards(items: on) }
            } else if let first = store.upcoming(1).first {
                NextUp(item: first)
            }
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 24) { next.frame(minWidth: 330, idealWidth: 330, maxWidth: .infinity); results.frame(minWidth: 330, idealWidth: 330, maxWidth: .infinity) }
                VStack(alignment: .leading, spacing: 28) { next; results }
            }
        }
    }
    private var next: some View {
        // With nothing on, the first one has its own card above.
        Section(title: store.onNow.isEmpty ? "Coming up" : "Next up", note: "Times in IST") {
            let items = store.onNow.isEmpty ? Array(store.upcoming(8).dropFirst()) : store.upcoming(7)
            if items.isEmpty { EmptyNote(text: store.isRefreshing ? "Loading fixtures…" : "No fixtures yet.") } else { BoardList(items: items) }
        }
    }
    private var results: some View {
        Section(title: "Latest results") {
            let items = store.results(7)
            if items.isEmpty { EmptyNote(text: store.isRefreshing ? "Loading results…" : "No recent results.") } else { BoardList(items: items) }
        }
    }
}

/// The tabs on a sport's page. Each page remembers its own.
enum PageTab: String { case fixtures = "Fixtures", results = "Results", tables = "Tables", news = "News" }

struct CricketScreen: View {
    @Environment(Store.self) private var store
    @AppStorage("cricketTab") private var tab = PageTab.fixtures
    @State private var open: String?? = .none
    var body: some View {
        Page {
            SourceNotice(lanes: [.cricket], providers: [.cricketData])
            LiveCards(items: store.cricketOn.map(BoardItem.cricket))
            let next = store.cricketMatches.map(BoardItem.cricket).filter(store.isNext), done = store.cricketMatches.map(BoardItem.cricket).filter(\.isResult)
            let tables = store.data.cricketLeagues.filter { store.data.cricketTables[$0.id]?.value.rows.isEmpty == false }
            VStack(alignment: .leading, spacing: 14) {
                PageTabs(items: [.init(value: .fixtures, title: "Fixtures", symbol: "calendar", colour: Theme.field), .init(value: .results, title: "Results", symbol: "checkmark.seal", colour: Theme.field)]
                         + (tables.isEmpty ? [] : [.init(value: .tables, title: "Tables", symbol: "list.number", colour: Theme.field)]), selection: $tab)
                switch tab {
                case .tables where !tables.isEmpty:
                    ForEach(tables) { league in CricketTableFold(league: league, isOpen: Binding<String?>(get: { open ?? tables.first?.id }, set: { open = .some($0) }).opens(league.id)) }
                case .results: if done.isEmpty { EmptyNote(text: store.isRefreshing ? "Loading results…" : "No recent results.") } else { DayList(items: Array(done.reversed().prefix(16))) }
                default: if next.isEmpty { EmptyNote(text: store.isRefreshing ? "Loading fixtures…" : "No fixtures yet.") } else { DayList(items: Array(next.prefix(16))) }
                }
            }
            if let quota = store.data.quota {
                Text("\(quota.remaining(store.now)) of \(quota.limit) cricket requests left today. \(store.usesESPN ? "They cover fixtures, tables and career figures." : "ScoreDeck spreads them across the day's play.")").font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

struct CricketTableFold: View {
    @Environment(Store.self) private var store
    let league: CatalogueEntry
    @Binding var isOpen: Bool
    var body: some View {
        if let table = store.data.cricketTables[league.id] {
            Fold(isOpen: $isOpen) {
                EntryBadge(entry: league, size: 32)
                VStack(alignment: .leading, spacing: 1) {
                    Text(league.name).font(.headline)
                    Text(table.value.end > store.now ? When.ago(table.fetchedAt, now: store.now) : table.value.isFromESPN ? "Season over" : "Season over. Points include play-off wins.").font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                if !isOpen, let top = table.value.rows.first { Leader(badge: store.badge(top), short: top.short) }
            } content: { CricketLeagueTable(rows: table.value.rows) }
        }
    }
}

/// Who is top, shown while a table is folded away.
struct Leader: View {
    let badge: Badge
    let short: String
    var body: some View { HStack(spacing: 6) { Text("1st").font(.caption).foregroundStyle(.secondary); TeamBadge(badge: badge, short: short, size: 22) } }
}

/// Matches under a heading for each day.
struct DayList: View {
    @Environment(Store.self) private var store
    let items: [BoardItem]
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(items.byDay(now: store.now), id: \.day) { day in
                VStack(alignment: .leading, spacing: 5) {
                    Text(day.day).font(.subheadline.weight(.semibold)).foregroundStyle(day.day == "Today" ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.secondary)).padding(.leading, 4).accessibilityAddTraits(.isHeader)
                    BoardList(items: day.items, showsDay: false)
                }
            }
        }
    }
}

struct CricketLeagueTable: View {
    @Environment(Store.self) private var store
    let rows: [CricketRow]
    /// The team whose page this is on. Its row is marked instead of every followed team's.
    var open: CatalogueEntry?
    var body: some View {
            Grid(alignment: .trailing, horizontalSpacing: 18, verticalSpacing: 7) {
                TableHeader(team: "Team", columns: ["P", "W", "L", "NR", "Pts"])
                ForEach(rows) { row in
                    let isOpen = team?.isTeam(row.team) == true
                    GridRow {
                        HStack(spacing: 8) { TeamBadge(badge: store.badge(row), short: row.short, size: 24); Text(row.team).lineLimit(1) }
                            .frame(maxWidth: .infinity, alignment: .leading).gridColumnAlignment(.leading).marksRow(isOpen)
                        Text("\(row.played)"); Text("\(row.won)"); Text("\(row.lost)"); Text("\(row.noResult)")
                        Text("\(row.points)").fontWeight(isOpen ? .bold : .semibold).marksRow(isOpen)
                    }
                    .fontWeight(isOpen || team == nil && store.data.isMine(cricketer: row.team) ? .bold : nil)
                }
            }
            .monospacedDigit().showsMarkedRow(Theme.field)
    }
    private var team: CatalogueEntry? { open?.kind == .team ? open : nil }
}

/// A grid row cannot have a background of its own, so its first and last cells report where they are and the grid draws it.
private struct MarkedRow: PreferenceKey {
    static let defaultValue: [Anchor<CGRect>] = []
    static func reduce(value: inout [Anchor<CGRect>], nextValue: () -> [Anchor<CGRect>]) { value += nextValue() }
}
extension View {
    func marksRow(_ isOn: Bool) -> some View { anchorPreference(key: MarkedRow.self, value: .bounds) { isOn ? [$0] : [] } }
    func showsMarkedRow(_ colour: Color) -> some View {
        backgroundPreferenceValue(MarkedRow.self) { cells in
            GeometryReader { space in
                let row = cells.map { space[$0] }.reduce(CGRect.null) { $0.union($1) }
                if !row.isNull {
                    RoundedRectangle(cornerRadius: 8).fill(LinearGradient(colors: [colour.opacity(0.38), colour.opacity(0.14)], startPoint: .leading, endPoint: .trailing))
                        .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(colour.opacity(0.55)) }
                        .frame(width: row.width + 20, height: row.height + 6).position(x: row.midX, y: row.midY)
                }
            }
        }
    }
}

struct TableHeader: View {
    let team: String
    let columns: [String]
    var body: some View {
        GridRow {
            Text(team).frame(maxWidth: .infinity, alignment: .leading)
            ForEach(columns, id: \.self) { Text($0) }
        }
        .font(.caption).foregroundStyle(.secondary)
    }
}

struct FootballScreen: View {
    @Environment(Store.self) private var store
    @AppStorage("footballTab") private var tab = PageTab.fixtures
    @State private var table: String?? = .none
    @State private var others: String?
    var body: some View {
        Page {
            SourceNotice(lanes: store.usesESPN ? [.footballData] : [.footballData, .pitch], providers: store.neededKeys.filter { $0.sport == .football })
            LiveCards(items: store.footballOn.map(BoardItem.football))
            VStack(alignment: .leading, spacing: 14) {
                PageTabs(items: [.init(value: .fixtures, title: "Fixtures", symbol: "calendar", colour: Theme.sky), .init(value: .results, title: "Results", symbol: "checkmark.seal", colour: Theme.sky), .init(value: .tables, title: "Tables", symbol: "list.number", colour: Theme.sky)], selection: $tab)
                switch tab {
                case .fixtures, .news:
                    if store.footballNext.isEmpty { EmptyNote(text: store.isRefreshing ? "Loading fixtures…" : "No fixtures yet.") } else { DayList(items: store.footballNext.prefix(limit).map(BoardItem.football)) }
                    othersThisWeek
                case .results:
                    if store.footballResults.isEmpty { EmptyNote(text: store.isRefreshing ? "Loading results…" : "No recent results.") } else { DayList(items: store.footballResults.prefix(limit).map(BoardItem.football)) }
                case .tables:
                    let codes = store.data.footballCodes
                    ForEach(codes, id: \.self) { code in
                        FootballTableFold(code: code, isOpen: Binding<String?>(get: { table ?? codes.first }, set: { table = .some($0) }).opens(code))
                    }
                }
            }
        }
    }
    /// The rest of the week, a league at a time.
    @ViewBuilder private var othersThisWeek: some View {
        let groups = store.data.footballCodes.compactMap { Catalogue.entry("football/\($0)") }.map { league in (league, store.otherFootball.filter { $0.match.competition == league.name }) }.filter { !$0.1.isEmpty }
        if !groups.isEmpty {
            Section(title: "Other matches this week", note: "Scores may be delayed") {
                VStack(spacing: 8) {
                    ForEach(groups, id: \.0.id) { league, matches in
                        Fold(isOpen: $others.opens(league.id)) {
                            EntryBadge(entry: league, size: 28)
                            Text(league.name).fontWeight(.medium)
                            Text("\(matches.count)").font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(.secondary).padding(.horizontal, 7).padding(.vertical, 2).background(.quaternary.opacity(0.6), in: .capsule)
                        } content: {
                            VStack(spacing: 0) { ForEach(Array(matches.enumerated()), id: \.element.id) { index, match in if index > 0 { Divider() }; BoardRow(item: .football(match), showsCalendar: true) } }
                        }
                    }
                }
            }
        }
    }
    private var limit: Int { max(8, 4 * min(5, store.data.following.count { $0.entry.sport == .football && $0.entry.kind == .team })) }
}

struct FootballTableFold: View {
    @Environment(Store.self) private var store
    let code: String
    @Binding var isOpen: Bool
    var body: some View {
        let rows = store.data.footballTables[code]
        Fold(isOpen: $isOpen) {
            if let league = Catalogue.entry("football/\(code)") {
                EntryBadge(entry: league, size: 32)
                VStack(alignment: .leading, spacing: 1) { Text(league.name).font(.headline); Text(rows.map { When.ago($0.fetchedAt, now: store.now) } ?? "Not loaded yet").font(.caption).foregroundStyle(.secondary) }
            }
            Spacer(minLength: 8)
            if !isOpen, let top = rows?.value.first { Leader(badge: store.badge(top.team), short: top.team.short) }
        } content: { if let rows { LeagueTable(rows: rows.value) } else { Text("The table has not loaded yet.").foregroundStyle(.secondary) } }
    }
}

struct LeagueTable: View {
    @Environment(Store.self) private var store
    let rows: [FootballRow]
    /// The team whose page this is on. Its row is marked instead of every followed team's.
    var open: CatalogueEntry?
    var body: some View {
            Grid(alignment: .trailing, horizontalSpacing: 18, verticalSpacing: 7) {
                TableHeader(team: "Team", columns: ["P", "W", "D", "L", "GD", "Pts"])
                ForEach(rows) { row in
                    let isOpen = team != nil && Catalogue.club(row.team)?.id == team?.id
                    GridRow {
                        HStack(spacing: 8) {
                            Text("\(row.position)").foregroundStyle(isOpen ? .primary : .secondary).frame(width: 22, alignment: .trailing)
                            TeamBadge(badge: row.team.image.map(Badge.crest) ?? .none, short: row.team.short, size: 22)
                            Text(row.team.name).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading).marksRow(isOpen)
                        Text("\(row.played)"); Text("\(row.won)"); Text("\(row.drawn)"); Text("\(row.lost)")
                        Text(row.goalDifference > 0 ? "+\(row.goalDifference)" : "\(row.goalDifference)")
                        Text("\(row.points)").fontWeight(isOpen ? .bold : .semibold).marksRow(isOpen)
                    }
                    .fontWeight(isOpen || team == nil && store.data.isMine(row.team) ? .bold : nil)
                }
            }
            .monospacedDigit().showsMarkedRow(Theme.sky)
    }
    private var team: CatalogueEntry? { open?.kind == .team ? open : nil }
}

struct FormulaOneScreen: View {
    @Environment(Store.self) private var store
    private enum Tab: String { case race = "Race weekend", drivers = "Drivers", teams = "Teams", calendar = "Calendar" }
    @AppStorage("f1Tab") private var tab = Tab.race
    @State private var open: String?
    var body: some View {
        Page {
            SourceNotice(lanes: [.openF1, .jolpica], providers: [])
            PageTabs(items: [.init(value: .race, title: Tab.race.rawValue, symbol: "flag.checkered", colour: Theme.sun), .init(value: .drivers, title: Tab.drivers.rawValue, symbol: "person.fill", colour: Theme.sun),
                             .init(value: .teams, title: Tab.teams.rawValue, symbol: "car.fill", colour: Theme.sun), .init(value: .calendar, title: Tab.calendar.rawValue, symbol: "calendar", colour: Theme.sun)], selection: $tab)
            let season = store.data.f1Season?.value
            switch tab {
            case .race:
                if let weekend = store.nextWeekend { Card { WeekendView(weekend: weekend) } } else { EmptyNote(text: "The next race weekend has not been announced yet.") }
                if let race = season?.lastRace { Section(title: "Last race: \(race.name)", note: When.day(race.date, now: store.now)) { RaceTable(race: race) } }
            case .drivers, .teams:
                if let season { Section(title: "\(season.drivers.season) \(tab == .drivers ? "drivers" : "constructors")", note: "After round \(season.drivers.round)") { StandingsTable(rows: tab == .drivers ? season.drivers.rows : season.constructors.rows) } }
                else { EmptyNote(text: "The standings have not loaded yet.") }
            case .calendar: calendar
            }
            Text("Free sources do not include live timing. Results appear after each session.").font(.caption).foregroundStyle(.secondary)
        }
    }
    /// Each race weekend opens to show its sessions.
    @ViewBuilder private var calendar: some View {
        let weekends = store.weekends.filter { $0.end > store.now }
        if weekends.isEmpty { EmptyNote(text: "No races are left on the calendar.") }
        VStack(spacing: 8) {
            ForEach(weekends) { weekend in
                Fold(isOpen: $open.opens("\(weekend.id)")) {
                    TeamBadge(badge: Badge(country: weekend.country), short: weekend.country, size: 30)
                    VStack(alignment: .leading, spacing: 1) { Text(weekend.name).fontWeight(.medium); Text(weekend.circuit).font(.caption).foregroundStyle(.secondary) }
                    Spacer()
                    Text(When.day(weekend.sessions.last(where: \.isRace)?.start ?? weekend.start, now: store.now)).foregroundStyle(.secondary).monospacedDigit()
                } content: { SessionList(weekend: weekend) }
            }
        }
    }
}

struct SessionList: View {
    @Environment(Store.self) private var store
    let weekend: F1Weekend
    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 6) {
            ForEach(weekend.sessions) { session in
                GridRow {
                    Text(session.name).fontWeight(session.isRace ? .semibold : .regular)
                    Text(When.day(session.start, now: store.now)).foregroundStyle(.secondary)
                    Text("\(When.time(session.start)) IST").monospacedDigit().foregroundStyle(.secondary)
                }
                .opacity(session.end < store.now ? 0.5 : 1)
            }
        }
    }
}

struct WeekendView: View {
    @Environment(Store.self) private var store
    let weekend: F1Weekend
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                TeamBadge(badge: Flags.url(weekend.country).map(Badge.flag) ?? .none, short: weekend.country, size: 46)
                VStack(alignment: .leading, spacing: 2) {
                    Text(weekend.name).font(.title2.weight(.semibold))
                    Text([weekend.circuit, weekend.country].filter { !$0.isEmpty }.joined(separator: ", ")).foregroundStyle(.secondary)
                }
                Spacer()
                if let next = weekend.sessions.first(where: { $0.start > store.now }) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(When.until(next.start, now: store.now)).font(.title2.weight(.semibold)).monospacedDigit()
                        Text("to \(next.name)").foregroundStyle(.secondary)
                    }
                }
            }
            Divider()
            SessionList(weekend: weekend)
        }
    }
}

struct RaceTable: View {
    let race: F1RaceResult
    @State private var showsAll = false
    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 7) {
                    ForEach(race.rows.prefix(showsAll ? .max : 10)) { row in
                        GridRow {
                            Text(row.position).foregroundStyle(.secondary).gridColumnAlignment(.trailing)
                            DriverName(name: row.driver, team: row.team)
                            HStack(spacing: 8) { TeamBadge(badge: F1Team(row.team)?.badge ?? .none, short: row.team, size: 20); Text(row.team).foregroundStyle(.secondary).lineLimit(1) }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text(row.outcome).foregroundStyle(.secondary).gridColumnAlignment(.trailing)
                            Text(row.points).fontWeight(.semibold).gridColumnAlignment(.trailing)
                        }
                    }
                }
                .monospacedDigit()
                if race.rows.count > 10 { Button(showsAll ? "Show top 10" : "Show all \(race.rows.count)") { showsAll.toggle() }.buttonStyle(.plain).foregroundStyle(Theme.accent).pointerStyle(.link) }
            }
        }
    }
}

struct DriverName: View {
    @Environment(Store.self) private var store
    let name: String
    let team: String
    var body: some View {
        DriverButton(name: name) {
            HStack(spacing: 10) {
                Portrait(url: store.driver(name)?.photo, fallback: Portrait.initials(name), colour: Color(hex: F1Team(team)?.colour ?? "888888"), size: 30)
                Text(name).lineLimit(1)
            }
        }
    }
}

struct StandingsTable: View {
    let rows: [F1Standing]
    var body: some View {
        Card {
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 7) {
                ForEach(rows) { row in
                    GridRow {
                        Text("\(row.position)").foregroundStyle(.secondary).gridColumnAlignment(.trailing)
                        if row.detail.isEmpty {
                            HStack(spacing: 10) { TeamBadge(badge: F1Team(row.name)?.badge ?? .none, short: row.name, size: 28); Text(row.name).lineLimit(1) }
                        } else { DriverName(name: row.name, team: row.detail) }
                        HStack(spacing: 8) {
                            if !row.detail.isEmpty { TeamBadge(badge: F1Team(row.detail)?.badge ?? .none, short: row.detail, size: 20); Text(row.detail).foregroundStyle(.secondary).lineLimit(1) }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Text(row.wins == "0" ? "" : "\(row.wins) \(row.wins == "1" ? "win" : "wins")").foregroundStyle(.secondary).gridColumnAlignment(.trailing)
                        Text(row.points).fontWeight(.semibold).gridColumnAlignment(.trailing)
                    }
                }
            }
            .monospacedDigit()
        }
    }
}

struct ScreenCommands: Commands {
    let store: Store
    @AppStorage("screen") private var place = Place.screen(.overview)
    @Environment(\.openWindow) private var openWindow
    var body: some Commands {
        CommandGroup(before: .sidebar) {
            ForEach(Array(Screen.shown(store).enumerated()), id: \.element) { index, item in
                Button(item.rawValue) { place = .screen(item); store.path = []; openWindow(id: "main") }
                    .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")))
            }
            Divider()
        }
        CommandGroup(replacing: .help) {
            Button("Take the Tour") { store.startTour() }
            Button("Set Up Again…") { store.welcomeAgain() }
        }
    }
}

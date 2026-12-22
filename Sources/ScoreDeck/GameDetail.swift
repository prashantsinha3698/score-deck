import ScoreDeckCore
import ScoreDeckUI
import SwiftUI

/// Home and away either side of the score, with the points in each quarter underneath.
struct GameScoreboard: View {
    @Environment(Store.self) private var store
    let score: GameScore
    var compact = false
    private var game: Game { score.game }

    var body: some View {
        VStack(spacing: compact ? 6 : 14) {
            HStack(spacing: 8) {
                if score.isLive { LiveTag() } else if score.isFromSlowSource {
                    Label("DELAYED", systemImage: "clock").font(.caption2.weight(.bold)).foregroundStyle(Theme.sun).padding(.horizontal, 7).padding(.vertical, 2).background(Theme.sun.opacity(0.16), in: .capsule)
                }
                Text(game.note.isEmpty ? Catalogue.entry(game.league)?.name ?? "" : game.note).font(.subheadline.weight(.medium)).lineLimit(1)
                if !compact { Text(game.venue).font(.subheadline).foregroundStyle(.secondary).lineLimit(1) }
                Spacer()
                Text(game.clockText).font(.subheadline.weight(.semibold)).monospacedDigit()
            }
            HStack(spacing: 12) {
                side(game.home, isMine: score.homeIsMine, leading: true)
                Text(game.hasScore ? "\(game.home.score!) – \(game.away.score!)" : "v")
                    .font(compact ? .title2 : .system(size: 34)).fontWeight(.bold).monospacedDigit().fixedSize()
                    .contentTransition(.numericText()).animation(.snappy, value: game.home.score).animation(.snappy, value: game.away.score)
                side(game.away, isMine: score.awayIsMine, leading: false)
            }
            if !compact, !game.home.periods.isEmpty, game.home.periods.count == game.away.periods.count { QuarterTable(game: game) }
            HStack {
                if let note = score.note, note != game.note { Text(note) }
                Spacer()
                if game.hasScore { Text(When.ago(score.updated, now: store.now)) }
            }
            .font(.caption).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
    private func side(_ side: Game.Side, isMine: Bool, leading: Bool) -> some View {
        let size: CGFloat = compact ? 24 : 40
        return HStack(spacing: 8) {
            if leading { Spacer(minLength: 0) } else { TeamBadge(badge: Badge(side), short: side.short, size: size) }
            VStack(alignment: leading ? .trailing : .leading, spacing: 1) {
                ViewThatFits(in: .horizontal) { if !compact { Text(side.name) }; Text(side.nick); Text(side.short) }.font(compact ? .body : .title3).fontWeight(isMine ? .semibold : .regular).lineLimit(1)
                if !compact, !side.record.isEmpty { Text(side.record).font(.caption).monospacedDigit().foregroundStyle(.secondary) }
            }
            if leading { TeamBadge(badge: Badge(side), short: side.short, size: size) } else { Spacer(minLength: 0) }
        }
        .frame(maxWidth: .infinity)
    }
}

struct QuarterTable: View {
    let game: Game
    var body: some View {
        let count = max(4, game.home.periods.count)
        Grid(alignment: .trailing, horizontalSpacing: 20, verticalSpacing: 5) {
            GridRow {
                Text("")
                ForEach(0..<count, id: \.self) { Text($0 < 4 ? "Q\($0 + 1)" : count == 5 ? "OT" : "OT\($0 - 3)") }
                Text("Total")
            }
            .font(.caption).foregroundStyle(.secondary)
            ForEach([game.home, game.away], id: \.team) { side in
                let other = side.team == game.home.team ? game.away : game.home
                GridRow {
                    Text(side.short).fontWeight(.medium).gridColumnAlignment(.leading)
                    ForEach(0..<count, id: \.self) { index in
                        if index < side.periods.count { Text("\(side.periods[index])").fontWeight(side.periods[index] > other.periods[index] ? .semibold : .regular) } else { Text("–").foregroundStyle(.tertiary) }
                    }
                    Text("\(side.score ?? 0)").fontWeight(.bold)
                }
            }
        }
        .font(.callout).monospacedDigit().padding(.vertical, 8).padding(.horizontal, 16).background(.quaternary.opacity(0.35), in: .rect(cornerRadius: 10))
    }
}

struct GameDetail: View {
    @Environment(Store.self) private var store
    let score: GameScore
    @State private var isHome = true
    var body: some View {
        let game = score.game, card = store.data.gameCards?[game.id]?.value
        Page {
            Card { GameScoreboard(score: score) }.celebrates(game.id, store)
            if game.phase == .scheduled, !score.game.inWindow(store.now) { NextUp(item: .game(score)) }
            if let card, card.state != .before {
                if card.flow.count > 1 { Section(title: "The lead", note: "Point at it for the score") { Card { LeadChart(game: game, flow: card.flow) } } }
                if card.state == .playing, !card.plays.isEmpty { Section(title: "Latest plays") { PlayList(card: card, game: game) } }
                if !card.home.figures.isEmpty { Section(title: "Team statistics") { MatchFigures(home: card.home.figures, away: card.away.figures, shown: Self.shown) } }
                if !card.home.players.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Box score").font(.title3.weight(.semibold)).accessibilityAddTraits(.isHeader)
                            Spacer()
                            Picker("Team", selection: $isHome) { Text(game.home.nick).tag(true); Text(game.away.nick).tag(false) }.pickerStyle(.segmented).labelsHidden().fixedSize()
                        }
                        Card { BoxScore(players: isHome ? card.home.players : card.away.players) }
                    }
                }
            } else if game.phase == .scheduled, !score.game.inWindow(store.now) || card != nil { EmptyNote(text: "Player and team figures appear once the game starts.") }
            else if game.phase != .postponed { CardStatus(id: game.id, what: "Box scores and statistics") }
        }
        .navigationTitle("\(game.home.name) v \(game.away.name)")
        .onAppear { isHome = score.homeIsMine || !score.awayIsMine }
        .task(id: game.id) { if game.phase != .postponed, game.start.timeIntervalSince(store.now) < 900 { await store.openCard(game.id) } }
    }
    private static let shown = [("fieldGoalPct", "Shooting %"), ("threePointFieldGoalPct", "Three-point %"), ("freeThrowPct", "Free throw %"), ("totalRebounds", "Rebounds"), ("assists", "Assists"), ("steals", "Steals"), ("blocks", "Blocks"), ("turnovers", "Turnovers"), ("pointsInPaint", "Points in the paint"), ("fastBreakPoints", "Fast-break points")]
}

/// How far ahead each side was, minute by minute: above the line for the home side, below it for the visitors.
struct LeadChart: View {
    let game: Game
    let flow: [GameCard.Point]
    @State private var at: Double?
    private static let home = Color(nsColor: NSColor(name: nil) { NSColor(Color(hex: $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? "8357E0" : "6A3FC8")) })
    private static let away = Color(nsColor: NSColor(name: nil) { NSColor(Color(hex: $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? "E0632A" : "C2410C")) })

    /// Seconds in the part of the game that is drawn: all four quarters, and any overtime.
    private var length: Double { let last = Double(flow.last?.at ?? 0); return last <= 2880 ? 2880 : 2880 + ((last - 2880) / 300).rounded(.up) * 300 }
    /// The scale ends at a multiple of five, above the biggest lead.
    private var top: Double { (Double(flow.map { abs($0.home - $0.away) }.max() ?? 0) / 5).rounded(.down) * 5 + 5 }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 16) {
                key(Self.home, "\(game.home.nick) ahead"); key(Self.away, "\(game.away.nick) ahead")
                Spacer()
                Text(words).font(.callout.weight(.medium)).monospacedDigit()
            }
            HStack(spacing: 8) {
                VStack(alignment: .trailing) { Text("+\(Int(top))"); Spacer(); Text("0"); Spacer(); Text("+\(Int(top))") }.font(.caption).monospacedDigit().foregroundStyle(.secondary).frame(width: 30, alignment: .trailing)
                GeometryReader { space in plot(space.size) }
            }
            .frame(height: 170)
            periodLabels.frame(height: 14).padding(.leading, 38)
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("Lead over the game. \(words). Biggest lead: \(biggest).")
    }
    private var periodLabels: some View {
        GeometryReader { space in
            ForEach(0..<(4 + Int((length - 2880) / 300)), id: \.self) { index in
                let start = index < 4 ? Double(index) * 720 : 2880 + Double(index - 4) * 300, part = index < 4 ? 720.0 : 300
                Text(index < 4 ? "Q\(index + 1)" : "OT").position(x: (start + part / 2) / length * space.size.width, y: space.size.height / 2)
            }
        }
        .font(.caption).foregroundStyle(.secondary)
    }
    private func key(_ colour: Color, _ text: String) -> some View { HStack(spacing: 6) { RoundedRectangle(cornerRadius: 3).fill(colour).frame(width: 12, height: 12); Text(text).font(.callout) } }
    private func point(_ time: Double) -> GameCard.Point? { flow.last { Double($0.at) <= time } }
    /// The score under the pointer, or the last one.
    private var words: String {
        let seconds = at.map { $0 * length }
        guard let now = seconds.map(point) ?? flow.last else { return "\(game.home.short) 0–0 \(game.away.short)" }
        let score = "\(game.home.short) \(now.home)–\(now.away) \(game.away.short)"
        guard let seconds else { return score }
        let period = seconds < 2880 ? Int(seconds / 720) : 4 + Int((seconds - 2880) / 300), left = seconds < 2880 ? Double(period + 1) * 720 - seconds : 2880 + Double(period - 3) * 300 - seconds
        return "\(period < 4 ? "Q\(period + 1)" : "OT") \(Int(left) / 60):\(String(format: "%02d", Int(left) % 60)) · \(score)"
    }
    private var biggest: String {
        let home = flow.map { $0.home - $0.away }.max() ?? 0, away = flow.map { $0.away - $0.home }.max() ?? 0
        return "\(game.home.nick) by \(max(0, home)), \(game.away.nick) by \(max(0, away))"
    }
    private func plot(_ size: CGSize) -> some View {
        func x(_ seconds: Double) -> Double { seconds / length * size.width }
        func y(_ lead: Double) -> Double { size.height / 2 - lead / top * size.height / 2 }
        // The lead changes at a basket and holds until the next one, so the edge is a staircase.
        func area(_ sign: Double) -> Path {
            Path { path in
                path.move(to: CGPoint(x: 0, y: y(0)))
                var last = 0.0
                for point in flow {
                    let lead = max(0, Double(point.home - point.away) * sign) * sign
                    path.addLine(to: CGPoint(x: x(Double(point.at)), y: y(last))); path.addLine(to: CGPoint(x: x(Double(point.at)), y: y(lead))); last = lead
                }
                let end = x(min(length, Double(flow.last?.at ?? 0)))
                path.addLine(to: CGPoint(x: end, y: y(last))); path.addLine(to: CGPoint(x: end, y: y(0))); path.closeSubpath()
            }
        }
        return ZStack(alignment: .topLeading) {
            Path { path in
                for line in [-top, top] { path.move(to: CGPoint(x: 0, y: y(line))); path.addLine(to: CGPoint(x: size.width, y: y(line))) }
                for quarter in 1..<5 where Double(quarter) * 720 < length { path.move(to: CGPoint(x: x(Double(quarter) * 720), y: 0)); path.addLine(to: CGPoint(x: x(Double(quarter) * 720), y: size.height)) }
            }
            .stroke(Theme.line, lineWidth: 1)
            area(1).fill(Self.home); area(-1).fill(Self.away)
            Path { path in path.move(to: CGPoint(x: 0, y: y(0))); path.addLine(to: CGPoint(x: size.width, y: y(0))) }.stroke(.secondary, lineWidth: 1)
            if let at {
                let now = point(at * length), lead = Double((now?.home ?? 0) - (now?.away ?? 0)), spot = CGPoint(x: at * size.width, y: y(lead))
                Path { path in path.move(to: CGPoint(x: spot.x, y: 0)); path.addLine(to: CGPoint(x: spot.x, y: size.height)) }.stroke(.primary.opacity(0.5), lineWidth: 1)
                Circle().fill(.primary).frame(width: 8, height: 8).overlay { Circle().stroke(Theme.card, lineWidth: 2) }.position(spot)
            }
        }
        .contentShape(.rect)
        .onContinuousHover { phase in
            if case .active(let place) = phase { at = min(Double(flow.last?.at ?? 0) / length, max(0, place.x / max(1, size.width))) } else { at = nil }
        }
    }
}

/// What has just happened, newest first.
struct PlayList: View {
    let card: GameCard
    let game: Game
    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(card.plays.reversed().prefix(8)) { play in
                    HStack(spacing: 10) {
                        Text(play.clock).monospacedDigit().foregroundStyle(.secondary).frame(width: 74, alignment: .trailing)
                        if let isHome = play.isHome { let side = isHome ? game.home : game.away; TeamBadge(badge: Badge(side), short: side.short, size: 20) } else { Color.clear.frame(width: 20, height: 20) }
                        Text(play.text).fontWeight(play.score == nil ? .regular : .medium).lineLimit(2)
                        Spacer(minLength: 8)
                        if let score = play.score { Text(score).fontWeight(.semibold).monospacedDigit() }
                    }
                    .font(.callout).accessibilityElement(children: .combine)
                }
            }
        }
    }
}

struct BoxScore: View {
    let players: [GameCard.Player]
    private static let all = ["MIN", "PTS", "REB", "AST", "STL", "BLK", "TO", "FG", "3PT", "FT", "PF", "+/-"], few = ["MIN", "PTS", "REB", "AST", "FG", "3PT"]
    var body: some View {
        ViewThatFits(in: .horizontal) { table(Self.all, name: 190); table(Self.few, name: 150) }
    }
    private func table(_ columns: [String], name: Double) -> some View {
        let played = players.filter { !$0.stats.isEmpty }, rest = players.filter(\.stats.isEmpty)
        return VStack(alignment: .leading, spacing: 10) {
            Grid(alignment: .trailing, horizontalSpacing: 14, verticalSpacing: 6) {
                TableHeader(team: "Starters", columns: columns)
                ForEach(played.filter(\.starter)) { row($0, columns, name) }
                let bench = played.filter { !$0.starter }
                if !bench.isEmpty {
                    GridRow { Text("Bench").font(.caption).foregroundStyle(.secondary).padding(.top, 6).gridColumnAlignment(.leading) }
                    ForEach(bench) { row($0, columns, name) }
                }
            }
            .monospacedDigit()
            if !rest.isEmpty { Text("Did not play: \(rest.map(\.name).formatted())").font(.caption).foregroundStyle(.secondary) }
        }
    }
    private func row(_ player: GameCard.Player, _ columns: [String], _ name: Double) -> some View {
        GridRow {
            HStack(spacing: 8) {
                Portrait(url: player.photo, fallback: player.number, colour: Theme.hoop, size: 28)
                Text(player.name).lineLimit(1)
                Text(player.position).font(.caption).foregroundStyle(.secondary)
            }
            .frame(minWidth: name, maxWidth: .infinity, alignment: .leading)
            ForEach(columns, id: \.self) { Text(player.stats[$0] ?? "").fontWeight($0 == "PTS" ? .bold : .regular).fixedSize() }
        }
        .font(.callout)
    }
}

/// One conference, best record first.
struct GameTable: View {
    @Environment(Store.self) private var store
    let rows: [GameRow]
    /// The team whose page this is on. Its row is marked instead of every followed team's.
    var open: CatalogueEntry?
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Grid(alignment: .trailing, horizontalSpacing: 18, verticalSpacing: 7) {
                TableHeader(team: "Team", columns: ["W", "L", "Pct", "Behind", "Last 10", "Streak"])
                ForEach(rows) { row in
                    let isOpen = open?.id == row.team
                    GridRow {
                        HStack(spacing: 8) {
                            Text("\(row.seed)").foregroundStyle(isOpen ? .primary : .secondary).frame(width: 22, alignment: .trailing)
                            TeamBadge(badge: Badge(team: row.team), short: row.short, size: 22)
                            Text(row.name).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading).marksRow(isOpen)
                        Text("\(row.won)"); Text("\(row.lost)"); Text(row.percent).fontWeight(isOpen ? .bold : .semibold); Text(row.behind); Text(row.lastTen); Text(row.streak).marksRow(isOpen)
                    }
                    .fontWeight(isOpen || open?.kind != .team && store.follows.contains { $0.id == row.team } ? .bold : nil)
                    if row.seed == 6 || row.seed == 10 { Divider() }
                }
            }
            .monospacedDigit().showsMarkedRow(Theme.hoop)
            Text("The first six reach the play-offs. The next four meet in the play-in.").font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct BasketballScreen: View {
    @Environment(Store.self) private var store
    @AppStorage("basketballTab") private var tab = PageTab.fixtures
    @State private var table: String?? = .none
    @State private var showsOthers = false
    var body: some View {
        Page {
            SourceNotice(lanes: store.usesESPN ? [.espn] : [.ballDontLie], providers: store.neededKeys.filter { $0.sport == .basketball })
            LiveCards(items: store.gamesOn.map(BoardItem.game))
            VStack(alignment: .leading, spacing: 14) {
                PageTabs(items: [.init(value: .fixtures, title: "Fixtures", symbol: "calendar", colour: Theme.hoop), .init(value: .results, title: "Results", symbol: "checkmark.seal", colour: Theme.hoop), .init(value: .tables, title: "Tables", symbol: "list.number", colour: Theme.hoop)], selection: $tab)
                switch tab {
                case .fixtures, .news, .rankings, .honours:
                    let next = store.games.map(BoardItem.game).filter(store.isNext)
                    if next.isEmpty { EmptyNote(text: store.isRefreshing ? "Loading fixtures…" : "No fixtures yet.") } else { DayList(items: Array(next.prefix(24))) }
                    others
                case .results:
                    let done = store.games.map(BoardItem.game).filter(\.isResult).reversed()
                    if done.isEmpty { EmptyNote(text: store.isRefreshing ? "Loading results…" : "No recent results.") } else { DayList(items: Array(done.prefix(24))) }
                case .tables: tables
                }
            }
        }
    }
    /// The rest of the league around today, for someone who follows only a team or two.
    @ViewBuilder private var others: some View {
        let mine = Set(store.games.map(\.id)), near = store.allGames.filter { !mine.contains($0.id) && abs($0.game.start.timeIntervalSince(store.now)) < 20 * 3600 }
        if !near.isEmpty {
            Fold(isOpen: $showsOthers) {
                Image(systemName: Sport.basketball.symbol).font(.title3).foregroundStyle(Theme.hoop).frame(width: 28)
                Text("Other games around today").fontWeight(.medium)
                Text("\(near.count)").font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(.secondary).padding(.horizontal, 7).padding(.vertical, 2).background(.quaternary.opacity(0.6), in: .capsule)
            } content: {
                VStack(spacing: 0) { ForEach(Array(near.enumerated()), id: \.element.id) { index, game in if index > 0 { Divider() }; BoardRow(item: .game(game), showsCalendar: true) } }
            }
        }
    }
    @ViewBuilder private var tables: some View {
        let known = store.data.gameLeagues.compactMap { id in store.data.gameTables?[id].map { (id: id, table: $0) } }
        if known.isEmpty { EmptyNote(text: store.usesESPN || store.keys[.ballDontLie] == nil ? "The table has not loaded yet." : "The table is being worked out from this season's results. The first time takes a few minutes.") }
        ForEach(known, id: \.id) { id, table in
            let groups = Dictionary(grouping: table.value, by: \.group).sorted { $0.key < $1.key }
            let mine = groups.first { $0.value.contains { row in store.follows.contains { $0.id == row.team } } }?.key ?? groups.first?.key
            ForEach(groups, id: \.key) { group, rows in
                let isOpen = Binding<String?>(get: { self.table ?? mine }, set: { self.table = .some($0) }).opens(group)
                Fold(isOpen: isOpen) {
                    if let league = Catalogue.entry(id) { EntryBadge(entry: league, size: 32) }
                    VStack(alignment: .leading, spacing: 1) { Text("\(group) Conference").font(.headline); Text(When.ago(table.fetchedAt, now: store.now)).font(.caption).foregroundStyle(.secondary) }
                    Spacer(minLength: 8)
                    if !isOpen.wrappedValue, let top = rows.first { Leader(badge: Badge(team: top.team), short: top.short) }
                } content: { GameTable(rows: rows) }
            }
        }
    }
}

extension Provider {
    var sport: Sport { switch self { case .cricketData: .cricket; case .footballData, .pitchAPI: .football; case .ballDontLie: .basketball } }
}
extension BoardItem {
    var isTimeKnown: Bool { switch self { case .football(let score): score.match.timeConfirmed; case .game(let score): score.game.timeConfirmed; case .cricket, .session: true } }
}

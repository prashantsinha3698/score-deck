import ScoreDeckCore
import ScoreDeckUI
import SwiftUI

struct MatchDetail: View {
    @Environment(Store.self) private var store
    let route: MatchRoute
    var body: some View {
        switch route {
        case .cricket(let id):
            if let match = store.cricketMatches.first(where: { $0.id == id }) { CricketDetail(match: match) } else { missing }
        case .football(let id):
            if let score = store.footballScore(id) { FootballDetail(score: score) } else { missing }
        case .game(let id):
            if let score = store.gameScore(id) { GameDetail(score: score) } else { missing }
        }
    }
    private var missing: some View { ContentUnavailableView("This match is no longer listed", systemImage: "sportscourt") }
}

/// Loading, switched off or not found. Says which, and what to do about it.
struct CardStatus: View {
    @Environment(Store.self) private var store
    @Environment(\.openSettings) private var openSettings
    let id: String
    let what: String
    var body: some View {
        Card {
            HStack {
                if !store.usesESPN {
                    Text("\(what) come from ESPN's feed, which is turned off.")
                    Spacer()
                    Button("Open Settings") { openSettings(); NSApp.activate() }
                } else if let problem = store.cardProblems[id] {
                    Text(problem == .notFound ? "\(what) are not available for this match." : "\(what) did not load. \(problem.message).")
                    Spacer()
                    Button("Try again") { Task { await store.openCard(id) } }
                } else {
                    ProgressView().controlSize(.small)
                    Text("Loading \(what.lowercased())…")
                }
            }
            .foregroundStyle(.secondary)
        }
    }
}

// MARK: Cricket

struct CricketDetail: View {
    @Environment(Store.self) private var store
    let match: CricketMatch
    @State private var chosen: Int?

    var body: some View {
        let card = store.data.cricketCards?[match.id]?.value
        Page {
            Card { CricketScoreboard(match: match, showsCrease: false) }.celebrates(match.id, store)
            if let card {
                if let current = card.innings.last(where: \.isCurrent) { Card { AtTheCrease(innings: current, balls: card.currentOver, size: .full) } }
                if card.innings.isEmpty {
                    if card.squad.isEmpty { EmptyNote(text: "The teams are not out yet.") } else { Squads(card: card) }
                } else {
                    let innings = card.innings.first { $0.number == chosen } ?? card.innings.last!
                    VStack(alignment: .leading, spacing: 14) {
                        if card.innings.count > 1 {
                            Picker("Innings", selection: Binding(get: { innings.number }, set: { chosen = $0 })) {
                                ForEach(card.innings) { Text(label($0, in: card)).tag($0.number) }
                            }
                            .pickerStyle(.segmented).labelsHidden().fixedSize()
                        }
                        BattingTable(innings: innings)
                        BowlingTable(innings: innings)
                    }
                }
            } else { CardStatus(id: match.id, what: "Scorecards") }
        }
        .navigationTitle("\(match.teams[0].name) v \(match.teams[1].name)")
        .task(id: match.id) { await store.openCard(match.id) }
        .task(id: store.data.cricketCards?[match.id]?.value.squad.count) { await store.findFaces(match.id) }
    }
    private func label(_ innings: CricketCard.Innings, in card: CricketCard) -> String {
        let earlier = card.innings.filter { $0.team == innings.team && $0.number < innings.number }.count
        return earlier == 0 ? innings.team : "\(innings.team), 2nd"
    }
}

/// Who is batting and bowling right now, and the over ball by ball.
struct AtTheCrease: View {
    enum Size { case full, card, compact }
    let innings: CricketCard.Innings
    let balls: [CricketCard.Ball]
    var size = Size.card

    var body: some View {
        if size == .compact { compact } else {
            VStack(alignment: .leading, spacing: 14) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 28) { batters.frame(minWidth: 270); Divider(); bowler.frame(minWidth: 180) }
                    VStack(alignment: .leading, spacing: 14) { batters; bowler }
                }
                .fixedSize(horizontal: false, vertical: true)
                if let last = balls.last { OverStrip(balls: balls, last: last) }
            }
        }
    }
    private var pair: [CricketCard.Batter] { innings.batters.filter(\.atCrease) }
    private var bowling: CricketCard.Bowler? { innings.bowlers.first(where: \.bowling) }

    private var batters: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(pair) { batter in
                opens(batter.player) {
                    HStack(spacing: 12) {
                        CricketerPortrait(player: batter.player, colour: Theme.field, size: 46)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(batter.player.name + (batter.onStrike ? " *" : ""))
                                .font(batter.onStrike ? .title3.weight(.bold) : .body).foregroundStyle(batter.onStrike ? .primary : .secondary).lineLimit(1)
                            Text("\(batter.fours) \(batter.fours == 1 ? "four" : "fours"), \(batter.sixes) \(batter.sixes == 1 ? "six" : "sixes"), SR \(batter.strikeRate)").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text("\(batter.runs)").font(batter.onStrike ? .title.weight(.bold) : .title2.weight(.medium)).contentTransition(.numericText())
                            Text("(\(batter.balls))").foregroundStyle(.secondary)
                        }
                    }
                    .monospacedDigit()
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(batter.player.name), \(batter.runs) off \(batter.balls) balls\(batter.onStrike ? ", on strike" : "")")
            }
        }
    }
    @ViewBuilder private var bowler: some View {
        if let bowling {
            opens(bowling.player) {
                HStack(alignment: .top, spacing: 12) {
                    CricketerPortrait(player: bowling.player, colour: Theme.ball, size: 46)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(bowling.player.name).font(.body.weight(.medium)).lineLimit(1)
                        HStack(alignment: .firstTextBaseline, spacing: 5) {
                            Text("\(bowling.wickets)/\(bowling.runs)").font(.title2.weight(.semibold)).contentTransition(.numericText())
                            Text("\(bowling.overs) ov").foregroundStyle(.secondary)
                        }
                        Text("Economy \(bowling.economy)\(bowling.maidens > 0 ? "   \(bowling.maidens) maiden\(bowling.maidens == 1 ? "" : "s")" : "")").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .monospacedDigit()
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Bowling, \(bowling.player.name), \(bowling.wickets) for \(bowling.runs) in \(bowling.overs) overs")
        }
    }
    private var compact: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(pair) { batter in
                HStack {
                    Text(batter.player.name + (batter.onStrike ? " *" : "")).lineLimit(1)
                    Spacer()
                    Text("\(batter.runs) (\(batter.balls))")
                }
                .font(batter.onStrike ? .body.weight(.bold) : .callout).foregroundStyle(batter.onStrike ? .primary : .secondary)
            }
            if let bowling {
                HStack { Text(bowling.player.name).lineLimit(1); Spacer(); Text("\(bowling.wickets)/\(bowling.runs) (\(bowling.overs))") }.font(.callout).foregroundStyle(.secondary)
            }
            if !balls.isEmpty { BallRow(balls: balls, size: 20).padding(.top, 3) }
        }
        .monospacedDigit()
    }
    /// On the match screen a player opens their card. On the live card the whole card is one button.
    @ViewBuilder private func opens(_ player: CricketCard.Player, @ViewBuilder _ content: () -> some View) -> some View {
        if size == .full { PlayerButton(player: player, innings: innings, content: content) } else { content() }
    }
}

/// The over so far, with the umpire signalling the last ball.
struct OverStrip: View {
    let balls: [CricketCard.Ball]
    let last: CricketCard.Ball
    var body: some View {
        let bowled = balls.filter(\.counts).count, runs = balls.map(\.runs).reduce(0, +)
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Text("Over \(last.over % 1000)").fontWeight(.semibold)
                    Text(bowled >= 6 ? "complete" : "\(bowled) of 6 balls").foregroundStyle(.secondary)
                    Text("\(runs) \(runs == 1 ? "run" : "runs")").foregroundStyle(.secondary)
                }
                .font(.callout).monospacedDigit()
                BallRow(balls: balls, size: 30)
                Text(last.text).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
            Umpire(signal: Signal(last), trigger: last.id, height: 66)
                .padding(.horizontal, 4).padding(.top, 8)
                .background(Theme.pink.gradient, in: .rect(cornerRadius: 12)).clipShape(.rect(cornerRadius: 12))
                .help("The umpire signals the last ball")
        }
        .padding(12).background(Theme.background, in: .rect(cornerRadius: 12))
    }
}

/// Bowled balls, then an empty ring for each one still to come.
struct BallRow: View {
    let balls: [CricketCard.Ball]
    let size: CGFloat
    var body: some View {
        let left = max(0, 6 - balls.filter(\.counts).count)
        HStack(spacing: size * 0.2) {
            ForEach(balls) { BallDot(ball: $0, size: size).transition(.scale.combined(with: .opacity)) }
            ForEach(0..<left, id: \.self) { _ in Circle().strokeBorder(Theme.line, lineWidth: 1.5).frame(width: size, height: size).accessibilityHidden(true) }
        }
        .animation(.spring(duration: 0.35, bounce: 0.4), value: balls)
    }
}

struct BallDot: View {
    let ball: CricketCard.Ball
    var size: CGFloat = 24
    var body: some View {
        Text(ball.label).font(.system(size: size * (ball.label.count > 2 ? 0.34 : ball.label.count > 1 ? 0.4 : 0.52), weight: .bold, design: .rounded))
            .foregroundStyle(strong ? .white : .primary)
            .padding(.horizontal, ball.label.count > 2 ? size * 0.16 : 0)
            .frame(minWidth: size).frame(height: size)
            .background(fill, in: .capsule)
            .fixedSize()
            .help(ball.text).accessibilityLabel(ball.text)
    }
    private var strong: Bool { [.wicket, .six, .four].contains(ball.kind) }
    private var fill: AnyShapeStyle {
        switch ball.kind {
        case .wicket: AnyShapeStyle(Theme.ball); case .six: AnyShapeStyle(Theme.six); case .four: AnyShapeStyle(Color(hex: "2D6BD0"))
        case .extra: AnyShapeStyle(Theme.sun.opacity(0.28)); default: AnyShapeStyle(.quaternary)
        }
    }
}

struct BattingTable: View {
    let innings: CricketCard.Innings
    var body: some View {
        Card { VStack(alignment: .leading, spacing: 4) { table } }
    }
    @ViewBuilder private var table: some View {
            Grid(alignment: .trailing, horizontalSpacing: 18, verticalSpacing: 8) {
                TableHeader(team: "Batting", columns: ["R", "B", "4s", "6s", "SR"])
                ForEach(innings.batters) { batter in
                    GridRow {
                        PlayerButton(player: batter.player, innings: innings) {
                            HStack(spacing: 10) {
                                CricketerPortrait(player: batter.player)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(batter.player.name + (batter.player.isCaptain ? " (c)" : "")).fontWeight(batter.out ? .regular : .semibold).lineLimit(1)
                                    Text(batter.dismissal).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        Text("\(batter.runs)").fontWeight(.semibold).contentTransition(.numericText())
                        Text("\(batter.balls)"); Text("\(batter.fours)"); Text("\(batter.sixes)")
                        Text(batter.strikeRate).foregroundStyle(.secondary)
                    }
                }
            }
            .monospacedDigit()
            Divider().padding(.vertical, 4)
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                Text("Extras \(innings.extras)")
                if innings.target > 0 { Text("Target \(innings.target)") }
                Spacer()
                Text("\(ScoreDeckCore.Innings.text(overs: innings.overs)) ov, \(innings.runRate) an over")
                Text("\(innings.runs)\(innings.wickets >= 10 ? "" : "/\(innings.wickets)")").font(.title3.weight(.bold)).foregroundStyle(.primary)
            }
            .foregroundStyle(.secondary).monospacedDigit()
            if !innings.falls.isEmpty {
                Text("Wickets fell at " + innings.falls.map { "\($0.runs) (\($0.name), \($0.over) ov)" }.joined(separator: ", "))
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).padding(.top, 4)
            }
    }
}

struct BowlingTable: View {
    let innings: CricketCard.Innings
    var body: some View {
        if !innings.bowlers.isEmpty {
            Card {
                Grid(alignment: .trailing, horizontalSpacing: 18, verticalSpacing: 8) {
                    TableHeader(team: "Bowling", columns: ["O", "M", "R", "W", "Econ"])
                    ForEach(innings.bowlers) { bowler in
                        GridRow {
                            PlayerButton(player: bowler.player, innings: innings) {
                                HStack(spacing: 10) {
                                    CricketerPortrait(player: bowler.player)
                                    Text(bowler.player.name).fontWeight(bowler.bowling ? .semibold : .regular).lineLimit(1)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            Text(bowler.overs); Text("\(bowler.maidens)"); Text("\(bowler.runs)")
                            Text("\(bowler.wickets)").fontWeight(.semibold)
                            Text(bowler.economy).foregroundStyle(.secondary)
                        }
                    }
                }
                .monospacedDigit()
            }
        }
    }
}

struct Squads: View {
    let card: CricketCard
    var body: some View {
        HStack(alignment: .top, spacing: 24) {
            ForEach(card.teams, id: \.self) { team in
                Section(title: team) {
                    Card {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(card.squad.filter { $0.team == team }) { player in
                                PlayerButton(player: player, innings: nil) {
                                    HStack(spacing: 10) {
                                        CricketerPortrait(player: player)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(player.name + (player.isCaptain ? " (c)" : "")).lineLimit(1)
                                            if !player.role.isEmpty { Text(player.role).font(.caption).foregroundStyle(.secondary) }
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

struct CricketerPortrait: View {
    @Environment(Store.self) private var store
    let player: CricketCard.Player
    var colour: Color = .secondary
    var size: CGFloat = 30
    var body: some View { Portrait(url: player.photo ?? store.face("cricket/\(player.id)")?.photo, fallback: Portrait.initials(player.name), colour: colour, size: size) }
}

/// Opens a small card about the player.
struct PlayerButton<Content: View>: View {
    let player: CricketCard.Player
    let innings: CricketCard.Innings?
    @ViewBuilder var content: Content
    @State private var open = false
    var body: some View {
        Button { open = true } label: { content.contentShape(.rect) }
            .buttonStyle(.plain).pointerStyle(.link)
            .popover(isPresented: $open, arrowEdge: .trailing) { CricketerCard(player: player, innings: innings) }
    }
}

struct CricketerCard: View {
    @Environment(Store.self) private var store
    let player: CricketCard.Player
    let innings: CricketCard.Innings?
    @State private var loading = false
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                CricketerPortrait(player: player, colour: Theme.accent, size: 72)
                VStack(alignment: .leading, spacing: 3) {
                    Text(player.name).font(.title3.weight(.semibold))
                    Text([player.team, player.role].filter { !$0.isEmpty }.joined(separator: " · ")).foregroundStyle(.secondary)
                    Text(player.styles.joined(separator: ", ")).font(.caption).foregroundStyle(.secondary)
                    if player.photo == nil { PhotoCredit(face: store.face("cricket/\(player.id)")) }
                }
            }
            if let batter = innings?.batters.first(where: { $0.id == player.id }) {
                figures([("Runs", "\(batter.runs)"), ("Balls", "\(batter.balls)"), ("Fours", "\(batter.fours)"), ("Sixes", "\(batter.sixes)"), ("Strike rate", batter.strikeRate)])
            }
            if let bowler = innings?.bowlers.first(where: { $0.id == player.id }) {
                figures([("Overs", bowler.overs), ("Runs", "\(bowler.runs)"), ("Wickets", "\(bowler.wickets)"), ("Economy", bowler.economy)])
            }
            Divider()
            if let career = store.data.careers?[player.id] {
                CareerTable(career: career.value)
            } else {
                HStack {
                    Button("Show career figures") { load() }.disabled(loading)
                    if loading { ProgressView().controlSize(.small) }
                }
                Text(problem ?? "Uses 2 to 4 of today's \(store.data.quota?.remaining(store.now) ?? 100) CricketData requests. Kept after that.").font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(18).frame(width: 440, alignment: .leading)
    }
    private func load() {
        loading = true; problem = nil
        Task {
            do { try await store.loadCareer(player) }
            catch { problem = (error as? FetchError) == .notFound ? "CricketData has no career figures for this player." : "\((error as? FetchError ?? .badData).message)." }
            loading = false
        }
    }
    private func figures(_ items: [(String, String)]) -> some View {
        HStack(alignment: .top, spacing: 22) {
            ForEach(items, id: \.0) { name, value in
                VStack(alignment: .leading, spacing: 1) {
                    Text(value).font(.title3.weight(.semibold)).monospacedDigit()
                    Text(name).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct CareerTable: View {
    let career: CricketCareer
    var body: some View {
        Grid(alignment: .trailing, horizontalSpacing: 13, verticalSpacing: 6) {
            TableHeader(team: "Batting", columns: ["M", "Runs", "Avg", "SR", "Best", "100", "50"])
            ForEach(career.rows) { row in
                GridRow {
                    Text(row.format).frame(maxWidth: .infinity, alignment: .leading)
                    Text(row.matches); Text(row.runs).fontWeight(.semibold); Text(row.average); Text(row.strikeRate); Text(row.best); Text(row.hundreds); Text(row.fifties)
                }
            }
            let bowled = career.rows.filter { !["0", "–"].contains($0.wickets) }
            if !bowled.isEmpty {
                Divider()
                GridRow {
                    Text("Bowling").frame(maxWidth: .infinity, alignment: .leading)
                    Text("M"); Text("Wkts"); Text("Avg"); Text("Econ"); Text("Best")
                }
                .font(.caption).foregroundStyle(.secondary)
                ForEach(bowled) { row in
                    GridRow {
                        Text(row.format).frame(maxWidth: .infinity, alignment: .leading)
                        Text(row.matches); Text(row.wickets).fontWeight(.semibold); Text(row.bowlingAverage); Text(row.economy); Text(row.bestBowling)
                    }
                }
            }
        }
        .font(.callout).monospacedDigit()
    }
}

// MARK: Football

struct FootballDetail: View {
    @Environment(Store.self) private var store
    let score: FootballScore
    var body: some View {
        let id = score.match.id, card = store.data.footballCards?[id]?.value
        Page {
            Card { FootballScoreboard(score: score) }.celebrates(id, store)
            if let card {
                let rest = card.events.filter { !$0.isGoal && !$0.isRed }
                if card.state != .before, !card.home.figures.isEmpty { Section(title: "Match statistics") { MatchFigures(home: card.home.figures, away: card.away.figures, shown: Self.shown) } }
                if card.hasLineups {
                    Section(title: "Line-ups") {
                        HStack(alignment: .top, spacing: 16) { Lineup(side: card.home, kickoff: score.match.kickoff); Lineup(side: card.away, kickoff: score.match.kickoff) }
                    }
                } else if card.state == .before { EmptyNote(text: "Line-ups usually arrive about an hour before kick-off.") }
                if !rest.isEmpty { Section(title: "Cards and substitutions") { Timeline(events: rest, card: card) } }
            } else { CardStatus(id: id, what: "Line-ups and statistics") }
        }
        .navigationTitle("\(score.match.home.name) v \(score.match.away.name)")
        .task(id: id) { await store.openCard(id) }
        .task(id: card?.hasLineups) { if card?.hasLineups == true { await store.findFaces(id) } }
    }
    private static let shown = [("possessionPct", "Possession"), ("totalShots", "Shots"), ("shotsOnTarget", "On target"), ("wonCorners", "Corners"), ("totalPasses", "Passes"), ("foulsCommitted", "Fouls"), ("offsides", "Offsides"), ("saves", "Saves")]
}

/// Both sides' figures, with a bar that shows each one's share.
struct MatchFigures: View {
    let home: [String: String]
    let away: [String: String]
    /// The feed's name for each figure, and ours.
    let shown: [(String, String)]
    var body: some View {
        Card {
            VStack(spacing: 12) {
                ForEach(shown, id: \.0) { key, name in
                    if let home = home[key], let away = away[key], let h = Double(home), let a = Double(away) {
                        VStack(spacing: 4) {
                            HStack {
                                Text(home + (key.hasSuffix("Pct") ? "%" : "")).fontWeight(h >= a ? .semibold : .regular)
                                Spacer(); Text(name).foregroundStyle(.secondary); Spacer()
                                Text(away + (key.hasSuffix("Pct") ? "%" : "")).fontWeight(a >= h ? .semibold : .regular)
                            }
                            .font(.callout).monospacedDigit()
                            GeometryReader { space in
                                let share = h + a == 0 ? 0.5 : h / (h + a)
                                HStack(spacing: 3) {
                                    Capsule().fill(h >= a ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary)).frame(width: max(4, (space.size.width - 3) * share))
                                    Capsule().fill(a > h ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
                                }
                            }
                            .frame(height: 5)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }
}

struct Lineup: View {
    let side: FootballCard.Side
    let kickoff: Date
    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 7) {
                HStack { Text(side.name).font(.headline); Spacer(); if let formation = side.formation { Text(formation).foregroundStyle(.secondary).monospacedDigit() } }
                ForEach(side.players.filter(\.starter)) { FootballerRow(player: $0, side: side) }
                ManagerRow(side: side, kickoff: kickoff)
                let bench = side.players.filter { !$0.starter }
                if !bench.isEmpty {
                    Text("Bench").font(.caption).foregroundStyle(.secondary).padding(.top, 6)
                    ForEach(bench) { FootballerRow(player: $0, side: side) }
                }
            }
        }
    }
}

/// Whoever picked the team. Left out when Wikidata does not say.
struct ManagerRow: View {
    @Environment(Store.self) private var store
    let side: FootballCard.Side
    let kickoff: Date
    @State private var open = false
    var body: some View {
        if let manager = store.manager(side.id, on: kickoff) {
            Text("Manager").font(.caption).foregroundStyle(.secondary).padding(.top, 6)
            Button { open = true } label: {
                HStack(spacing: 10) {
                    Portrait(url: manager.face.photo, fallback: Portrait.initials(manager.name), colour: Theme.accent, size: 38).padding(.trailing, 38 * 0.1)
                    Text(manager.name).lineLimit(1)
                    Spacer(minLength: 0)
                }
                .font(.callout).contentShape(.rect)
            }
            .buttonStyle(.plain).pointerStyle(.link)
            .popover(isPresented: $open, arrowEdge: .trailing) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 14) {
                        Portrait(url: manager.face.photo, fallback: Portrait.initials(manager.name), colour: Theme.accent, size: 84)
                        VStack(alignment: .leading, spacing: 3) { Text(manager.name).font(.title3.weight(.semibold)); Text("\(side.name) manager").foregroundStyle(.secondary) }
                    }
                    PhotoCredit(face: manager.face)
                }
                .padding(18).frame(minWidth: 280, alignment: .leading)
            }
        }
    }
}

/// Names the photographer, which the licence asks for.
struct PhotoCredit: View {
    let face: Face?
    var body: some View {
        if let face, let photo = face.photo, !ImageStore.shared.isMissing(photo), let page = face.page {
            Link("Photo: \(face.credit ?? "Wikimedia Commons")", destination: page).font(.caption).foregroundStyle(.secondary).pointerStyle(.link).help("See the photo on Wikimedia Commons")
        }
    }
}

/// A player's photo with their number on a small shirt, or a large shirt when there is no photo.
struct FootballerPortrait: View {
    @Environment(Store.self) private var store
    let player: FootballCard.Player
    let colour: String
    var size: CGFloat = 38
    var body: some View {
        let url = player.photo ?? store.face("football/\(player.id)")?.photo
        if let url, !ImageStore.shared.isMissing(url) {
            Portrait(url: url, fallback: "", colour: Color(hex: colour), size: size)
                .overlay(alignment: .bottomTrailing) { Shirt(number: player.number, colour: colour, size: size * 0.5).offset(x: size * 0.16, y: size * 0.08) }
                .padding(.trailing, size * 0.1)
        } else { Shirt(number: player.number, colour: colour, size: size * 0.92).frame(width: size, height: size).padding(.trailing, size * 0.1) }
    }
}

struct FootballerRow: View {
    let player: FootballCard.Player
    let side: FootballCard.Side
    @State private var open = false
    var body: some View {
        Button { open = true } label: {
            HStack(spacing: 10) {
                FootballerPortrait(player: player, colour: side.colour)
                Text(player.name).lineLimit(1).foregroundStyle(player.starter || player.cameOn ? .primary : .secondary)
                if player.cameOn { Image(systemName: "arrow.up").foregroundStyle(.green).accessibilityLabel("Came on") }
                if player.wentOff { Image(systemName: "arrow.down").foregroundStyle(.red).accessibilityLabel("Went off") }
                if let goals = player.figures["totalGoals"].flatMap(Int.init), goals > 0 { Image(systemName: "soccerball").accessibilityLabel("Scored"); if goals > 1 { Text("\(goals)") } }
                Spacer(minLength: 0)
                if player.position != "SUB" { Text(player.position).font(.caption).foregroundStyle(.secondary) }
            }
            .font(.callout).contentShape(.rect)
        }
        .buttonStyle(.plain).pointerStyle(.link)
        .popover(isPresented: $open, arrowEdge: .trailing) { FootballerCard(player: player, side: side) }
    }
}

struct FootballerCard: View {
    @Environment(Store.self) private var store
    let player: FootballCard.Player
    let side: FootballCard.Side
    @State private var season: FootballSeason?
    @State private var failed = false
    private let shown = [("totalGoals", "Goals"), ("goalAssists", "Assists"), ("totalShots", "Shots"), ("shotsOnTarget", "On target"), ("foulsCommitted", "Fouls"), ("saves", "Saves")]
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                FootballerPortrait(player: player, colour: side.colour, size: 72)
                VStack(alignment: .leading, spacing: 3) {
                    Text(player.name).font(.title3.weight(.semibold))
                    Text([side.name, player.number.isEmpty ? "" : "Number \(player.number)"].filter { !$0.isEmpty }.joined(separator: ", ")).foregroundStyle(.secondary)
                    if player.photo == nil { PhotoCredit(face: store.face("football/\(player.id)")) }
                }
            }
            if player.starter || player.cameOn {
                HStack(alignment: .top, spacing: 20) {
                    ForEach(shown.filter { player.figures[$0.0] != nil }, id: \.0) { key, name in
                        VStack(alignment: .leading, spacing: 1) { Text(player.figures[key]!).font(.title3.weight(.semibold)).monospacedDigit(); Text(name).font(.caption).foregroundStyle(.secondary) }
                    }
                }
            } else { Text("Did not play in this match.").foregroundStyle(.secondary) }
            Divider()
            if let season, !season.rows.isEmpty {
                Grid(alignment: .trailing, horizontalSpacing: 16, verticalSpacing: 6) {
                    TableHeader(team: "Season", columns: ["Starts", "Goals", "Assists", "Shots"])
                    ForEach(season.rows) { row in
                        GridRow {
                            Text(row.name).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                            Text(row.starts); Text(row.goals).fontWeight(.semibold); Text(row.assists); Text(row.shots)
                        }
                    }
                }
                .font(.callout).monospacedDigit()
            } else if failed || season != nil { Text("No season figures for this player.").font(.caption).foregroundStyle(.secondary) }
            else { ProgressView().controlSize(.small) }
        }
        .padding(18).frame(width: 440, alignment: .leading)
        .task { do { season = try await store.season(player) } catch { failed = true } }
    }
}

struct Timeline: View {
    let events: [FootballEvent]
    let card: FootballCard
    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(events, id: \.self) { event in
                    HStack(spacing: 10) {
                        Text(event.clock).monospacedDigit().foregroundStyle(.secondary).frame(width: 48, alignment: .trailing)
                        if event.kind == "yellow_card" { RoundedRectangle(cornerRadius: 2).fill(.yellow).frame(width: 10, height: 14).frame(width: 18) }
                        else { Image(systemName: "arrow.left.arrow.right").foregroundStyle(.secondary).frame(width: 18) }
                        Text(event.kind == "yellow_card" ? event.player : [event.player, event.other.map { "for \($0)" }].compactMap { $0 }.joined(separator: " "))
                        Spacer()
                        Text(event.isHome ? card.home.name : card.away.name).foregroundStyle(.secondary)
                    }
                    .font(.callout).accessibilityElement(children: .combine)
                }
            }
        }
    }
}

// MARK: Formula 1

struct DriverButton<Content: View>: View {
    let name: String
    @ViewBuilder var content: Content
    @State private var open = false
    var body: some View {
        Button { open = true } label: { content.contentShape(.rect) }
            .buttonStyle(.plain).pointerStyle(.link)
            .popover(isPresented: $open, arrowEdge: .trailing) { DriverCard(name: name) }
    }
}

struct DriverCard: View {
    @Environment(Store.self) private var store
    let name: String
    var body: some View {
        let driver = store.driver(name), season = store.data.f1Season?.value
        let standing = season?.drivers.rows.first { $0.name == name }
        let result = season?.lastRace?.rows.first { $0.driver == name }
        let team = standing?.detail ?? result?.team ?? driver?.team ?? ""
        let colour = Color(hex: F1Team(team)?.colour ?? "888888")
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Portrait(url: driver?.photo, fallback: driver?.acronym ?? Portrait.initials(name), colour: colour, size: 84)
                VStack(alignment: .leading, spacing: 4) {
                    Text(name).font(.title3.weight(.semibold))
                    HStack(spacing: 6) { TeamBadge(badge: F1Team(team)?.badge ?? .none, short: team, size: 20); Text(team).foregroundStyle(.secondary) }
                }
                Spacer()
                if let driver { Text("\(driver.number)").font(.system(size: 40, weight: .heavy, design: .rounded)).foregroundStyle(colour) }
            }
            HStack(alignment: .top, spacing: 24) {
                if let standing, let season {
                    item("P\(standing.position)", "\(season.drivers.season) standing"); item(standing.points, "Points"); item(standing.wins, "Wins")
                }
                if let result, let race = season?.lastRace { item(Int(result.position) == nil ? result.outcome : "P\(result.position)", race.name.replacing("Grand Prix", with: "GP")) }
            }
        }
        .padding(18).frame(width: 400, alignment: .leading)
    }
    private func item(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 1) { Text(value).font(.title3.weight(.semibold)).monospacedDigit(); Text(label).font(.caption).foregroundStyle(.secondary) }
    }
}

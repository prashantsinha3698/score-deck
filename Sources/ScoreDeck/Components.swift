import ScoreDeckCore
import ScoreDeckUI
import SwiftUI

struct LiveTag: View {
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "circle.fill").font(.system(size: 5))
            Text("LIVE").font(.caption2.weight(.bold))
        }
        .foregroundStyle(.white)
            .padding(.horizontal, 7).padding(.vertical, 2)
            .background(Theme.ball, in: .capsule)
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content.padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: .rect(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.line) }
    }
}

struct Section<Content: View>: View {
    let title: String
    var note: String?
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.title3.weight(.semibold)).accessibilityAddTraits(.isHeader)
                Spacer()
                if let note { Text(note).font(.caption).foregroundStyle(.secondary) }
            }
            content
        }
    }
}

struct Page<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) { content }
                .padding(24).frame(maxWidth: 980, alignment: .leading).frame(maxWidth: .infinity)
        }
        .background(Theme.background)
    }
}

/// Cricket as a scoreboard: one line per side, the batting side in bold.
struct CricketScoreboard: View {
    @Environment(Store.self) private var store
    let match: CricketMatch
    var compact = false
    /// The match screen shows the crease in its own card.
    var showsCrease = true

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 6 : 10) {
            HStack(spacing: 8) {
                if store.isLive(match) { LiveTag() } else if store.isDelayed(match) {
                    Label("DELAYED", systemImage: "clock").font(.caption2.weight(.bold)).foregroundStyle(Theme.sun).padding(.horizontal, 7).padding(.vertical, 2).background(Theme.sun.opacity(0.16), in: .capsule)
                }
                Text(match.title + (match.isWomen ? ", women" : "")).font(.subheadline.weight(.medium))
                if !compact { Text(match.venue).font(.subheadline).foregroundStyle(.secondary).lineLimit(1) }
            }
            ForEach(match.teams.indices, id: \.self) { index in
                let batting = match.batting?.teamIndex == index && !match.ended
                HStack(spacing: 10) {
                    TeamBadge(badge: store.badge(match.teams[index]), short: match.teams[index].short, size: compact ? 22 : 34)
                    Text(match.teams[index].name).font(compact ? .body : .title3).fontWeight(batting ? .semibold : .regular)
                    Spacer()
                    scoreText(index, batting: batting)
                }
            }
            if !match.status.isEmpty { Text(match.status).font(compact ? .caption : .callout) }
            if let updated = store.data.cricketUpdated(match), !match.ended {
                Text(note(updated)).font(.caption).foregroundStyle(.secondary)
            }
            if showsCrease, let card = store.data.leadingCard(match.id)?.value, let current = card.innings.last(where: \.isCurrent) {
                Divider().padding(.vertical, compact ? 0 : 4)
                AtTheCrease(innings: current, balls: card.currentOver, size: compact ? .compact : .card)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func note(_ updated: Date) -> String {
        if store.data.leadingCard(match.id) != nil {
            return store.isFollowing && store.now.timeIntervalSince(updated) < 60 ? "Updating ball by ball" : When.ago(updated, now: store.now)
        }
        return "\(When.ago(updated, now: store.now)). Scores can run half an hour behind."
    }
    @ViewBuilder private func scoreText(_ index: Int, batting: Bool) -> some View {
        let innings = match.innings(of: index)
        if innings.isEmpty {
            Text(match.started ? "Yet to bat" : "").font(.callout).foregroundStyle(.secondary)
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if let last = innings.last, match.format != .test || batting { Text("\(last.oversText) ov").font(.callout).foregroundStyle(.secondary) }
                Text(innings.map(\.score).joined(separator: " & "))
                    .font(compact ? .title3 : .system(size: 30)).fontWeight(batting ? .bold : .medium)
                    .contentTransition(.numericText()).animation(.snappy, value: innings)
            }
            .monospacedDigit()
        }
    }
}

/// Football as a fixture: home and away either side of the score.
struct FootballScoreboard: View {
    @Environment(Store.self) private var store
    let score: FootballScore
    var compact = false

    var body: some View {
        VStack(spacing: compact ? 6 : 12) {
            HStack(spacing: 8) {
                if score.isLive { LiveTag() }
                Text(score.match.competition).font(.subheadline.weight(.medium))
                Spacer()
                if let clock = score.clock, score.isLive { Text(clock).font(.subheadline.weight(.semibold)).monospacedDigit() }
            }
            HStack(spacing: 12) {
                side(score.match.home, isMine: score.homeIsMine, leading: true)
                Text(score.hasScore ? "\(score.home!) – \(score.away!)" : "v")
                    .font(compact ? .title2 : .system(size: 34)).fontWeight(.bold).monospacedDigit().fixedSize()
                    .contentTransition(.numericText()).animation(.snappy, value: score.home).animation(.snappy, value: score.away)
                side(score.match.away, isMine: score.awayIsMine, leading: false)
            }
            let key = score.events.filter { $0.isGoal || $0.isRed }
            if !key.isEmpty {
                HStack(alignment: .top, spacing: 24) {
                    column(key.filter(\.isHome), .trailing)
                    column(key.filter { !$0.isHome }, .leading)
                }
            }
            HStack {
                if let note = score.note { Text(note) }
                Spacer()
                if let updated = score.updated { Text(When.ago(updated, now: store.now)) }
            }
            .font(.caption).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
    private func side(_ team: FootballTeam, isMine: Bool, leading: Bool) -> some View {
        HStack(spacing: 8) {
            if leading { Spacer(minLength: 0) } else { TeamBadge(badge: store.badge(team), short: team.short, size: compact ? 24 : 40) }
            Text(team.name).font(compact ? .body : .title3).fontWeight(isMine ? .semibold : .regular).lineLimit(1)
            if leading { TeamBadge(badge: store.badge(team), short: team.short, size: compact ? 24 : 40) } else { Spacer(minLength: 0) }
        }
        .frame(maxWidth: .infinity)
    }
    private func column(_ events: [FootballEvent], _ alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 3) {
            ForEach(events, id: \.self) { event in
                Text("\(event.player) \(event.clock)\(suffix(event))").font(.callout)
            }
        }
        .frame(maxWidth: .infinity, alignment: alignment == .leading ? .leading : .trailing)
    }
    private func suffix(_ event: FootballEvent) -> String {
        switch event.kind { case "own_goal": " (own goal)"; case "penalty": " (pen)"; case "red_card", "second_yellow": " (red card)"; default: "" }
    }
}

struct SessionCard: View {
    @Environment(Store.self) private var store
    let session: F1Session
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) { TeamBadge(badge: Flags.url(session.country).map(Badge.flag) ?? .none, short: session.country); Text(session.meetingName).font(.headline) }
            Text("\(session.name) is under way, due to finish at \(When.time(session.end))")
            Text("Live timing is not available from free sources.").font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct BoardCard: View {
    @Environment(Store.self) private var store
    let item: BoardItem
    var compact = false
    var body: some View {
        switch item {
        case .cricket(let match): CricketScoreboard(match: match, compact: compact)
        case .football(let score): FootballScoreboard(score: score, compact: compact)
        case .game(let score): GameScoreboard(score: score, compact: compact)
        case .session(let session): SessionCard(session: session)
        }
    }
}

/// One line for a fixture or result, the same shape for every sport so a mixed list scans easily.
struct BoardRow: View {
    @Environment(Store.self) private var store
    let item: BoardItem
    @State private var hovering = false

    var body: some View {
        if showsCalendar, !isResult, item.date > store.now, let fixture = Fixture(item) {
            HStack(spacing: 8) { link; CalendarButton(fixture: fixture) }
        } else { link }
    }
    var showsCalendar = false
    /// False under a heading that names the day already.
    var showsDay = true
    @ViewBuilder private var link: some View {
        if let route = item.route {
            Button { store.path = [route]; onOpen() } label: { row.contentShape(.rect) }
                .buttonStyle(.plain).pointerStyle(.link)
                .background { if hovering { RoundedRectangle(cornerRadius: 8).fill(.quaternary.opacity(0.6)).padding(.horizontal, -8) } }
                .onHover { hovering = $0 }
                .accessibilityHint("Opens the match")
        } else { row }
    }
    var onOpen: () -> Void = {}

    private var badges: [(Badge, String)] {
        switch item {
        case .cricket(let m): m.teams.map { (store.badge($0), $0.short) }
        case .football(let f): [f.match.home, f.match.away].map { (store.badge($0), $0.short) }
        case .game(let g): [g.game.home, g.game.away].map { (Badge($0), $0.short) }
        case .session(let s): [(Flags.url(s.country).map(Badge.flag) ?? .none, s.country)]
        }
    }
    private var row: some View {
        HStack(spacing: 10) {
            HStack(spacing: 4) { ForEach(Array(badges.enumerated()), id: \.offset) { TeamBadge(badge: $1.0, short: $1.1, size: 22) } }
                .frame(width: 48)
                .accessibilityElement().accessibilityLabel(item.sport.rawValue)
            VStack(alignment: .leading, spacing: 2) {
                if case .game(let g) = item { ViewThatFits(in: .horizontal) { Text(title).lineLimit(1); Text("\(g.game.home.nick) v \(g.game.away.nick)").lineLimit(1) } } else { Text(title).lineLimit(1) }
                Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 12)
            Text(trailing).font(.callout).monospacedDigit().multilineTextAlignment(.trailing).foregroundStyle(isResult ? .primary : .secondary).fixedSize()
        }
        .padding(.vertical, 5)
        .accessibilityElement(children: .combine)
    }
    private var isResult: Bool {
        switch item { case .cricket(let m): m.ended; case .football(let f): f.isFinished; case .game(let g): g.isFinished; case .session: false }
    }
    private var title: String {
        switch item {
        case .cricket(let m): "\(m.teams[0].name) v \(m.teams[1].name)"
        case .football(let f): "\(f.match.home.name) v \(f.match.away.name)"
        case .game(let g): "\(g.game.home.name) v \(g.game.away.name)"
        case .session(let s): s.meetingName
        }
    }
    private var subtitle: String {
        switch item {
        case .cricket(let m): m.ended ? "\(m.title) · \(m.status)" : "\(m.title) · \(m.venue)"
        case .football(let f): f.isFinished ? f.match.competition + (f.pens.map { " · \($0)" } ?? "") + (showsDay ? " · \(When.day(f.match.kickoff, now: store.now))" : "") : [f.match.competition, f.note].compactMap { $0 }.joined(separator: " · ")
        case .game(let g):
            g.isFinished ? ([g.game.overtimes > 0 ? g.game.clockText : "", g.game.note, showsDay ? When.day(g.game.start, now: store.now) : ""].filter { !$0.isEmpty }.joined(separator: " · ").nonEmpty ?? Catalogue.entry(g.game.league)?.name ?? "")
                : g.game.phase == .playing ? "\(Catalogue.entry(g.game.league)?.name ?? "") · \(g.game.clockText)" : [Catalogue.entry(g.game.league)?.name, g.note, g.game.venue.nonEmpty].compactMap { $0 }.joined(separator: " · ")
        case .session(let s): "\(s.name) · \(s.circuit)"
        }
    }
    private var trailing: String {
        switch item {
        case .cricket(let m) where m.ended:
            return m.teams.indices.map { i in "\(m.teams[i].short) \(m.innings(of: i).map(\.score).joined(separator: " & "))" }.joined(separator: "\n")
        case .football(let f) where f.hasScore && (f.isFinished || f.isLive): return "\(f.home!) – \(f.away!)"
        case .game(let g) where g.game.hasScore: return "\(g.game.home.score!) – \(g.game.away.score!)"
        case _ where !item.isTimeKnown: return showsDay ? "\(When.day(item.date, now: store.now))\nTime TBC" : "Time TBC"
        // On two lines, so that the teams keep the room.
        default: return showsDay ? "\(When.day(item.date, now: store.now))\n\(When.time(item.date))" : When.time(item.date)
        }
    }
}

extension String { fileprivate var nonEmpty: String? { isEmpty ? nil : self } }

struct BoardList: View {
    let items: [BoardItem]
    var showsDay = true
    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if index > 0 { Divider() }
                BoardRow(item: item, showsCalendar: true, showsDay: showsDay)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, showsDay ? 10 : 4)
        .background(Theme.card, in: .rect(cornerRadius: 12)).overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.line) }
    }
}

/// Explains a missing key or a failing source. Cached data stays on screen underneath.
struct SourceNotice: View {
    @Environment(Store.self) private var store
    @Environment(\.openSettings) private var openSettings
    let lanes: [Job.Lane]
    let providers: [Provider]
    var body: some View {
        let missing = store.keysLoaded ? providers.filter { store.keys[$0] == nil } : []
        if !missing.isEmpty {
            HStack {
                Label("Add your \(missing.map(\.name).formatted()) key to see \(missing.map { $0.purpose }.formatted()).", systemImage: "key")
                Spacer()
                Button("Open Settings") { openSettings(); NSApp.activate() }
            }
            .padding(12).background(Theme.card, in: .rect(cornerRadius: 10))
        } else if let problem = lanes.compactMap({ store.problems[$0] }).first {
            Label("\(problem.message). Showing the last data received.", systemImage: "exclamationmark.triangle")
                .font(.callout).foregroundStyle(.secondary)
        }
    }
}

struct EmptyNote: View {
    let text: String
    var body: some View { Card { Text(text).foregroundStyle(.secondary) } }
}

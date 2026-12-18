import ScoreDeckCore
import ScoreDeckUI
import SwiftUI

/// Headlines about what is followed. A click opens the publisher's page in the browser.
struct NewsScreen: View {
    enum Tab: String { case mine = "Your teams", cricket = "Cricket", football = "Football", basketball = "Basketball", formula1 = "Formula 1", transfers = "Transfers" }
    @Environment(Store.self) private var store
    @AppStorage("newsTab") private var chosen = Tab.mine
    var body: some View {
        let all = store.data.stories(store.now), tabs = tabs, tab = tabs.contains(chosen) ? chosen : .mine
        let stories = Array(all.filter { shows($0, on: tab) }.prefix(60))
        Page {
            SourceNotice(lanes: [.news], providers: [])
            VStack(alignment: .leading, spacing: 18) {
                PageTabs(items: tabs.map { .init(value: $0, title: $0.rawValue, symbol: symbol($0), colour: colour($0)) }, selection: Binding { tab } set: { chosen = $0 })
                if tab == .transfers { Text("Stories about moves, trades, auctions and loans. Rumours are marked, and nothing here is a list of confirmed deals.").font(.callout).foregroundStyle(.secondary) }
                if let first = stories.first {
                    LeadStory(story: first)
                    StoryDays(stories: Array(stories.dropFirst()))
                } else { EmptyNote(text: store.isRefreshing ? "Loading headlines…" : "No headlines from the last 30 days.") }
            }
            Text("Headlines from \(store.usesESPN ? "The Guardian, ESPNcricinfo and ESPN" : "The Guardian"). Stories open in your browser.").font(.caption).foregroundStyle(.secondary)
        }
    }
    private var tabs: [Tab] {
        let sports: [(Sport, Tab)] = [(.cricket, .cricket), (.football, .football), (.basketball, .basketball), (.formula1, .formula1)]
        let followed = sports.filter { store.data.follows($0.0) }.map(\.1)
        return [.mine] + followed + (followed.contains { $0 != .formula1 } ? [.transfers] : [])
    }
    private func shows(_ story: Story, on tab: Tab) -> Bool {
        switch tab {
        case .mine: !store.data.followed(in: story).isEmpty
        case .cricket: story.sport == .cricket
        case .football: story.sport == .football
        case .basketball: story.sport == .basketball
        case .formula1: story.sport == .formula1
        case .transfers: story.kind != .news && store.data.follows(story.sport)
        }
    }
    private func symbol(_ tab: Tab) -> String {
        switch tab { case .mine: "star"; case .cricket: Sport.cricket.symbol; case .football: Sport.football.symbol; case .basketball: Sport.basketball.symbol; case .formula1: Sport.formula1.symbol; case .transfers: "arrow.left.arrow.right" }
    }
    private func colour(_ tab: Tab) -> Color {
        switch tab { case .mine: Theme.accent; case .cricket: Theme.field; case .football: Theme.sky; case .basketball: Theme.hoop; case .formula1: Theme.sun; case .transfers: Theme.ball }
    }
}

/// Opens a story, with a highlight under the pointer and the address in a menu.
private struct StoryLink<Content: View>: View {
    @Environment(\.openURL) private var openURL
    let story: Story
    @ViewBuilder var content: (Bool) -> Content
    @State private var hovering = false
    var body: some View {
        Button { openURL(story.link) } label: { content(hovering).contentShape(.rect) }
            .buttonStyle(.plain).pointerStyle(.link).onHover { hovering = $0 }
            .contextMenu {
                Button("Open in Browser") { openURL(story.link) }
                Button("Copy Link") { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(story.link.absoluteString, forType: .string) }
            }
            .accessibilityHint("Opens \(story.source.rawValue) in your browser")
    }
}

/// The newest story, with its team's badge behind it.
private struct LeadStory: View {
    @Environment(Store.self) private var store
    let story: Story
    var body: some View {
        let face = store.data.face(of: story)
        StoryLink(story: story) { hovering in
            HStack(spacing: 16) {
                if let face { EntryBadge(entry: face, size: 56) }
                VStack(alignment: .leading, spacing: 7) {
                    Text(story.title).font(.system(.title2, design: .rounded).weight(.bold)).fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.leading)
                    Byline(story: story, now: store.now, showsDay: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right").foregroundStyle(.secondary).opacity(hovering ? 1 : 0)
            }
            .padding(20).frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack(alignment: .trailing) {
                    LinearGradient(colors: [story.sport.colour.opacity(0.28), story.sport.colour.opacity(0.04)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    if let face, face.kind == .team { EntryBadge(entry: face, size: 200).opacity(0.1).rotationEffect(.degrees(-12)).offset(x: 20) }
                }
            }
            .background(Theme.card).clipShape(.rect(cornerRadius: 16))
            .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(hovering ? AnyShapeStyle(story.sport.colour.opacity(0.7)) : AnyShapeStyle(Theme.line)) }
        }
    }
}

/// Headlines under a heading for each day.
struct StoryDays: View {
    @Environment(Store.self) private var store
    let stories: [Story]
    /// On a team's own page every badge would be the same.
    var showsBadge = true
    var body: some View {
        let days = Dictionary(grouping: stories) { Calendar.ist.startOfDay(for: $0.published) }.sorted { $0.key > $1.key }
        VStack(alignment: .leading, spacing: 12) {
            ForEach(days, id: \.key) { day, stories in
                let name = When.day(day, now: store.now)
                VStack(alignment: .leading, spacing: 5) {
                    Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(name == "Today" ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.secondary)).padding(.leading, 4).accessibilityAddTraits(.isHeader)
                    VStack(spacing: 0) {
                        ForEach(Array(stories.enumerated()), id: \.element.id) { index, story in
                            if index > 0 { Divider() }
                            StoryRow(story: story, showsBadge: showsBadge)
                        }
                    }
                    .padding(.horizontal, 16).padding(.vertical, 4)
                    .background(Theme.card, in: .rect(cornerRadius: 12)).overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.line) }
                }
            }
        }
    }
}

private struct StoryRow: View {
    @Environment(Store.self) private var store
    let story: Story
    let showsBadge: Bool
    var body: some View {
        StoryLink(story: story) { hovering in
            HStack(spacing: 12) {
                if showsBadge {
                    Group { if let face = store.data.face(of: story) { EntryBadge(entry: face, size: 26) } else { Image(systemName: story.sport.symbol).foregroundStyle(story.sport.colour) } }.frame(width: 30)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(story.title).fontWeight(.medium).lineLimit(2).multilineTextAlignment(.leading)
                    Byline(story: story, now: store.now, showsDay: false)
                }
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right").font(.caption).foregroundStyle(.secondary).opacity(hovering ? 1 : 0)
            }
            .padding(.vertical, 8)
            .background { if hovering { RoundedRectangle(cornerRadius: 8).fill(.quaternary.opacity(0.6)).padding(.horizontal, -8) } }
        }
    }
}

/// Who published it and when, with a mark on transfer stories.
private struct Byline: View {
    let story: Story
    let now: Date
    let showsDay: Bool
    var body: some View {
        HStack(spacing: 7) {
            if story.kind != .news {
                let colour = story.kind == .rumour ? Theme.sun : Theme.sky
                Text(story.kind == .rumour ? "Rumour" : story.sport == .cricket ? "Auction and trades" : "Transfer").font(.caption2.weight(.bold)).foregroundStyle(colour).padding(.horizontal, 7).padding(.vertical, 2).background(colour.opacity(0.16), in: .capsule)
            }
            Text("\(Text(story.source.rawValue).fontWeight(.semibold)), \(When.since(story.published, now: now, showsDay: showsDay))").font(.caption).foregroundStyle(.secondary)
        }
    }
}

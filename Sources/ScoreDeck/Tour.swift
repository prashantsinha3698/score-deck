import ScoreDeckCore
import SwiftUI

/// The tour of the window: one small note at a time, pointing at the real thing.
enum TourStop: CaseIterable {
    case overview, team, refresh, settings

    /// The first thing followed, as it is listed in the sidebar.
    @MainActor static func team(_ store: Store) -> Place? {
        guard let entry = store.data.following.first?.entry else { return nil }
        return entry.kind == .sport ? .screen(.formula1) : .entry(entry.id)
    }
    @MainActor static func all(_ store: Store) -> [TourStop] { allCases.filter { $0 != .team || team(store) != nil } }

    @MainActor func words(_ store: Store) -> (title: String, text: String) {
        switch self {
        case .overview: ("Start here", "Overview shows what is on now, what is next and the latest results, for everything you follow. Click a match to open it.")
        case .team where TourStop.team(store) == .screen(.formula1): ("Formula 1", "The race weekend, both championships and the calendar each have a tab.")
        case .team where TourStop.team(store)?.entry?.sport == .formula1: ("Every team has a page", "Its drivers, the calendar, the last race, the championship and news. Options, at the top right, chooses where the team may appear.")
        case .team: ("Every team has a page", "Fixtures, results, its table and news each have a tab. Options, at the top right, chooses where the team may appear.")
        case .refresh: ("Scores update by themselves", "Use this only when you cannot wait. The menu bar, notch and widgets stay up to date after you close this window.")
        case .settings: ("Change anything here", "Teams and their order, keys, the notch, reminders and sources. The tour is also here, and in the Help menu.")
        }
    }
}

extension View {
    /// Where the tour's note appears. `when` is for rows that are made by the same code.
    @ViewBuilder func tourStop(_ stop: TourStop, when applies: Bool = true, edge: Edge = .bottom) -> some View { if applies { modifier(TourNote(stop: stop, edge: edge)) } else { self } }
}

private struct TourNote: ViewModifier {
    @Environment(Store.self) private var store
    let stop: TourStop
    let edge: Edge
    func body(content: Content) -> some View {
        // A click elsewhere closes the note, and that ends the tour. Moving on has already changed the stop by then.
        content.popover(isPresented: Binding { store.tourNote == stop } set: { if !$0, store.tourNote == stop { store.moveTour(to: nil) } }, arrowEdge: edge) { TourCard(stop: stop).environment(store) }
    }
}

struct TourCard: View {
    @Environment(Store.self) private var store
    let stop: TourStop
    var body: some View {
        let stops = TourStop.all(store), index = stops.firstIndex(of: stop) ?? 0, words = stop.words(store)
        VStack(alignment: .leading, spacing: 6) {
            Text(words.title).font(.headline)
            Text(words.text).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack {
                Text("\(index + 1) of \(stops.count)").font(.caption).monospacedDigit().foregroundStyle(.secondary)
                Spacer()
                if index + 1 < stops.count {
                    Button("End tour") { store.moveTour(to: nil) }.buttonStyle(.borderless)
                    Button("Next") { store.moveTour(to: stops[index + 1]) }.keyboardShortcut(.defaultAction)
                } else { Button("Done") { store.moveTour(to: nil) }.keyboardShortcut(.defaultAction) }
            }
            .padding(.top, 6)
        }
        // The sidebar allows its rows one line, and a note inherits that.
        .lineLimit(nil).padding(16).frame(width: 300)
    }
}

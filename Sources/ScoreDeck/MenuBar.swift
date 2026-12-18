import ScoreDeckCore
import ScoreDeckUI
import SwiftUI

struct MenuBarLabel: View {
    let store: Store
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        Group {
            if let text = store.menuBarText { Text(text).monospacedDigit() }
            else { Image(nsImage: Mark.glyph).accessibilityLabel("ScoreDeck") }
        }
        .onAppear {
            // The menu bar is always there, so it opens the window for the notch, which is outside SwiftUI's scenes.
            store.openMain = { NSApp.setActivationPolicy(.regular); openWindow(id: "main"); NSApp.activate() }
            store.notch.onOpen = { moment in
                // Samples from Settings belong to no match.
                if moment.sport == .formula1 { UserDefaults.standard.set(Screen.formula1.rawValue, forKey: "screen"); store.path = [] }
                else if moment.match != "sample" { store.path = [moment.isFootball ? .football(moment.match) : moment.sport == .basketball ? .game(moment.match) : .cricket(moment.match)] }
                store.openMain()
            }
        }
    }
}

struct MenuBarPanel: View {
    @Environment(Store.self) private var store
    @Environment(\.openSettings) private var openSettings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            let missing = store.neededKeys.filter { store.keys[$0] == nil }
            if store.isNew { Label("Open ScoreDeck to set it up.", systemImage: "star").font(.callout) }
            else if store.keysLoaded, store.keys.isEmpty, !missing.isEmpty {
                Label("Add your \(missing.map(\.name).formatted()) key in Settings to see \(missing.map(\.purpose).formatted()).", systemImage: "key").font(.callout)
            }
            let on = store.onNow
            ForEach(on.prefix(RefreshRules.closely)) { item in
                Button { if let route = item.route { open(route) } } label: { BoardCard(item: item, compact: true).contentShape(.rect) }
                    .buttonStyle(.plain).celebrates(item.id, store)
                Divider()
            }
            Text("Next up").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            VStack(spacing: 0) { ForEach(store.upcoming(on.isEmpty ? 5 : 4)) { BoardRow(item: $0, onOpen: { store.openMain(); dismiss() }) } }
            Divider()
            HStack {
                Button("Open ScoreDeck") { store.openMain(); dismiss() }
                Spacer()
                RefreshButton().labelStyle(.iconOnly)
                Button("Settings", systemImage: "gearshape") { openSettings(); NSApp.activate(); dismiss() }.labelStyle(.iconOnly).help("Settings")
                Button("Quit completely", systemImage: "power") { AppDelegate.quitCompletely() }.labelStyle(.iconOnly).help("Quit completely, and stop following matches")
            }
            .buttonStyle(.borderless)
        }
        .padding(14).frame(width: 360).tint(Theme.accent)
    }
    private func open(_ route: MatchRoute) { store.path = [route]; store.openMain(); dismiss() }
}

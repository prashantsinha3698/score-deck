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
            UpdateNotice()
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
        .padding(14).frame(width: 360).fixedSize(horizontal: false, vertical: true).tint(Theme.accent).background(WindowFit())
    }
    private func open(_ route: MatchRoute) { store.path = [route]; store.openMain(); dismiss() }
}

/// Keeps the panel's window as tall as what is in it, with the top edge still.
/// On macOS 15, and for an app built to run there, the window grows when a match starts but keeps that height when it ends.
private struct WindowFit: NSViewRepresentable {
    func makeNSView(context: Context) -> FitView { FitView() }
    func updateNSView(_ view: FitView, context: Context) {}

    /// It lies behind the content, so it always has the content's size.
    final class FitView: NSView {
        override func setFrameSize(_ size: NSSize) { super.setFrameSize(size); fitSoon() }
        override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); fitSoon() }
        /// Not during layout, which is when the size changes.
        private func fitSoon() { DispatchQueue.main.async { [weak self] in self?.fit() } }
        private func fit() {
            guard let window, bounds.height > 0 else { return }
            var frame = window.frame
            let height = window.frameRect(forContentRect: bounds).height.rounded(.up)
            guard abs(frame.height - height) >= 1 else { return }
            frame.origin.y += frame.height - height
            frame.size.height = height
            window.setFrame(frame, display: true)
        }
    }
}

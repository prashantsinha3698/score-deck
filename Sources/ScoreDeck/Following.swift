import ScoreDeckCore
import ScoreDeckUI
import SwiftUI

/// Settings, Following: what is followed, in what order, and where each may appear.
struct FollowingSettings: View {
    @Environment(Store.self) private var store
    @State private var isAdding = false
    var body: some View {
        @Bindable var store = store
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 0) {
                Text("Drag to change the order. The first one live leads the menu bar and widgets.").font(.callout).foregroundStyle(.secondary)
                Spacer(minLength: 12)
                Button("Add…", systemImage: "plus") { isAdding = true }
            }
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    Spacer()
                    ForEach(["Overview", "Notch", "Reminders"], id: \.self) { Text($0).frame(width: FollowRow.column) }
                    Color.clear.frame(width: 30, height: 1)
                }
                .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 16).padding(.vertical, 6)
                Divider()
                if store.follows.isEmpty { ContentUnavailableView("Nothing followed yet", systemImage: "star", description: Text("Add a team, a league or Formula 1.")) } else {
                    List {
                        ForEach($store.follows) { $follow in FollowRow(follow: $follow) { store.follows.removeAll { $0.id == follow.id } } }
                            .onMove { store.follows.move(fromOffsets: $0, toOffset: $1) }
                    }
                    .listStyle(.plain).scrollContentBackground(.hidden)
                }
            }
            .background(.quaternary.opacity(0.35), in: .rect(cornerRadius: 10))
            .frame(maxHeight: .infinity)
            VStack(alignment: .leading, spacing: 4) {
                if let cost { Text(cost.text).foregroundStyle(cost.isHigh ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary)) }
                Text("Overview also covers the menu bar and widgets. Leagues start without the notch and reminders, because many matches can be on at once.").foregroundStyle(.secondary)
            }
            .font(.caption).fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .sheet(isPresented: $isAdding) {
            VStack(spacing: 0) {
                FollowPicker(chosen: $store.follows)
                Divider()
                HStack { Spacer(); Button("Done") { isAdding = false }.keyboardShortcut(.defaultAction) }.padding(14)
            }
            .frame(width: 560, height: 620)
        }
    }
    /// CricketData is the only source with a small daily limit.
    private var cost: (text: String, isHigh: Bool)? {
        let needs = RefreshRules.cricketNeeds(store.data, now: store.now, espn: store.usesESPN)
        guard needs > 0 else { return nil }
        let left = store.data.quota.map { " \($0.remaining(store.now)) left today." } ?? ""
        // Without ESPN, live scores need most of the allowance.
        let isHigh = needs > (store.usesESPN ? 80 : 40)
        return ("Your cricket uses about \(needs) of CricketData's 100 requests a day\(store.usesESPN ? "" : ", before live scores").\(left)\(isHigh ? " Following fewer cricket teams would help." : "")", isHigh)
    }
}

private struct FollowRow: View {
    static let column = 74.0
    @Environment(Store.self) private var store
    @Binding var follow: Follow
    let remove: () -> Void
    var body: some View {
        let entry = Catalogue.entry(follow.id)
        HStack(spacing: 0) {
            HStack(spacing: 10) {
                if let entry { EntryBadge(entry: entry, size: 28) }
                VStack(alignment: .leading, spacing: 1) {
                    Text(entry?.name ?? "No longer covered").lineLimit(1)
                    Text(entry?.about ?? "This team has left the leagues ScoreDeck covers.").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            ForEach([("Overview", $follow.overview), ("Notch", $follow.notch), ("Reminders", $follow.reminders)], id: \.0) { name, isOn in
                Toggle(name, isOn: isOn).labelsHidden().toggleStyle(.checkbox).frame(width: Self.column).disabled(entry == nil).accessibilityLabel("\(entry?.name ?? ""), \(name)")
            }
            Button("Stop following", systemImage: "minus.circle", action: remove).labelStyle(.iconOnly).buttonStyle(.borderless).foregroundStyle(.secondary).frame(width: 30).help("Stop following")
        }
        .padding(.vertical, 3)
    }
}

/// The first launch: what to follow, then only the keys that needs.
struct Welcome: View {
    @Environment(Store.self) private var store
    @State private var chosen: [Follow] = []
    @State private var showsSources = false
    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 4) {
                Text(showsSources ? "Where scores come from" : "What do you follow?").font(.title2.weight(.semibold))
                Text(showsSources ? "Some services need a key, which is free. You can do all of this later in Settings." : "Choose teams, leagues or Formula 1. You can change this at any time in Settings.")
                    .foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .padding([.top, .horizontal], 20).padding(.bottom, 6)
            if showsSources {
                Form {
                    ForEach(store.neededKeys) { KeyRow(provider: $0) }
                    SwiftUI.Section { ESPNToggle() } header: { Text("Optional") } footer: { Text(ESPNToggle.note) }
                }
                .formStyle(.grouped)
            } else { FollowPicker(chosen: $chosen) }
            Divider()
            HStack {
                Text(showsSources ? "" : chosen.isEmpty ? "Nothing chosen yet" : "\(chosen.count) chosen").foregroundStyle(.secondary)
                Spacer()
                if showsSources { Button("Done") { store.isNew = false }.keyboardShortcut(.defaultAction) }
                else { Button("Continue") { store.follows = chosen; showsSources = true }.keyboardShortcut(.defaultAction).disabled(chosen.isEmpty) }
            }
            .padding(14)
        }
        .frame(width: 600, height: 660)
    }
}

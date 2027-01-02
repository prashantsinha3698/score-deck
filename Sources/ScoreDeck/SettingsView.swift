import ScoreDeckCore
import ScoreDeckUI
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    /// "Check for Updates" in the app menu opens the first page.
    @AppStorage("settingsPage") private var page = "general"
    var body: some View {
        TabView(selection: $page) {
            Tab("General", systemImage: "gearshape", value: "general") { GeneralSettings() }
            Tab("Following", systemImage: "star", value: "following") { FollowingSettings() }
            Tab("Notch", systemImage: "macbook", value: "notch") { NotchSettings() }
            Tab("Reminders", systemImage: "bell", value: "reminders") { ReminderSettings() }
            Tab("Keys", systemImage: "key", value: "keys") { KeySettings() }
            Tab("Sources", systemImage: "antenna.radiowaves.left.and.right", value: "sources") { SourceSettings() }
        }
        .frame(width: 540, height: 480)
    }
}

struct GeneralSettings: View {
    @Environment(Store.self) private var store
    @AppStorage(Appearance.key) private var appearance = Appearance.system
    var body: some View {
        @Bindable var store = store
        Form {
            SwiftUI.Section { LoginToggle() } footer: { Text("Scores update only while ScoreDeck is running.") }
            UpdateSettings()
            SwiftUI.Section {
                Toggle("Keep running in the background after Quit", isOn: $store.staysOn)
            } footer: { Text("Quit closes the window and the Dock icon, but ScoreDeck stays in the menu bar and keeps following matches for the notch and widgets. To stop it fully, click the menu bar item, then the power button.") }
            SwiftUI.Section {
                Picker("Appearance", selection: $appearance) { ForEach(Appearance.allCases) { Text($0.rawValue).tag($0) } }
                    .pickerStyle(.segmented).onChange(of: appearance) { $1.apply() }
            }
            SwiftUI.Section {
                Toggle("Celebrate big moments", isOn: $store.celebrates)
            } footer: { Text("Sixes, wickets, hundreds, goals and wins pop up on the match and in the menu bar.") }
            SwiftUI.Section("Saved scores and pictures") {
                LabeledContent("Scores, badges and photos are kept on this Mac") { Button("Clear and reload") { store.clearCache() } }
            }
            SwiftUI.Section("Getting to know ScoreDeck") {
                LabeledContent("Choose teams and add keys step by step") { Button("Set up again") { store.welcomeAgain() } }
                LabeledContent("See what is where in the window") { Button("Take the tour") { store.startTour() } }
            }
        }
        .formStyle(.grouped)
    }
}

struct LoginToggle: View {
    @State private var status = SMAppService.mainApp.status
    @State private var failed = false
    var body: some View {
        Toggle("Open at login", isOn: Binding { status == .enabled } set: { wanted in
            do { try LoginItem.set(wanted); failed = false } catch { failed = true }
            status = SMAppService.mainApp.status
        })
        // It can also be changed in System Settings while this page is open.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in status = SMAppService.mainApp.status; if status == .enabled { failed = false } }
        if status == .requiresApproval {
            LabeledContent("Turned off in System Settings. Turn on ScoreDeck there.") { Button("Open Login Items") { SMAppService.openSystemSettingsLoginItems() } }
        } else if failed { Text("macOS did not allow this change.").foregroundStyle(.red) }
    }
}

struct NotchSettings: View {
    @Environment(Store.self) private var store
    var body: some View {
        @Bindable var store = store
        Form {
            SwiftUI.Section {
                Toggle("Show moments at the notch", isOn: $store.showsNotch)
                LabeledContent("Preview") {
                    Menu("Play one") { ForEach(Moment.samples(), id: \.name) { sample in Button(sample.name) { store.notch.preview([sample.moment]) } } }.fixedSize()
                    Button("Play a few") { store.notch.preview(Moment.samples().filter { ["Bowled", "Six", "Red card", "Goal"].contains($0.name) }.map(\.moment)) }
                }
            } footer: { Text("They grow out of the notch for a few seconds, and a click opens the match. If Vorssaint is running, they open around its island and wait while it is open. Live moments need ESPN, which is off until you turn it on in Sources.") }
            ForEach(NotchChoice.groups, id: \.name) { group in
                SwiftUI.Section {
                    if group.name == "Formula 1" {
                        let drivers = (store.data.f1Drivers?.value ?? []).sorted { $0.surname < $1.surname }
                        Picker("Your driver", selection: $store.favouriteDriver) {
                            Text("None").tag("")
                            ForEach(drivers) { Text($0.name).tag($0.surname) }
                            // Kept even if they have left the grid.
                            if !store.favouriteDriver.isEmpty, !drivers.contains(where: { $0.surname == store.favouriteDriver }) { Text(store.favouriteDriver).tag(store.favouriteDriver) }
                        }
                    }
                    ForEach(group.choices) { choice in
                        Toggle(choice.name, isOn: Binding { !store.notchHidden.contains(choice) } set: { if $0 { store.notchHidden.remove(choice) } else { store.notchHidden.insert(choice) } })
                    }
                } header: { Text(group.name) } footer: { if group.name == "Formula 1" { Text("From qualifying, sprints and races. Places are for your driver and the drivers of teams you follow. A new leader or place shows once it has lasted about 10 seconds, so pit stops do not set off a string of cards.") } }
                .disabled(!store.showsNotch)
            }
        }
        .formStyle(.grouped)
    }
}

struct ReminderPicker: View {
    @Environment(Store.self) private var store
    var body: some View {
        @Bindable var store = store
        Picker("Remind me before a start", selection: $store.remindMinutes) {
            Text("Off").tag(0)
            ForEach([5, 10, 15, 30], id: \.self) { Text("\($0) minutes before").tag($0) }
            Text("1 hour before").tag(60)
        }
    }
}

/// Asks macOS for permission first, shows a green tick once it is given, and only then offers the switch.
struct NotificationRows: View {
    @Environment(Store.self) private var store
    @State private var permission: Reminders.Permission?
    @State private var isAsking = false
    var body: some View {
        Group {
            LabeledContent {
                switch permission {
                case .allowed: Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(Theme.field)
                case .notAsked: Button(isAsking ? "Waiting for your answer…" : "Allow notifications…", action: ask).disabled(isAsking)
                case .denied: Button("Open System Settings") { NSWorkspace.shared.open(Reminders.systemSettings) }
                case .blocked, nil: EmptyView()
                }
            } label: {
                Text("Permission from macOS")
                switch permission {
                case .notAsked where isAsking: Text("macOS is asking at the top right of your screen. Choose Allow there.")
                case .denied: Text("Notifications are off for ScoreDeck. Turn on Allow notifications there, then come back.")
                case .blocked: Text("macOS does not allow this from where ScoreDeck is now. Move it to your Applications folder and open it again.")
                default: EmptyView()
                }
            }
            Toggle("Also send a notification", isOn: Binding { store.notifies && permission == .allowed } set: { store.notifies = $0 })
                .disabled(permission != .allowed || store.remindMinutes == 0)
        }
        .task {
            // The answer can come from the pop-up or from System Settings, and macOS does not say when it does.
            while !Task.isCancelled {
                if permission != .blocked { permission = await Reminders.permission() }
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }
    private func ask() {
        isAsking = true
        Task {
            permission = await Reminders.ask()
            isAsking = false
            // They have just asked for these, so start with them on.
            if permission == .allowed { store.notifies = true }
        }
    }
}

struct ReminderSettings: View {
    @Environment(Store.self) private var store
    var body: some View {
        @Bindable var store = store
        let coming = store.fixtures, missing = coming.filter { !store.calendar.has($0) }
        Form {
            SwiftUI.Section {
                ReminderPicker()
                Toggle("Count down the last 10 seconds", isOn: $store.countsDown)
            } footer: { Text("For the teams and leagues with Reminders ticked in Following. Both appear at the notch while ScoreDeck is running. The countdown follows the published start time and is skipped when the live feed reports a delay.") }
            SwiftUI.Section { NotificationRows() } footer: { Text("macOS delivers these even when ScoreDeck is closed.") }
            SwiftUI.Section {
                LabeledContent(coming.isEmpty ? "No matches with a known start time yet" : missing.isEmpty ? "All \(coming.count) coming matches are in your calendar" : "\(missing.count) coming \(missing.count == 1 ? "match is" : "matches are") not in your calendar") {
                    Button("Add to Calendar") { Task { await store.addToCalendar(missing) } }.disabled(missing.isEmpty)
                }
                if let problem = store.calendar.problem { Text(problem.rawValue).foregroundStyle(.red) }
            } header: { Text("Calendar") } footer: { Text("To add one match, use the calendar button beside it in the fixtures. ScoreDeck can only add events, not read your calendar, so it cannot move one if a match is rescheduled.") }
        }
        .formStyle(.grouped)
    }
}

struct KeySettings: View {
    @Environment(Store.self) private var store
    @State private var importing = false
    @State private var isTesting = false
    @State private var results: [String] = []
    var body: some View {
        Form {
            ForEach(Provider.allCases) { KeyRow(provider: $0) }
            SwiftUI.Section {
                LabeledContent("Have them in a file?") {
                    if isTesting { ProgressView().controlSize(.small) }
                    Button("Import from a .env file…") { importing = true }.disabled(isTesting)
                }
                ForEach(results, id: \.self) { Text($0).foregroundStyle(.secondary) }
            } footer: { Text("Keys are stored in your Mac's Keychain and sent only to their own service.") }
            SwiftUI.Section {
                LabeledContent("ESPN", value: store.usesESPN ? "Live scores, scorecards, cups, and cricket and NBA tables" : "Off. You can turn it on in Sources")
                LabeledContent("TheSportsDB", value: "IPL badges, and cups while ESPN is off")
                LabeledContent("OpenF1", value: "Formula 1 schedule and drivers")
                LabeledContent("Jolpica", value: "Formula 1 results and standings")
                LabeledContent("Wikidata and Wikimedia Commons", value: "Photos of players, and managers")
            } header: { Text("No key needed") }
        }
        .formStyle(.grouped)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.data]) { result in
            guard case .success(let url) = result else { return }
            isTesting = true; results = []
            Task {
                let found = await store.importKeys(from: url)
                results = found.isEmpty ? ["No keys were found in that file."] : found.map { "\($0.provider.name): \(KeyRow.outcome($0.check, isSaved: $0.isSaved))" }
                isTesting = false
            }
        }
        .fileDialogBrowserOptions(.includeHiddenFiles)
    }
}

struct KeyRow: View {
    @Environment(Store.self) private var store
    let provider: Provider
    @State private var draft = ""
    @State private var isTesting = false
    @State private var isRemoving = false
    @State private var result: (text: String, isGood: Bool)?

    private var isSaved: Bool { store.keys[provider] != nil }
    var body: some View {
        SwiftUI.Section {
            LabeledContent {
                Label(status.text, systemImage: "circle.fill").labelStyle(StatusLabel(colour: status.colour))
            } label: {
                Text(provider.name).font(.headline)
                Text(about)
            }
            HStack { step(1); Text("Create a free account"); Spacer(); Link("Open \(provider.site)", destination: provider.signup) }
            HStack { step(2); Text(provider.whereToCopy) }
            HStack {
                step(3)
                SecureField("Key", text: $draft, prompt: Text(isSaved ? "Paste a new key to replace the saved one" : "Paste it here")).labelsHidden().textFieldStyle(.roundedBorder).onSubmit(save)
                    .accessibilityLabel("\(provider.name) key")
                if isTesting { ProgressView().controlSize(.small) }
                Button("Save and test", action: save).disabled(isTesting || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            if let result { Text(result.text).foregroundStyle(result.isGood ? AnyShapeStyle(.green) : AnyShapeStyle(.red)) }
            LabeledContent {
                if isSaved { Button("Remove key…") { isRemoving = true } }
            } label: { Text(provider.without).foregroundStyle(.secondary) }
        }
        .confirmationDialog("Remove the \(provider.name) key?", isPresented: $isRemoving) {
            Button("Remove", role: .destructive) { result = store.setKey(nil, for: provider) ? nil : ("The Keychain did not remove the key.", false) }
        } message: { Text("\(provider.without) You can paste the key again later.") }
    }
    private func step(_ number: Int) -> some View { Text("\(number)").monospacedDigit().foregroundStyle(.secondary).frame(width: 14, alignment: .leading) }
    private var about: String {
        guard provider == .cricketData, isSaved, let quota = store.data.quota else { return provider.about }
        return "\(provider.about) \(quota.remaining(store.now)) left today."
    }
    private var status: (text: String, colour: Color) {
        if !store.keysLoaded { return ("Reading the Keychain", .secondary) }
        guard isSaved else { return ("No key", .secondary) }
        if let problem = store.problems[provider.lane] { return (problem.message, .orange) }
        return store.answered.contains(provider.lane) ? ("Working", .green) : ("Saved", .green)
    }
    private func save() {
        let key = draft
        guard !isTesting, !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        isTesting = true; result = nil
        Task {
            let (check, isSaved) = await store.tryKey(key, for: provider)
            if isSaved { draft = "" }
            result = (Self.outcome(check, isSaved: isSaved), isSaved)
            isTesting = false
        }
    }
    static func outcome(_ check: KeyCheck, isSaved: Bool) -> String {
        switch check {
        case _ where !isSaved && check.isKept(replacing: true): "The key works, but the Keychain did not save it."
        case .working: "Saved, and it works."
        case .limited: "Saved. \(check.message)."
        case .refused: "Not saved. \(check.message)"
        case .unsure: "\(isSaved ? "Saved." : "Not saved, so the old key stays.") \(check.message)."
        }
    }
}

/// A small coloured dot before the words.
private struct StatusLabel: LabelStyle {
    let colour: Color
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) { configuration.icon.font(.system(size: 8)).foregroundStyle(colour); configuration.title }
    }
}

/// ESPN's switch. Turning it on says first what that means, because nobody else can decide it for them.
struct ESPNToggle: View {
    static let note = "Close to live, but unofficial. Without it, cricket scores come from CricketData and can run half an hour behind, live football comes from PitchAPI, basketball from BALLDONTLIE, and there are no scorecards and few live moments at the notch."
    @Environment(Store.self) private var store
    @State private var asks = false
    var body: some View {
        Toggle("Use ESPN for live scores, scorecards and news", isOn: Binding { store.usesESPN } set: { if $0 { asks = true } else { store.usesESPN = false } })
            .asksAboutESPN($asks)
    }
}

extension View {
    /// The one question that turns ESPN on, wherever it is asked from.
    func asksAboutESPN(_ asks: Binding<Bool>) -> some View { modifier(ESPNQuestion(asks: asks)) }
}

private struct ESPNQuestion: ViewModifier {
    @Environment(Store.self) private var store
    @Binding var asks: Bool
    func body(content: Content) -> some View {
        content.alert("Turn on ESPN's unofficial feed?", isPresented: $asks) {
            Button("Turn On") { store.usesESPN = true }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("ESPN's terms do not allow apps to read its scores automatically, even for personal use. ScoreDeck has no agreement with ESPN, so this is your own choice and responsibility. ESPN may change or block the feed at any time.")
        }
    }
}

struct SourceSettings: View {
    @Environment(Store.self) private var store
    var body: some View {
        @Bindable var store = store
        Form {
            SwiftUI.Section {
                ESPNToggle()
                if store.usesESPN {
                    LabeledContent("Live connection") {
                        if let problem = store.problems[.espn] { Text(problem.message).foregroundStyle(.orange) } else { Text(store.isFollowing ? "Connected" : "Waits for a match") }
                    }
                }
            } footer: { Text(ESPNToggle.note) }
            SwiftUI.Section {
                Toggle("Show news", isOn: $store.showsNews)
                if store.showsNews {
                    row("The Guardian", "Cricket, football, basketball, Formula 1 and transfers.", .news, newest { $0.hasPrefix("The Guardian") })
                    if store.usesESPN { row("ESPNcricinfo and ESPN", "Cricket, your clubs and transfer rumours.", .news, newest { $0.hasPrefix("ESPN") }) }
                }
            } footer: { Text("Only headlines are saved. A click opens the story in your browser. They are read again every 30 minutes while this app's window is open.") }
            row("CricketData", "Cricket fixtures, results and career figures. 100 requests a day.", .cricket, (store.data.matchDetails.values.map(\.fetchedAt) + store.data.cricketSearches.values.map(\.fetchedAt)).max())
            row("football-data.org", "Football fixtures, results and tables. Scores are delayed.", .footballData, (store.data.clubMatches.values.map(\.fetchedAt) + [store.data.leagueMatches?.fetchedAt].compactMap { $0 }).max())
            row("PitchAPI", store.usesESPN ? "Live football scores, as a reserve for ESPN." : "Live football scores.", .pitch, store.data.pitchLive?.values.map(\.fetchedAt).max() ?? store.data.pitchRefs?.fetchedAt)
            row("BALLDONTLIE", store.usesESPN ? "Basketball scores, as a reserve for ESPN. Five requests a minute." : "Basketball fixtures and scores, five requests a minute. Tables are worked out from them.", .ballDontLie, store.data.gameLists?.filter { $0.key.hasSuffix("keyed") }.values.max())
            row("TheSportsDB", "Cricket and basketball badges, and cup fixtures while ESPN is off.", .sportsDB, store.data.cupMatches.values.map(\.fetchedAt).max())
            row("OpenF1", "Race weekend schedule and driver photos.", .openF1, store.data.f1Sessions?.fetchedAt)
            row("Jolpica", "F1 results and standings.", .jolpica, store.data.f1Season?.fetchedAt)
            LabeledContent {
                Text(([store.data.faces?.values.map(\.fetchedAt).max(), store.data.managers?.values.map(\.fetchedAt).max()].compactMap { $0 }.max()).map { When.ago($0, now: store.now) } ?? "No data yet")
            } label: { Text("Wikidata and Wikimedia Commons"); Text("Managers, and photos of players that people have shared freely. Asked when you open a match.") }
            Text("Football data provided by the Football-Data.org API. ScoreDeck is not affiliated with any league, team or Formula 1.").font(.caption).foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
    }
    private func newest(_ isWanted: (String) -> Bool) -> Date? { store.data.news?.filter { isWanted($0.key) }.values.map(\.fetchedAt).max() }
    private func row(_ name: String, _ purpose: String, _ lane: Job.Lane, _ fetched: Date?) -> some View {
        LabeledContent {
            if let problem = store.problems[lane] { Text(problem.message).foregroundStyle(.orange) }
            else { Text(fetched.map { When.ago($0, now: store.now) } ?? "No data yet") }
        } label: { Text(name); Text(purpose) }
    }
}

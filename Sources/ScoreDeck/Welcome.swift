import ScoreDeckCore
import ScoreDeckUI
import SwiftUI

/// The first launch, one step at a time: what to follow, how live, only the keys that needs, and where scores appear.
/// It can be opened again from Settings or the Help menu, and then starts from what is already chosen.
struct Welcome: View {
    @Environment(Store.self) private var store
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var chosen: [Follow] = []
    @State private var goesBack = false

    private var steps: [SetupStep] { SetupStep.steps(needsKeys: chosen.isEmpty || !store.neededKeys.isEmpty) }
    private var index: Int { (store.setup ?? .hello).place(in: steps) }

    var body: some View {
        let step = steps[index]
        VStack(spacing: 0) {
            Group {
                switch step {
                case .hello: HelloStep()
                case .teams: page("What do you follow?", "Choose teams, leagues or Formula 1. A click adds one, and another click takes it out.") { FollowPicker(chosen: $chosen) }
                case .live: page("How live should it be?", "You can change this at any time in Settings, under Sources.") { LiveStep() }
                case .keys: page("Add your free \(store.neededKeys.count == 1 ? "key" : "keys")", "What you follow needs \(store.neededKeys.count == 1 ? "one service. It" : "\(store.neededKeys.count) services. Each") gives you a key of your own, which stays in your Mac's Keychain.") { KeysStep() }
                case .places: page("Where scores appear", "Try each one in the picture.") { PlacesStep() }
                case .ready: page("You are ready", "Check your choices, then set your reminders.") { ReadyStep() }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .id(step).transition(still ? .opacity : .asymmetric(insertion: .push(from: goesBack ? .leading : .trailing), removal: .opacity))
            Divider()
            footer(step)
        }
        .frame(width: 620, height: 660).background(Theme.background).clipped().tint(Theme.accent)
        .onAppear { chosen = store.follows }
    }

    private func page(_ title: String, _ detail: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(spacing: 0) {
            VStack(spacing: 4) {
                Text(title).font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
                Text(detail).foregroundStyle(.secondary).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            .padding([.top, .horizontal], 22).padding(.bottom, 8)
            content().frame(maxHeight: .infinity, alignment: .top)
        }
    }

    // MARK: Moving about

    private func footer(_ step: SetupStep) -> some View {
        ZStack {
            StepDots(count: steps.count, index: index) { go(to: $0) }
            HStack(spacing: 10) {
                if index > 0 { Button("Back") { go(to: index - 1) } }
                Spacer()
                switch step {
                case .hello:
                    if !store.isNew { Button("Close") { store.setup = nil }.keyboardShortcut(.cancelAction) }
                    Button("Get started") { go(to: 1) }.keyboardShortcut(.defaultAction)
                case .teams:
                    Button(chosen.isEmpty ? "Continue" : "Continue with \(chosen.count)") { go(to: index + 1) }.keyboardShortcut(.defaultAction).disabled(chosen.isEmpty)
                case .keys where !store.missingKeys.isEmpty:
                    // Not the default button, so Return in a key's field tests the key and does not leave.
                    Button("Skip for now") { go(to: index + 1) }
                case .ready:
                    Button("Finish") { store.setup = nil }
                    Button("Take the tour") { store.startTour() }.keyboardShortcut(.defaultAction)
                default:
                    Button("Continue") { go(to: index + 1) }.keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(14)
    }
    private func go(to new: Int) {
        let leaving = steps[index]
        goesBack = new < index
        if leaving == .teams, !chosen.isEmpty { store.follows = chosen; store.isNew = false }
        // Read again, because what is followed decides whether there is a step about keys.
        let steps = steps
        guard steps.indices.contains(new) else { return }
        withAnimation(still ? .easeInOut(duration: 0.15) : .snappy(duration: 0.35)) { store.setup = steps[new] }
    }
}

extension Store {
    var missingKeys: [Provider] { neededKeys.filter { keys[$0] == nil } }
}

/// Where you are. Steps already done can be clicked.
private struct StepDots: View {
    let count: Int
    let index: Int
    let go: (Int) -> Void
    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<count, id: \.self) { number in
                Button { if number < index { go(number) } } label: {
                    Capsule().fill(number <= index ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.quaternary)).frame(width: number == index ? 20 : 8, height: 8).padding(3).contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("Step \(index + 1) of \(count)")
    }
}

// MARK: Hello

private struct HelloStep: View {
    @State private var signal = Signal.six
    @State private var plays = [Sport.football: 0, .basketball: 0, .formula1: 0]
    private static let signals: [Signal] = [.six, .four, .out, .wide, .noBall]
    var body: some View {
        VStack(spacing: 26) {
            HStack(spacing: 12) {
                ForEach(Sport.allCases, id: \.self) { sport in
                    Button { play(sport) } label: {
                        Official(sport, height: 78, signal: signal).id(plays[sport] ?? 0)
                    }
                    .buttonStyle(.plain).pointerStyle(.link).help("Click me").accessibilityLabel(sport.rawValue)
                }
            }
            VStack(spacing: 8) {
                Text("Welcome to ScoreDeck").font(.largeTitle.weight(.bold)).accessibilityAddTraits(.isHeader)
                Text("Live cricket, football, basketball and Formula 1 on your Mac.").font(.title3).foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 12) {
                line("star", "Follow only the teams and leagues you care about")
                line("menubar.rectangle", "See the score in the menu bar, at the notch and on your desktop")
                line("lock", "Free, with no ads and no tracking")
            }
            .font(.body)
        }
        .padding(30)
    }
    private func line(_ symbol: String, _ text: String) -> some View {
        Label { Text(text) } icon: { Image(systemName: symbol).foregroundStyle(Theme.accent).frame(width: 24) }
    }
    /// The umpire goes through the signals. The others do their own again.
    private func play(_ sport: Sport) {
        if sport == .cricket { signal = Self.signals[((Self.signals.firstIndex(of: signal) ?? 0) + 1) % Self.signals.count] } else { plays[sport, default: 0] += 1 }
    }
}

// MARK: How live

private struct LiveStep: View {
    @Environment(Store.self) private var store
    @State private var asks = false
    var body: some View {
        VStack(spacing: 12) {
            choice("Free services only", isOn: !store.usesESPN, [
                ("checkmark", "Fixtures, results, tables and news"),
                ("checkmark", "Live football in the leagues and the Champions League"),
                ("checkmark", "Basketball scores, checked once a minute"),
                ("clock", "Cricket scores can run half an hour behind"),
                ("minus", "No scorecards, and few live moments at the notch"),
            ]) { store.usesESPN = false }
            choice("Also use ESPN's unofficial feed", isOn: store.usesESPN, [
                ("checkmark", "Cricket ball by ball, basketball and cup football"),
                ("checkmark", "Scorecards, line-ups, box scores and player figures"),
                ("checkmark", "Wickets, goals and more at the notch"),
                ("exclamationmark.triangle", "ESPN's terms do not allow this, and it can stop at any time"),
            ]) { if !store.usesESPN { asks = true } }
            Text("Both are free. ScoreDeck starts with the first.").font(.callout).foregroundStyle(.secondary).padding(.top, 4)
        }
        .padding(.horizontal, 22).padding(.top, 10)
        .asksAboutESPN($asks)
    }
    private func choice(_ title: String, isOn: Bool, _ lines: [(symbol: String, text: String)], choose: @escaping () -> Void) -> some View {
        Button(action: choose) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: isOn ? "largecircle.fill.circle" : "circle").font(.title3).foregroundStyle(isOn ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.secondary))
                VStack(alignment: .leading, spacing: 8) {
                    Text(title).font(.headline)
                    ForEach(lines, id: \.text) { line in
                        Label { Text(line.text) } icon: { Image(systemName: line.symbol).foregroundStyle(colour(line.symbol)).frame(width: 20) }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(18).background(Theme.card, in: .rect(cornerRadius: 14))
            .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(isOn ? Theme.accent : Theme.line, lineWidth: isOn ? 2 : 1) }.contentShape(.rect)
        }
        .buttonStyle(.plain).pointerStyle(.link).accessibilityAddTraits(isOn ? .isSelected : [])
    }
    private func colour(_ symbol: String) -> Color { switch symbol { case "checkmark": Theme.field; case "exclamationmark.triangle": Theme.sun; default: .secondary } }
}

// MARK: Keys

private struct KeysStep: View {
    @Environment(Store.self) private var store
    var body: some View {
        Form { ForEach(store.neededKeys) { KeyRow(provider: $0) } }.formStyle(.grouped).scrollContentBackground(.hidden)
    }
}

// MARK: Places

private struct PlacesStep: View {
    enum Spot: Hashable { case menuBar, notch, widgets }
    @Environment(Store.self) private var store
    @State private var spot = Spot.menuBar
    @State private var panelIsOpen = false
    @State private var stage: NotchAppearance?
    var body: some View {
        @Bindable var store = store
        VStack(spacing: 14) {
            PageTabs(items: [.init(value: Spot.menuBar, title: "Menu bar", symbol: "menubar.rectangle", colour: Theme.accent), .init(value: .notch, title: "Notch", symbol: "macbook", colour: Theme.ball), .init(value: .widgets, title: "Widgets", symbol: "square.grid.2x2", colour: Theme.sky)], selection: $spot, fills: true)
            MiniMac(spot: spot, panelIsOpen: $panelIsOpen, stage: stage)
            VStack(alignment: .leading, spacing: 12) {
                switch spot {
                case .menuBar:
                    Text(panelIsOpen ? "That is the panel: live scores first, then what is next." : "The live score sits in your menu bar. Click it in the picture to open the panel.")
                    Text("It stays there when you close the window, so ScoreDeck keeps following matches. Scores update only while ScoreDeck is running.").foregroundStyle(.secondary)
                    LoginToggle()
                case .notch:
                    Text("Big moments grow out of the notch for a few seconds. Play one:")
                    HStack {
                        ForEach(samples, id: \.name) { sample in Button(sample.name) { play(sample.moment) } }
                        Spacer()
                        Button("Play on my screen") { if let moment = stage?.moment ?? samples.first?.moment { store.notch.preview([moment]) } }
                    }
                    Text(store.usesESPN ? "A click on one opens the match. Choose which to show in Settings, under Notch." : "With ESPN off, the notch shows reminders and countdowns, not live moments.").foregroundStyle(.secondary)
                    Toggle("Show moments at the notch", isOn: $store.showsNotch)
                case .widgets:
                    Text("Right-click your desktop, choose Edit Widgets, and search for ScoreDeck.")
                    Text("There are three sizes. Right-click one on the desktop to choose a single team, league or sport for it.").foregroundStyle(.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
        }
        .padding(.horizontal, 22).padding(.top, 10)
        .onChange(of: spot) { _, new in panelIsOpen = false; stage = nil; if new == .notch, let first = samples.first { play(first.moment) } }
    }
    /// Samples from the sports they follow.
    private var samples: [(name: String, moment: Moment)] {
        let sports = Set(store.follows.compactMap { Catalogue.entry($0.id)?.sport })
        let wanted = (sports.contains(.cricket) ? ["Six", "Bowled"] : []) + (sports.contains(.football) ? ["Goal"] : []) + (sports.contains(.basketball) ? ["Lead change"] : []) + (sports.contains(.formula1) ? ["Race start"] : [])
        let all = Moment.samples()
        return wanted.compactMap { name in all.first { $0.name == name } }
    }
    private func play(_ moment: Moment) {
        let new = NotchAppearance(moment: moment, growsFrom: CGSize(width: 185, height: 28))
        stage = new
        Task { try? await Task.sleep(for: .seconds(0.15)); new.isShown = true; try? await Task.sleep(for: .seconds(5)); new.isShown = false }
    }
}

/// The top of a Mac's screen, small enough to try things on.
private struct MiniMac: View {
    let spot: PlacesStep.Spot
    @Binding var panelIsOpen: Bool
    let stage: NotchAppearance?
    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: [Theme.plum, Color(hex: "7A3A78"), Color(hex: "E08A4A")], startPoint: .top, endPoint: .bottom)
            HStack(spacing: 14) {
                Image(systemName: "apple.logo"); Text("Finder").fontWeight(.bold); Text("File").opacity(0.8)
                Spacer()
                Button { withAnimation(.snappy) { panelIsOpen.toggle() } } label: {
                    Text("IND 245/3 (38.2)").monospacedDigit().padding(.horizontal, 8).padding(.vertical, 2)
                        .background(.white.opacity(panelIsOpen ? 0.35 : spot == .menuBar ? 0.2 : 0), in: .capsule)
                        .overlay { if spot == .menuBar, !panelIsOpen { Capsule().strokeBorder(Theme.marigold, lineWidth: 1.5) } }
                }
                .buttonStyle(.plain).disabled(spot != .menuBar).pointerStyle(spot == .menuBar ? .link : .default)
                Text("2:41 PM")
            }
            .font(.system(size: 12)).foregroundStyle(.white).padding(.horizontal, 12).frame(height: 28).background(.black.opacity(0.18))
            // Its canvas, with room for confetti, is wider than this picture, so it must not decide the size.
            Color.clear.overlay(alignment: .top) { if let stage { NotchCard(stage: stage).id(ObjectIdentifier(stage)) } }.allowsHitTesting(false)
            UnevenRoundedRectangle(bottomLeadingRadius: 9, bottomTrailingRadius: 9).fill(.black).frame(width: 150, height: 28)
            if panelIsOpen { panel.padding(.top, 34).padding(.trailing, 12).frame(maxWidth: .infinity, alignment: .trailing).transition(.scale(scale: 0.9, anchor: .topTrailing).combined(with: .opacity)) }
            if spot == .widgets { widgets.frame(maxHeight: .infinity).padding(.top, 28).transition(.opacity) }
        }
        .frame(height: 226).frame(maxWidth: .infinity).clipShape(.rect(cornerRadius: 14)).overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.line) }
    }
    private var panel: some View {
        VStack(alignment: .leading, spacing: 8) {
            LivePill()
            score("cricket/india", "India", "245/3")
            score("cricket/sri-lanka", "Sri Lanka", "Yet to bat")
            Divider()
            Text("Next up").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            score("football/86", "Real Madrid", "Sat 8:00 PM")
        }
        .font(.callout).padding(12).frame(width: 230).background(Theme.card, in: .rect(cornerRadius: 12)).shadow(color: .black.opacity(0.25), radius: 10, y: 4)
    }
    private var widgets: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 8) { LivePill(); Spacer(minLength: 0); score("cricket/india", "IND", "245/3"); score("cricket/sri-lanka", "SL", "") }
                .padding(14).frame(width: 140, height: 140).background(Theme.card, in: .rect(cornerRadius: 22))
            VStack(alignment: .leading, spacing: 8) {
                Text("Next up").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                score("football/86", "Real Madrid", "Sat 8:00 PM"); score("cricket/india", "India", "Sun 2:00 PM"); score("f1", "Formula 1", "Sun 6:30 PM")
                Spacer(minLength: 0)
            }
            .padding(14).frame(width: 270, height: 140).background(Theme.card, in: .rect(cornerRadius: 22))
        }
        .font(.callout).shadow(color: .black.opacity(0.25), radius: 10, y: 4)
    }
    private func score(_ id: String, _ name: String, _ value: String) -> some View {
        HStack(spacing: 8) {
            if let entry = Catalogue.entry(id) { EntryBadge(entry: entry, size: 20) }
            Text(name).lineLimit(1); Spacer(minLength: 4); Text(value).fontWeight(.semibold).monospacedDigit().lineLimit(1)
        }
    }
}

private struct LivePill: View {
    var body: some View { Text("LIVE").font(.caption2.weight(.bold)).foregroundStyle(.white).padding(.horizontal, 7).padding(.vertical, 2).background(Theme.ball, in: .capsule) }
}

// MARK: Ready

private struct ReadyStep: View {
    @Environment(Store.self) private var store
    var body: some View {
        Form {
            SwiftUI.Section {
                LabeledContent("Following") {
                    HStack(spacing: 6) {
                        let entries = store.follows.compactMap { Catalogue.entry($0.id) }
                        ForEach(entries.prefix(8)) { EntryBadge(entry: $0, size: 22).help($0.name) }
                        if entries.count > 8 { Text("+\(entries.count - 8)") }
                    }
                }
                LabeledContent("Live scores", value: store.usesESPN ? "With ESPN" : "Free services only")
                if store.neededKeys.isEmpty { LabeledContent("Keys", value: "None needed") }
                ForEach(store.neededKeys) { provider in
                    let isSaved = store.keys[provider] != nil
                    LabeledContent { Label(isSaved ? "Added" : "Not yet", systemImage: isSaved ? "checkmark.circle.fill" : "circle.dashed").foregroundStyle(isSaved ? AnyShapeStyle(Theme.field) : AnyShapeStyle(Theme.sun)) } label: {
                        Text("\(provider.name) key")
                        if !isSaved { Text(provider.without) }
                    }
                }
            } footer: { if !store.missingKeys.isEmpty { Text("You can add a key at any time in Settings, under Keys.") } }
            SwiftUI.Section {
                ReminderPicker()
                NotificationRows()
            } header: { Text("Before a match") } footer: { Text("A reminder appears at the notch while ScoreDeck is running. A notification comes from macOS, even when it is not.") }
        }
        .formStyle(.grouped).scrollContentBackground(.hidden)
    }
}

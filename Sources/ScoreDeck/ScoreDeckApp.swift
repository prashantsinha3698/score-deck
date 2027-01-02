import ScoreDeckCore
import ScoreDeckUI
import SwiftUI

@main
struct ScoreDeckApp: App {
    @State private var store: Store
    @State private var updater: Updater
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    init() {
        // Or macOS brings back the window that was open last time. It is not saved, so it holds for this start only.
        if AppDelegate.startsInBackground { UserDefaults.standard.register(defaults: ["ApplePersistenceIgnoreState": true]) }
        let store = Store()
        _store = State(initialValue: store)
        let updater = Updater()
        updater.isQuiet = { store.onNow.isEmpty && !store.isWindowOpen && !NSApp.windows.contains { $0.isVisible && $0.styleMask.contains(.titled) } }
        _updater = State(initialValue: updater)
        delegate.store = store
        Appearance.saved.apply()
        #if DEBUG
        renderPanelIfAsked(store)
        renderCardsIfAsked(store)
        renderNotchIfAsked()
        renderSettingsIfAsked(store)
        renderReadmeIfAsked(store)
        renderWelcomeIfAsked(store)
        if CommandLine.arguments.contains("--demo-moments") { store.demoMoments() }
        #endif
    }
    var body: some Scene {
        Window("ScoreDeck", id: "main") { MainWindow().environment(store) }
            .defaultSize(width: 1040, height: 760)
            .defaultLaunchBehavior(AppDelegate.startsInBackground ? .suppressed : .automatic)
            .commands { ScreenCommands(store: store, updater: updater) }
        MenuBarExtra { MenuBarPanel().environment(store).environment(updater) } label: { MenuBarLabel(store: store) }
            .menuBarExtraStyle(.window)
        Settings { SettingsView().environment(store).environment(updater) }
    }
}

#if DEBUG
/// `--render-cards folder` draws the player and driver cards, which are hard to reach from a script. Uses CricketData requests.
@MainActor func renderCardsIfAsked(_ store: Store) {
    let arguments = CommandLine.arguments
    guard let index = arguments.firstIndex(of: "--render-cards"), index + 1 < arguments.count else { return }
    let folder = URL(filePath: arguments[index + 1])
    Task {
        try? await Task.sleep(for: .seconds(8))
        let innings = store.data.cricketCards?.values.flatMap(\.value.innings) ?? []
        let batter = innings.flatMap(\.batters).first { $0.player.name == "Rohit Sharma" }
        let side = store.data.footballCards?.values.first?.value.home
        if let batter, store.data.careers?[batter.player.id] == nil {
            do { try await store.loadCareer(batter.player) } catch { print("CAREER:", error) }
        }
        for _ in 0..<2 {
            @MainActor func draw(_ name: String, _ view: some View) {
                let renderer = ImageRenderer(content: view.environment(store).background(Color(nsColor: .windowBackgroundColor)))
                renderer.scale = 2
                if let tiff = renderer.nsImage?.tiffRepresentation, let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) { try? png.write(to: folder.appending(path: name)) }
            }
            if let batter { draw("cricketer.png", CricketerCard(player: batter.player, innings: innings.first { $0.batters.contains(batter) })) }
            if let side, let player = side.players.first(where: { $0.name.contains("Bellingham") }) { draw("footballer.png", FootballerCard(player: player, side: side)) }
            draw("signals.png", HStack { ForEach([Signal.ready, .four, .six, .out, .wide, .noBall, .bye, .legBye], id: \.self) { signal in VStack { Umpire(signal: signal, height: 110).padding(.top, 12).background(Theme.pink).clipped(); Text(String(describing: signal)) } } })
            draw("narrow.png", VStack { ForEach(store.onNow) { LiveCard(item: $0) } }.padding(16).frame(width: 470).background(Theme.background))
            draw("officials.png", HStack(spacing: 20) { ForEach(Sport.allCases, id: \.self) { Official($0, height: 160) } }.padding())
            draw("glyph.png", Image(nsImage: Mark.glyph).resizable().frame(width: 180, height: 180).padding())
            for dark in [false, true] {
                let look = VStack(alignment: .leading, spacing: 20) { ForEach(store.onNow) { LiveCard(item: $0) }; Button("Accent") {}.tint(Theme.accent) }.padding(20).frame(width: 760).background(Theme.background)
                NSApp.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
                draw(dark ? "live-dark.png" : "live-light.png", look.environment(\.colorScheme, dark ? .dark : .light))
            }
            draw("driver.png", DriverCard(name: "Max Verstappen"))
            draw("constructors.png", StandingsTable(rows: store.data.f1Season?.value.constructors.rows ?? []).frame(width: 620))
            draw("ipl.png", Card { CricketLeagueTable(rows: store.data.cricketTables["cricket/ipl"]?.value.rows ?? []) }.frame(width: 620))
            draw("pl.png", Card { LeagueTable(rows: Array((store.data.footballTables["PL"]?.value ?? []).prefix(8))) }.frame(width: 620))
            try? await Task.sleep(for: .seconds(8))
        }
        exit(0)
    }
}

/// `--render-notch folder` draws each notch animation at several points in time.
@MainActor func renderNotchIfAsked() {
    let arguments = CommandLine.arguments
    guard let index = arguments.firstIndex(of: "--render-notch"), index + 1 < arguments.count else { return }
    func draw(_ name: String, _ view: some View) {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        if let tiff = renderer.nsImage?.tiffRepresentation, let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) { try? png.write(to: URL(filePath: arguments[index + 1]).appending(path: name)) }
    }
    let samples = Moment.samples()
    for (part, chunk) in stride(from: 0, to: samples.count, by: 12).map({ Array(samples[$0..<min($0 + 12, samples.count)]) }).enumerated() {
        draw("scenes\(part).png", VStack(alignment: .leading, spacing: 4) { ForEach(chunk, id: \.moment.id) { sample in
            HStack(spacing: 4) {
                Text(sample.name).font(.caption).frame(width: 90, alignment: .leading)
                ForEach(sample.moment.kind == .countdown ? [0.05, 0.5, 4.2, 7.6, 9.9, 10.4, 11.2] : [0.15, 0.4, 0.6, 0.8, 1.1, 1.6, 2.4], id: \.self) { MomentScene(sample.moment, time: $0).frame(width: 120, height: 80).background(.black) }
            }
        } }.background(.gray))
    }
    func card(_ moment: Moment, island: Double, at time: Double, opening: NotchCard.Opening = .init(wings: 1, drop: 1), top: Double = 32) -> some View {
        let stage = NotchAppearance(moment: moment, growsFrom: CGSize(width: island, height: top))
        stage.isShown = true
        // The camera, or the other island, as a dark grey shape on top.
        return NotchCard(stage: stage, frozen: time, opening: opening).frame(width: max(430, island + 160), height: 64, alignment: .top).clipped()
            .overlay(alignment: .top) { if top > 0 { UnevenRoundedRectangle(bottomLeadingRadius: 10, bottomTrailingRadius: 10).fill(Color(white: 0.16)).frame(width: island, height: 32) } }
    }
    // Every card, with the camera alone and then with Vorssaint's island.
    for (index, island) in [185.0, 253].enumerated() {
        draw("cards\(index).png", LazyVGrid(columns: [GridItem(.fixed(430)), GridItem(.fixed(430))], spacing: 8) { ForEach(samples, id: \.moment.id) { card($0.moment, island: island, at: $0.moment.kind == .countdown ? 3.4 : 1.6) } }.frame(width: 880).background(Color(hex: "8FA9C4")))
    }
    // The card opening, step by step, then on a screen without a notch.
    let six = samples.first { $0.name == "Six" }!.moment
    draw("opening.png", VStack(spacing: 8) {
        ForEach(Array([(0.0, 0.0), (0.25, 0.0), (0.6, 0.1), (0.9, 0.45), (1.04, 0.85), (1, 1.08), (1, 1)].enumerated()), id: \.offset) { card(six, island: 185, at: 0.5, opening: .init(wings: $1.0, drop: $1.1)) }
        card(six, island: 0, at: 0.5, top: 0)
        card(six, island: 443, at: 0.5) // beside one of Vorssaint's wide notices
    }.frame(width: 640).background(Color(hex: "8FA9C4")))
    exit(0)
}

private struct Officials: View {
    var body: some View {
        HStack(spacing: 24) {
            Image(nsImage: Mark.glyph)
            Image(nsImage: Mark.glyph).resizable().frame(width: 120, height: 120)
            Official(.cricket, height: 80); Official(.football, height: 80); Official(.basketball, height: 80); Official(.formula1, height: 80)
        }
    }
}

/// `--render-settings folder` draws the Settings pages and main pages in a window that is never shown.
@MainActor func renderSettingsIfAsked(_ store: Store) {
    let arguments = CommandLine.arguments
    guard let index = arguments.firstIndex(of: "--render-settings"), index + 1 < arguments.count else { return }
    let folder = URL(filePath: arguments[index + 1])
    // `--only game` draws just the pages whose names begin with that.
    let only = arguments.firstIndex(of: "--only").flatMap { $0 + 1 < arguments.count ? arguments[$0 + 1] : nil } ?? ""
    Task {
        try? await Task.sleep(for: .seconds(6))
        @MainActor func draw(_ name: String, width: Double = 540, height: Double, _ view: some View) async {
            guard name.hasPrefix(only) else { return }
            let host = NSHostingView(rootView: view.environment(store).frame(width: width, height: height).background(Color(nsColor: .windowBackgroundColor)))
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: height), styleMask: [.titled], backing: .buffered, defer: false)
            window.contentView = host
            try? await Task.sleep(for: .seconds(1))
            guard let image = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
            host.cacheDisplay(in: host.bounds, to: image)
            try? image.representation(using: .png, properties: [:])?.write(to: folder.appending(path: name))
        }
        /// What a moving view looks like several times a second.
        @MainActor func film(_ name: String, width: Double, height: Double, frames: Int, every: Double = 0.2, _ view: some View) async {
            guard name.hasPrefix(only) else { return }
            let host = NSHostingView(rootView: view.environment(store).frame(width: width, height: height).background(Color(nsColor: .windowBackgroundColor)))
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: height), styleMask: [.titled], backing: .buffered, defer: false)
            window.contentView = host
            for frame in 0..<frames {
                if let image = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
                    host.cacheDisplay(in: host.bounds, to: image)
                    try? image.representation(using: .png, properties: [:])?.write(to: folder.appending(path: "\(name)-\(frame + 10).png"))
                }
                try? await Task.sleep(for: .seconds(every))
            }
        }
        await film("umpire", width: 520, height: 110, frames: 20, HStack(spacing: 12) { Official(.cricket, height: 80); ForEach([Signal.six, .out, .wide], id: \.self) { Umpire(signal: $0, height: 80) } })
        for (id, card) in store.data.footballCards ?? [:] where "match".hasPrefix(only) && card.value.state == .over {
            guard let score = store.footballScore(id), only.isEmpty || card.value.hasLineups else { continue }
            await store.findFaces(id)
            let page = { FootballDetail(score: score) }
            await draw("match-\(id)-first.png", width: 850, height: 2100, page()) // asks for the photos
            try? await Task.sleep(for: .seconds(12))
            await draw("match-\(id).png", width: 850, height: 2100, page())
            NSApp.appearance = NSAppearance(named: .aqua); await draw("match-\(id)-light.png", width: 560, height: 2100, page()); NSApp.appearance = nil
            if let side = store.data.footballCards?[id]?.value.home, let player = side.players.first { await draw("match-\(id)-player.png", width: 440, height: 330, FootballerCard(player: player, side: side)) }
        }
        for (id, card) in store.data.cricketCards ?? [:] where "squad".hasPrefix(only) {
            await store.findFaces(id); await draw("squad-first.png", width: 700, height: 900, Squads(card: card.value))
            try? await Task.sleep(for: .seconds(6)); await draw("squad-\(id).png", width: 700, height: 900, Squads(card: card.value))
        }
        if "f1light".hasPrefix(only) {
            NSApp.appearance = NSAppearance(named: .aqua); UserDefaults.standard.set("Race weekend", forKey: "f1Tab")
            await film("f1light", width: 530, height: 1150, frames: 6, every: 1.2, FormulaOneScreen()); NSApp.appearance = nil
        }
        for tab in ["Race weekend", "Drivers", "Teams"] where "f1film".hasPrefix(only) {
            UserDefaults.standard.set(tab, forKey: "f1Tab"); await film("f1film-\(tab)", width: 850, height: 1150, frames: tab == "Teams" ? 1 : 12, every: 0.45, FormulaOneScreen())
        }
        for (look, name) in [("day", NSAppearance.Name.aqua), ("night", .darkAqua)] where "record".hasPrefix(only) || only.hasPrefix("record") {
            NSApp.appearance = NSAppearance(named: name)
            for entry in store.data.following.map(\.entry) where entry.kind == .team {
                let id = entry.id.replacing("/", with: "-")
                for tab in [PageTab.fixtures, .results, .tables, .rankings, .honours] where tab != .rankings || entry.isNation { await draw("record-\(id)-\(tab)-\(look).png", width: 850, height: 1000, EntryScreen(entry: entry, tab: tab)) }
            }
            for entry in store.data.following.map(\.entry) where entry.isCountry && look == "day" { await draw("record-narrow-\(entry.id.replacing("/", with: "-")).png", width: 530, height: 900, EntryScreen(entry: entry, tab: .honours)) }
            await draw("record-following-\(look).png", height: 480, FollowingSettings())
            await draw("record-countries-\(look).png", width: 560, height: 620, FollowPicker(chosen: .constant(store.follows), sport: .football, open: "countries"))
            await draw("record-cups-\(look).png", width: 900, height: 260, HStack(spacing: 20) { ForEach([Honours.Cup.globe, .twist, .tall, .eared, .bowl, .urn, .plate, .ball, .wheel], id: \.self) { CupMark($0, height: 96) } }.padding().background(Theme.card))
            NSApp.appearance = nil
        }
        await draw("following.png", height: 480, FollowingSettings())
        for (name, sport, open) in [("closed", Sport.cricket, nil), ("nations", .cricket, "nations"), ("bbl", .cricket, "cricket/bbl"), ("football", .football, nil), ("pl", .football, "football/PL"), ("nba", .basketball, "basketball/nba"), ("f1", .formula1, nil)] as [(String, Sport, String?)] {
            await draw("picker-\(name).png", width: 560, height: 620, FollowPicker(chosen: .constant(store.follows), sport: sport, open: open))
        }
        for team in store.data.following.compactMap({ F1Team($0.entry) }) {
            guard let entry = Catalogue.entry(team.id) else { continue }
            for tab in [PageTab.fixtures, .results, .tables, .news] { await draw("racing-\(team.rawValue)-\(tab).png", width: 850, height: 1100, EntryScreen(entry: entry, tab: tab)) }
            await draw("racing-\(team.rawValue)-narrow.png", width: 530, height: 1000, EntryScreen(entry: entry))
            NSApp.appearance = NSAppearance(named: .aqua); await draw("racing-\(team.rawValue)-light.png", width: 850, height: 1100, EntryScreen(entry: entry, tab: .tables)); NSApp.appearance = nil
        }
        await draw("badges.png", width: 1100, height: 1900, AllBadges())
        await draw("overview.png", width: 850, height: 1100, OverviewScreen())
        for tab in [PageTab.fixtures, .results, .tables] {
            UserDefaults.standard.set(tab.rawValue, forKey: "cricketTab"); UserDefaults.standard.set(tab.rawValue, forKey: "footballTab"); UserDefaults.standard.set(tab.rawValue, forKey: "basketballTab")
            await draw("basketball-\(tab).png", width: 850, height: 1100, BasketballScreen())
            await draw("cricket-\(tab).png", width: 850, height: 1100, CricketScreen())
            await draw("football-\(tab).png", width: 850, height: 1100, FootballScreen())
        }
        for entry in store.data.following.map(\.entry) { await draw("entry-\(entry.id.replacing("/", with: "-")).png", width: 850, height: 1100, EntryScreen(entry: entry)) }
        for team in store.follows { if let id = store.allGames.last(where: { $0.isFinished && $0.game.has(team.id) })?.id { await store.openCard(id) } }
        for game in store.data.gameCards?.values.compactMap({ card in store.allGames.first { $0.game.event == card.value.event } }) ?? [] {
            await draw("game-\(game.game.home.short).png", width: 850, height: 1700, GameDetail(score: game)); await draw("game-\(game.game.home.short)-narrow.png", width: 530, height: 1700, GameDetail(score: game))
        }
        for tab in ["Your teams", "Cricket", "Football", "Basketball", "Formula 1", "Transfers"] { UserDefaults.standard.set(tab, forKey: "newsTab"); await draw("news-\(tab).png", width: 850, height: 1100, NewsScreen()) }
        for id in ["football/86", "cricket/india", "cricket/ipl"] { if let entry = Catalogue.entry(id) { await draw("latest-\(entry.short).png", width: 850, height: 1100, EntryScreen(entry: entry, tab: .news)) } }
        for tab in ["Race weekend", "Drivers", "Teams", "Calendar"] { UserDefaults.standard.set(tab, forKey: "f1Tab"); await draw("f1-\(tab).png", width: 850, height: 1100, FormulaOneScreen()) }
        for (name, look) in [("dark", NSAppearance.Name.darkAqua), ("light", .aqua)] {
            NSApp.appearance = NSAppearance(named: look)
            UserDefaults.standard.set("football/86", forKey: "screen")
            await draw("window-\(name).png", width: 1040, height: 760, MainWindow())
            await draw("picker-day-\(name).png", width: 560, height: 620, FollowPicker(chosen: .constant(store.follows), sport: .cricket, open: "cricket/hundred"))
            await draw("officials-\(name).png", width: 560, height: 200, Officials())
            for id in ["football/86", "football/5", "cricket/ipl/royal-challengers-bengaluru", "cricket/bbl/sydney-sixers"] {
                if let entry = Catalogue.entry(id) { await draw("table-\(entry.short)-\(name).png", width: 850, height: 760, EntryScreen(entry: entry, tab: .tables)) }
            }
            await draw("overview-\(name).png", width: 850, height: 620, OverviewScreen())
            UserDefaults.standard.set("News", forKey: "screen"); UserDefaults.standard.set("Your teams", forKey: "newsTab")
            await draw("news-window-\(name).png", width: 1040, height: 760, MainWindow())
        }
        UserDefaults.standard.removeObject(forKey: "screen")
        for key in ["cricketTab", "footballTab", "basketballTab", "f1Tab", "newsTab"] { UserDefaults.standard.removeObject(forKey: key) }
        // With SCOREDECK_UPDATES set to a folder served on this Mac, this shows an update on offer, or one that failed.
        if ["general", "failed"].contains(where: { $0.hasPrefix(only) }) {
            let updater = Updater()
            await updater.check()
            await draw("general.png", height: 900, GeneralSettings().environment(updater))
            if only == "failed" { await updater.install(); await draw("failed.png", height: 900, GeneralSettings().environment(updater)) }
        }
        await draw("sources.png", height: 1000, SourceSettings())
        await draw("keys.png", height: 1080, KeySettings())
        await draw("notch.png", height: 1500, NotchSettings())
        await draw("reminders.png", height: 560, ReminderSettings())
        exit(0)
    }
}

/// Every badge in the catalogue on one page, to spot a missing or unreadable one.
private struct AllBadges: View {
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 62))], spacing: 8) { ForEach(Catalogue.all) { entry in VStack(spacing: 2) { EntryBadge(entry: entry, size: 44); Text(entry.short).font(.caption2) } } }.padding().background(Theme.background)
    }
}

/// `--render-panel file.png` draws the menu bar panel to an image, for checking its layout.
@MainActor func renderPanelIfAsked(_ store: Store) {
    let arguments = CommandLine.arguments
    guard let index = arguments.firstIndex(of: "--render-panel"), index + 1 < arguments.count else { return }
    let path = arguments[index + 1]
    Task {
        let updater = Updater()
        await updater.check()
        for _ in 0..<2 {
            // In a real window, because ImageRenderer cannot draw buttons.
            let panel = OffScreenWindow(MenuBarPanel().environment(store).environment(updater).fixedSize().background(Color(nsColor: .windowBackgroundColor)), size: nil)
            try? await Task.sleep(for: .seconds(1))
            panel.save(URL(filePath: path))
            try? await Task.sleep(for: .seconds(8)) // badges load after the first pass
        }
        print("MENU BAR TEXT:", store.menuBarText ?? "(icon)")
        exit(0)
    }
}
#endif

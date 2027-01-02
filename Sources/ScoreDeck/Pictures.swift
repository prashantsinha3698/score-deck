#if DEBUG
import AppKit
import ImageIO
import ScoreDeckCore
import ScoreDeckUI
import SwiftUI
import UniformTypeIdentifiers

/// `--render-readme folder` draws the pictures in the README from the saved scores, without asking any service for anything.
/// Club badges and player photos are left out, because they are not ours to publish, and headlines are made up.
/// `--live file.json` shows a match as being played, from a saved ESPN summary of it.
@MainActor func renderReadmeIfAsked(_ store: Store) {
    guard let folder = argument(after: "--render-readme").map({ URL(filePath: $0) }) else { return }
    ImageStore.shared.onlyFlags = true
    store.pose(live: argument(after: "--live"))
    Task {
        try? await Task.sleep(for: .seconds(3))
        let live = store.data.cricket(store.now).first { $0.inProgress(store.now) }
        let window = OffScreenWindow(MainWindow().environment(store), size: CGSize(width: 1040, height: 700))
        @MainActor func page(_ name: String, _ place: String, dark: Bool = false, keys: [String: String] = [:], route: MatchRoute? = nil, wait: Double = 2) async {
            NSApp.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            for (key, value) in keys { UserDefaults.standard.set(value, forKey: key) }
            UserDefaults.standard.set(place, forKey: "screen")
            try? await Task.sleep(for: .seconds(0.5))
            store.path = route.map { [$0] } ?? []
            try? await Task.sleep(for: .seconds(wait))
            window.save(folder.appending(path: name))
        }
        // A country's page has only flags and our own trophies.
        let following = store.data.following.map(\.entry), nation = following.first(where: \.isFootballNation)
        @MainActor func entry(_ name: String, _ entry: CatalogueEntry?, _ tab: PageTab, height: Double) async {
            guard let entry else { return }
            let other = OffScreenWindow(EntryScreen(entry: entry, tab: tab).environment(store), size: CGSize(width: 850, height: height))
            try? await Task.sleep(for: .seconds(2))
            other.save(folder.appending(path: name))
            other.close()
        }
        if let country = following.first(where: { $0.sport == .cricket && $0.isCountry }) {
            for (look, name) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                NSApp.appearance = NSAppearance(named: name)
                await entry("honours-\(look).png", country, .honours, height: 900)
                await entry("rankings-\(look).png", country, .rankings, height: 1030)
                await entry("nation-\(look).png", nation, .fixtures, height: 710)
            }
            // One team from each sport.
            NSApp.appearance = NSAppearance(named: .aqua)
            let teams = [country, nation, Catalogue.entry("basketball/nba/los-angeles-lakers"), following.first { $0.sport == .formula1 && $0.kind == .team }].compactMap { $0 }
            for (index, team) in teams.enumerated() { await entry("film-\(index).png", team, .honours, height: 960) }
            tourFilm(folder.appending(path: "honours.gif"), teams.indices.map { folder.appending(path: "film-\($0).png") }, size: 1000)
        }
        for dark in [false, true] {
            let look = dark ? "dark" : "light"
            await page("overview-\(look).png", "Overview", dark: dark)
            if let live { await page("scorecard-\(look).png", "Cricket", dark: dark, route: .cricket(live.id)) }
            await page("team-\(look).png", "football/86", dark: dark)
            await page("table-\(look).png", "Football", dark: dark, keys: ["footballTab": PageTab.tables.rawValue])
            if let game = store.allGames.last(where: { $0.isFinished && store.data.gameCards?[$0.id] != nil }) { await page("game-\(look).png", "Basketball", dark: dark, route: .game(game.id)) }
            if store.data.follows(.basketball) { await page("nba-\(look).png", "Basketball", dark: dark, keys: ["basketballTab": PageTab.tables.rawValue]) }
            await page("f1-\(look).png", "Formula 1", dark: dark, keys: ["f1Tab": "Drivers"])
            if let team = store.data.following.first(where: { $0.entry.sport == .formula1 && $0.entry.kind == .team }) { await page("racing-\(look).png", team.id, dark: dark, wait: 3) }
            await page("race-\(look).png", "Formula 1", dark: dark, keys: ["f1Tab": "Race weekend"], wait: 9)
            await page("news-\(look).png", "News", dark: dark, keys: ["newsTab": "Your teams"])
            let panel = OffScreenWindow(MenuBarPanel().environment(store).environment(Updater()).fixedSize().background(Color(nsColor: .windowBackgroundColor)).clipShape(.rect(cornerRadius: 14)), size: nil)
            try? await Task.sleep(for: .seconds(1))
            panel.save(folder.appending(path: "menubar-\(look).png"))
            if let (id, card) = store.data.footballCards?.first(where: { $0.value.value.home.id == "86" && !$0.value.value.home.players.isEmpty }), let match = store.data.footballMatch(id) {
                // Both teams up to the manager. The bench is left out.
                let sides = HStack(alignment: .top, spacing: 16) { Lineup(side: card.value.home, kickoff: match.kickoff); Lineup(side: card.value.away, kickoff: match.kickoff) }
                let lineups = OffScreenWindow(sides.environment(store).frame(width: 820, height: 606, alignment: .top).clipped().padding([.horizontal, .top], 20).background(Theme.background).clipShape(.rect(cornerRadius: 14)), size: nil)
                try? await Task.sleep(for: .seconds(2))
                lineups.save(folder.appending(path: "lineups-\(look).png"))
            }
        }
        for key in ["screen", "footballTab", "basketballTab", "f1Tab", "newsTab"] { UserDefaults.standard.removeObject(forKey: key) }
        NSApp.appearance = NSAppearance(named: .aqua)
        store.usesESPN = false // as everyone finds it
        for (name, height, view) in [("following.png", 620.0, AnyView(FollowPicker(chosen: .constant(store.follows), sport: .football, open: "football/PL"))), ("sources.png", 900, AnyView(SourceSettings())), ("keys.png", 900, AnyView(KeySettings()))] {
            let other = OffScreenWindow(view.environment(store), size: CGSize(width: 560, height: height))
            try? await Task.sleep(for: .seconds(1.5))
            other.save(folder.appending(path: name))
        }
        tourFilm(folder.appending(path: "tour.gif"), ["overview-light", "scorecard-light", "team-light", "table-light", "game-light", "race-light", "news-light", "overview-dark"].map { folder.appending(path: $0 + ".png") })
        for (name, moments) in [("notch", ["Six", "Bowled", "Goal", "Red card", "Race start", "Hundred"]), ("notch-cricket", ["Four", "Hundred", "Five wickets", "Win"]), ("notch-football", ["Goal", "Penalty saved", "Yellow card", "Substitution"]), ("notch-basketball", ["Lead change", "50 points", "Close finish", "Final score"]), ("notch-f1", ["Race start", "New leader", "Pole position", "Race winner"])] {
            notchFilm(folder.appending(path: name + ".gif"), moments)
        }
        exit(0)
    }
}

/// `--render-welcome folder` draws every step of the welcome, day and night, as a new install sees them.
@MainActor func renderWelcomeIfAsked(_ store: Store) {
    guard let folder = argument(after: "--render-welcome").map({ URL(filePath: $0) }) else { return }
    ImageStore.shared.onlyFlags = true
    Task {
        for dark in [false, true] {
            NSApp.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            for step in SetupStep.allCases {
                store.setup = step; store.isNew = step == .hello
                let window = OffScreenWindow(Welcome().environment(store), size: nil)
                try? await Task.sleep(for: .seconds(2))
                window.save(folder.appending(path: "welcome-\(step)-\(dark ? "dark" : "light").png"))
                window.close()
            }
            let cards = OffScreenWindow(VStack { ForEach(TourStop.all(store), id: \.self) { TourCard(stop: $0) } }.environment(store).background(Color(nsColor: .windowBackgroundColor)), size: nil)
            try? await Task.sleep(for: .seconds(1))
            cards.save(folder.appending(path: "tour-\(dark ? "dark" : "light").png"))
        }
        store.setup = nil
        exit(0)
    }
}

private func argument(after flag: String) -> String? {
    let arguments = CommandLine.arguments
    guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else { return nil }
    return arguments[index + 1]
}

/// A window that was not painted yet, or a locked screen, gives a picture of one colour.
private func isBlank(_ image: CGImage) -> Bool {
    let side = 24
    guard let small = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
    small.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
    // Not the edge, where the window's round corners are.
    guard let pixels = small.data?.assumingMemoryBound(to: UInt32.self) else { return false }
    let middle = (3..<side - 3).flatMap { y in (3..<side - 3).map { x in pixels[y * side + x] } }
    return Set(middle).count == 1
}

private func write(_ image: CGImage, _ file: URL) {
    guard !isBlank(image) else { print("\(file.lastPathComponent) is blank, so it was not saved. Unlock the screen and draw it again."); return }
    guard let target = CGImageDestinationCreateWithURL(file as CFURL, UTType.png.identifier as CFString, 1, nil) else { return }
    CGImageDestinationAddImage(target, image, nil)
    CGImageDestinationFinalize(target)
}

/// A real window, placed where no screen can show it, so that it looks exactly as it does in use.
@MainActor final class OffScreenWindow: NSWindow {
    /// Without a size it is only as big as its contents, and has no title bar.
    init(_ view: some View, size: CGSize?) {
        super.init(contentRect: NSRect(origin: .zero, size: size ?? CGSize(width: 100, height: 100)), styleMask: size == nil ? .borderless : [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        let host = NSHostingController(rootView: view)
        host.sceneBridgingOptions = [.all]
        contentViewController = host
        setContentSize(size ?? host.view.fittingSize)
        if size == nil { isOpaque = false; backgroundColor = .clear }
        setFrameOrigin(NSPoint(x: -9000, y: 0))
        orderFrontRegardless()
    }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
    // Draws the selection and the window buttons in their active colours.
    override var isKeyWindow: Bool { true }
    override var isMainWindow: Bool { true }
    @objc(_hasActiveAppearance) private var looksActive: Bool { true }
    @objc(_hasKeyAppearance) private var looksKey: Bool { true }
    /// An app may always take a picture of its own windows. The function is no longer in the SDK, but macOS still has it.
    func save(_ file: URL) {
        typealias Capture = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage") else { return }
        // Only this window (8), without its shadow (1), at full resolution (8).
        let image = unsafeBitCast(symbol, to: Capture.self)(.null, 8, UInt32(windowNumber), 1 | 8)?.takeRetainedValue()
        image.map { write($0, file) }
    }
}

/// One page after another, at half the size.
private func tourFilm(_ file: URL, _ pages: [URL], size: Int = 1300) {
    guard let film = CGImageDestinationCreateWithURL(file as CFURL, UTType.gif.identifier as CFString, pages.count, nil) else { return }
    CGImageDestinationSetProperties(film, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
    let small = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: size] as CFDictionary
    for page in pages {
        guard let source = CGImageSourceCreateWithURL(page as CFURL, nil), let image = CGImageSourceCreateThumbnailAtIndex(source, 0, small) else { continue }
        CGImageDestinationAddImage(film, image, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 2.2]] as CFDictionary)
    }
    CGImageDestinationFinalize(film)
}

/// The top of a Mac screen while moments open one after another.
@MainActor private func notchFilm(_ file: URL, _ names: [String]) {
    let step = 0.05, length = 3.4
    let samples = Moment.samples(), moments = names.compactMap { name in samples.first { $0.name == name }?.moment }
    guard let film = CGImageDestinationCreateWithURL(file as CFURL, UTType.gif.identifier as CFString, moments.count * Int(length / step), nil) else { return }
    CGImageDestinationSetProperties(film, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
    let wings = Spring(duration: 0.5, bounce: 0.3), drop = Spring(duration: 0.45, bounce: 0.35)
    for moment in moments {
        for frame in 0..<Int(length / step) {
            let time = Double(frame) * step, left = length - 0.45 - time
            let open = left > 0
            let opening = NotchCard.Opening(wings: open ? wings.value(target: 1.0, time: time) : max(0, 1 + left / 0.35), drop: open ? drop.value(target: 1.0, time: max(0, time - 0.14)) : max(0, 1 + left / 0.2))
            let stage = NotchAppearance(moment: moment, growsFrom: CGSize(width: 185, height: 32))
            stage.isShown = true
            let picture = ImageRenderer(content: ZStack(alignment: .top) {
                Theme.plum
                Rectangle().fill(.white.opacity(0.1)).frame(height: 32)
                HStack { Text("ScoreDeck").fontWeight(.bold); Text("File"); Text("Edit"); Spacer(); Text("Fri 18 Dec 2:41 PM") }.font(.system(size: 13)).foregroundStyle(.white).padding(.horizontal, 16).frame(height: 32)
                NotchCard(stage: stage, frozen: max(0, time - 0.25), opening: opening)
                UnevenRoundedRectangle(bottomLeadingRadius: 10, bottomTrailingRadius: 10).fill(.black).frame(width: 185, height: 32)
            }.frame(width: 760, height: 78, alignment: .top).clipped())
            picture.scale = 1.5
            picture.cgImage.map { CGImageDestinationAddImage(film, $0, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFUnclampedDelayTime: step, kCGImagePropertyGIFDelayTime: step]] as CFDictionary) }
        }
    }
    CGImageDestinationFinalize(film)
}
#endif

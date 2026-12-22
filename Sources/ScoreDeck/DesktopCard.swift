import ScoreDeckBoards
import ScoreDeckCore
import ScoreDeckUI
import SwiftUI
import WidgetKit

/// What the desktop card shows and how. macOS puts a solid layer behind its own widgets, so a card that is really see-through has to be a window of ours.
struct CardChoice: Codable, Equatable {
    enum Size: String, Codable, CaseIterable { case small, medium, large
        var family: WidgetFamily { switch self { case .small: .systemSmall; case .medium: .systemMedium; case .large: .systemLarge } }
    }
    var isOn = false
    var kind = BoardKind.scores
    /// A followed team, or nil for the first one.
    var team: String?
    var ranking = RankKind.t20
    var size = Size.medium
    var theme = BoardTheme.auto
    /// From 0, solid, to 100, nothing but the words.
    var clear = 60.0
    /// Six hex digits, or nil for the theme's own background.
    var colour: String?

    static let key = "desktopCard"
    static var saved: CardChoice { UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(CardChoice.self, from: $0) } ?? CardChoice() }
    func save() { if let data = try? JSONEncoder().encode(self) { UserDefaults.standard.set(data, forKey: Self.key) } }

    /// The sizes each board is drawn for.
    static func sizes(_ kind: BoardKind) -> [Size] { switch kind { case .scores: Size.allCases; case .team: [.small, .medium]; case .countdown: [.small]; case .rankings: [.medium, .large] } }
    var fittingSize: Size { let sizes = Self.sizes(kind); return sizes.contains(size) ? size : sizes[0] }
}

/// Keeps the card's window on the desktop, above the wallpaper and icons and below every other window.
@MainActor
final class DesktopCard {
    private unowned let store: Store
    private var panel: CardPanel?
    /// The top left corner, measured from the bottom left of the first screen. Nil until it has been dragged.
    /// It is kept apart from the other choices, so that moving the card does not draw it again.
    private var corner = UserDefaults.standard.string(forKey: "desktopCardCorner").map(NSPointFromString) {
        didSet { UserDefaults.standard.set(corner.map(NSStringFromPoint), forKey: "desktopCardCorner") }
    }
    init(_ store: Store) {
        self.store = store
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.update() } }
    }

    func update() {
        guard store.card.isOn else { panel?.orderOut(nil); panel?.contentView = nil; panel = nil; return }
        let panel = panel ?? make()
        let size = store.card.fittingSize.family.room, corner = visible(self.corner ?? Self.start(size), size)
        panel.setFrame(CGRect(x: corner.x, y: corner.y - size.height, width: size.width, height: size.height), display: true)
        panel.orderFront(nil)
    }
    private func make() -> CardPanel {
        let panel = CardPanel(), host = CardHost(rootView: AnyView(DesktopCardView().environment(store)))
        host.sizingOptions = []
        panel.contentView = host
        panel.onMoved = { [weak self] in self?.corner = CGPoint(x: $0.minX, y: $0.maxY) }
        self.panel = panel
        return panel
    }
    /// The top right of the main screen, clear of the desktop's own icons.
    private static func start(_ size: CGSize) -> CGPoint {
        let area = NSScreen.main?.visibleFrame ?? .zero
        return CGPoint(x: area.maxX - size.width - 140, y: area.maxY - 24)
    }
    /// A screen can be unplugged or change size, which must not leave the card out of reach.
    private func visible(_ corner: CGPoint, _ size: CGSize) -> CGPoint {
        let frame = CGRect(x: corner.x, y: corner.y - size.height, width: size.width, height: size.height)
        return NSScreen.screens.contains { $0.frame.intersection(frame).width >= 60 && $0.frame.intersection(frame).height >= 60 } ? corner : Self.start(size)
    }
}

private final class CardPanel: NSPanel {
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        canHide = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        title = "Desktop card"
    }
    override var canBecomeKey: Bool { false }

    var onMoved: (CGRect) -> Void = { _ in }
    /// Where the pointer and the card were when the drag began, on the screen, because the window itself is moving.
    private var grabbed: (pointer: CGPoint, card: CGPoint)?
    private var hasMoved = false
    /// Events measure down from the top of the first screen, and windows up from its bottom.
    private static func pointer(_ event: NSEvent) -> CGPoint { event.cgEvent.map { CGPoint(x: $0.location.x, y: -$0.location.y) } ?? NSEvent.mouseLocation }
    /// The whole card is a handle.
    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown: grabbed = (Self.pointer(event), frame.origin); hasMoved = false
        case .leftMouseDragged:
            if let grabbed {
                let now = Self.pointer(event), by = CGPoint(x: now.x - grabbed.pointer.x, y: now.y - grabbed.pointer.y)
                // A click can shake a little.
                if hasMoved || hypot(by.x, by.y) > 3 { hasMoved = true; setFrameOrigin(CGPoint(x: grabbed.card.x + by.x, y: grabbed.card.y + by.y)) }
                return
            }
        case .leftMouseUp: if hasMoved { onMoved(frame) }; grabbed = nil
        default: break
        }
        super.sendEvent(event)
    }
}
private final class CardHost: NSHostingView<AnyView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

struct DesktopCardView: View {
    @Environment(Store.self) private var store
    var body: some View {
        @Bindable var store = store
        TimelineView(.everyMinute) { time in
            CardBoardView(store.card.kind, entry: entry(time.date), size: store.card.fittingSize.family)
        }
        .contentShape(.rect)
        .contextMenu {
            Button("Open ScoreDeck") { store.openMain() }
            Picker("Theme", selection: $store.card.theme) { ForEach(BoardTheme.allCases, id: \.self) { Text($0.name).tag($0) } }
            Picker("Transparency", selection: $store.card.clear) { ForEach([0.0, 25, 50, 75, 100], id: \.self) { Text("\(Int($0))%").tag($0) } }
            Divider()
            Button("Hide this card") { store.card.isOn = false }
        }
        .accessibilityElement(children: .contain).accessibilityLabel("ScoreDeck desktop card")
    }
    private static let pictures = URL.cachesDirectory.appending(path: ImageFiles.folder)
    private func entry(_ now: Date) -> ScoresEntry {
        let card = store.card, look = Skin(style: .transparent, theme: card.theme, clear: card.clear / 100, colour: card.colour), data = store.data
        let entries: [ScoresEntry] = switch card.kind {
        case .scores: ScoresEntry.scores(data, at: [now], look: look, pictures: Self.pictures)
        case .team: ScoresEntry.team(data, card.team, at: [now], look: look, pictures: Self.pictures)
        case .countdown: ScoresEntry.countdown(data, to: .match, card.team, at: [now], look: look, pictures: Self.pictures)
        case .rankings: [ScoresEntry.rankings(data, card.ranking, look: look, pictures: Self.pictures)]
        }
        return entries.first ?? ScoresEntry()
    }
}

extension BoardTheme { var name: String { switch self { case .auto: "Match my Mac"; case .day: "Day"; case .night: "Night" } } }
extension BoardKind { var name: String { switch self { case .scores: "Scores"; case .team: "My team"; case .countdown: "Countdown"; case .rankings: "ICC rankings" } } }

struct DesktopSettings: View {
    @Environment(Store.self) private var store
    var body: some View {
        @Bindable var store = store
        Form {
            SwiftUI.Section {
                Toggle("Show a see-through card on the desktop", isOn: $store.card.isOn)
            } footer: { Text("Your wallpaper shows through it. Drag it anywhere. It is there while ScoreDeck is running, and other windows cover it.").multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading) }
            SwiftUI.Section {
                Picker("Show", selection: $store.card.kind) { ForEach(BoardKind.allCases, id: \.self) { Text($0.name).tag($0) } }
                if store.card.kind == .team || store.card.kind == .countdown {
                    Picker("Team", selection: $store.card.team) {
                        Text(store.card.kind == .team ? "The first one I follow" : "Everything I follow").tag(String?.none)
                        ForEach(store.data.following.map(\.entry)) { Text($0.name).tag(String?.some($0.id)) }
                    }
                }
                if store.card.kind == .rankings {
                    Picker("Ranking", selection: $store.card.ranking) { ForEach(RankKind.allCases, id: \.self) { Text("\($0.isWomens ? "Women's" : "Men's") \($0.name)").tag($0) } }
                }
                let sizes = CardChoice.sizes(store.card.kind)
                if sizes.count > 1 {
                    Picker("Size", selection: Binding { store.card.fittingSize } set: { store.card.size = $0 }) { ForEach(sizes, id: \.self) { Text($0.rawValue.capitalized).tag($0) } }.pickerStyle(.segmented)
                }
            }
            SwiftUI.Section {
                Picker("Theme", selection: $store.card.theme) { ForEach(BoardTheme.allCases, id: \.self) { Text($0.name).tag($0) } }.pickerStyle(.segmented)
                LabeledContent("Transparency") {
                    Slider(value: $store.card.clear, in: 0...100) { Text("Transparency") }.labelsHidden()
                    Text("\(Int(store.card.clear.rounded()))%").monospacedDigit().frame(width: 42, alignment: .trailing)
                }
                CardColour()
            } footer: { Text("Night has light words, for a dark wallpaper. Day has dark words, for a bright one. The last two digits of the colour are how solid it is: 00 is clear, FF is solid.").multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading) }
        }
        .formStyle(.grouped)
    }
}

/// The background as one hex code, with its transparency in the last two digits, like a colour in a PNG.
private struct CardColour: View {
    @Environment(Store.self) private var store
    @Environment(\.colorScheme) private var scheme
    @State private var typed = ""
    @State private var isWrong = false
    @FocusState private var isTyping: Bool
    private var themes: String { Skin.background(isDark: store.card.theme == .night || store.card.theme == .auto && scheme == .dark) }
    private var rgb: String { store.card.colour ?? themes }
    private var code: String { HexColour.code(rgb, alpha: 1 - store.card.clear / 100) }
    var body: some View {
        LabeledContent("Background colour") {
            if store.card.colour != nil { Button("Reset", systemImage: "arrow.uturn.backward") { store.card.colour = nil }.labelStyle(.iconOnly).buttonStyle(.borderless).help("Use the theme's colour") }
            ColorPicker("Background colour", selection: Binding { Color(hex: rgb) } set: { if let picked = Self.digits($0) { choose(picked) } }, supportsOpacity: false).labelsHidden()
            TextField("Hex code", text: $typed).labelsHidden().textFieldStyle(.roundedBorder).monospaced().frame(width: 108).focused($isTyping).onSubmit(read)
        }
        .onAppear { typed = code }
        // The slider can move while the cursor is still here, and leaving must not put the old code back.
        .onChange(of: code) { typed = code; isWrong = false }
        .onChange(of: isTyping) { if !isTyping { read() } }
        if isWrong { Text("Use a code like #17101F66.").font(.callout).foregroundStyle(.red) }
    }
    private func read() {
        guard let colour = HexColour(typed) else { isWrong = true; return }
        isWrong = false
        choose(colour.rgb)
        // The code holds 256 steps, so leave the slider alone unless the code moved.
        if let alpha = colour.alpha, HexColour.code(rgb, alpha: alpha) != code { store.card.clear = (1 - alpha) * 100 }
        typed = code
    }
    private func choose(_ digits: String) { store.card.colour = digits == themes ? nil : digits }
    private static func digits(_ colour: Color) -> String? {
        guard let c = NSColor(colour).usingColorSpace(.sRGB) else { return nil }
        return [c.redComponent, c.greenComponent, c.blueComponent].map { String(format: "%02X", Int((min(1, max(0, $0)) * 255).rounded())) }.joined()
    }
}

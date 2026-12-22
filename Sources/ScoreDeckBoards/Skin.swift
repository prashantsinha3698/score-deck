import ScoreDeckCore
import ScoreDeckUI
import SwiftUI
import WidgetKit

package enum BoardStyle: String, CaseIterable { case standard, classic, retro, minimal, transparent }
package enum BoardTheme: String, Codable, CaseIterable { case auto, day, night }

/// How one copy of a widget looks. Every colour is one of the app's own, or a darker or paler step of it.
///
/// Classic is the painted board at a cricket ground, with numbers hung on it. Retro is a station board with flaps that turn:
/// dark flaps on cream paper by day, and cream flaps on walnut by night.
/// Minimal is type alone. Transparent lets the desktop through.
package struct Skin: Equatable {
    package var style = BoardStyle.standard
    package var theme = BoardTheme.auto
    /// How much of the desktop Transparent lets through, from 0 to 1.
    package var clear = 0.6
    /// Transparent's own background colour, as six hex digits. Nil for the theme's.
    package var colour: String?
    /// macOS is drawing the widget in one colour, over its own glass, so ours would only get in the way.
    var isPlain = false
    /// The widget is drawn as a picture, which cannot run a clock.
    var isPicture = false

    package init(style: BoardStyle = .standard, theme: BoardTheme = .auto, clear: Double = 0.6, colour: String? = nil) { self.style = style; self.theme = theme; self.clear = clear; self.colour = colour }

    /// In a widget, macOS puts its own glass behind what is clear, and that is dark or light like the Mac. Dark words chosen for day vanish on dark glass.
    /// So once more than half of the background is gone, Transparent goes by the Mac.
    var onGlass: Skin { var skin = self; if style == .transparent, clear > 0.5 { skin.theme = .auto }; return skin }
    /// On the desktop card the theme picks the words, except over a colour of someone's own that hides most of the wallpaper.
    var onDesktop: Skin { var skin = self; if clear <= 0.5, let own = colour.flatMap(HexColour.init) { skin.theme = own.isDark ? .night : .day }; return skin }
    package static func background(isDark: Bool) -> String { isDark ? "17101F" : "F8F6FB" }

    fileprivate func tone(_ day: String, _ night: String) -> Color {
        switch theme { case .auto: Color(day: day, night: night); case .day: Color(hex: day); case .night: Color(hex: night) }
    }
    var scheme: ColorScheme? { switch theme { case .auto: nil; case .day: .light; case .night: .dark } }

    // MARK: Colours

    var ink: Color {
        if isPlain { return .primary }
        return switch style { case .classic: Theme.cream; case .retro: tone("2A1745", "FFF6E3"); default: .primary }
    }
    var soft: Color {
        if isPlain { return .secondary }
        return switch style { case .classic: Theme.cream.opacity(0.74); case .retro: ink.opacity(0.7); case .transparent: .primary.opacity(0.7 + 0.25 * clear); default: .secondary }
    }
    var line: Color {
        if isPlain { return .primary.opacity(0.2) }
        return switch style { case .classic: Theme.cream.opacity(0.22); case .retro: ink.opacity(0.16); case .minimal: .clear; default: .primary.opacity(0.12) }
    }
    var accent: Color {
        if isPlain { return .primary }
        return switch style { case .classic: Theme.marigold; case .retro: tone("B51F4B", "FFB73B"); case .minimal: ink; default: tone("6A3FC8", "B99BFF") }
    }
    /// Keeps words readable over a busy wallpaper. It grows as the background fades.
    var halo: Color { isPlain || style != .transparent ? .clear : tone("FFFFFF", "120C19").opacity(min(0.9, clear)) }
    var live: Color { isPlain ? .primary : tone("DB2158", style == .retro ? "FF6A8E" : "E8316A") }
    var waiting: Color {
        if isPlain { return .primary }
        return switch style { case .classic: Theme.marigold; case .retro: tone("8F5200", "FFB73B"); default: tone("B86A00", "FFB73B") }
    }
    func colour(_ sport: Sport) -> Color {
        if isPlain { return .primary }
        if style == .classic { return Theme.marigold }
        return switch sport { case .cricket: tone("1F7A52", "4FCB94"); case .football: tone("2D6BD0", "6CA6FF"); case .basketball: tone("C2410C", "FF8650"); case .formula1: waiting }
    }

    // MARK: Shape

    var showsBadges: Bool { style != .minimal }
    /// Scores hang on the board one digit at a time.
    var hasPlates: Bool { style == .classic || style == .retro }
    var design: Font.Design { style == .classic ? .serif : .default }
    var width: Font.Width { style == .retro ? .condensed : .standard }

    // MARK: Background

    /// Lies under `ground`, and only where macOS keeps a widget's background: in the gallery and while widgets are being edited. It would put black there.
    /// macOS takes it away at rest but says that it is still there, so the widget cannot choose between the two by itself.
    var base: Color { style == .minimal ? tone("FFFFFF", "120C19") : tone("F8F6FB", "17101F") }

    @ViewBuilder var ground: some View {
        switch style {
        case .standard: tone("F8F6FB", "17101F")
        case .minimal: tone("FFFFFF", "120C19")
        // A plain colour, because a material is drawn inside the widget, cannot see the desktop and so comes out solid.
        case .transparent: (colour.map { Color(hex: $0) } ?? tone("F8F6FB", "17101F")).opacity(1 - clear)
        case .classic:
            LinearGradient(colors: [tone("22694B", "173B2D"), tone("185039", "0F271F")], startPoint: .top, endPoint: .bottom)
                .overlay { ContainerRelativeShape().inset(by: 5).stroke(Theme.cream.opacity(0.2), lineWidth: 1) }
        case .retro:
            LinearGradient(colors: [tone("FFF6E3", "3A2416"), tone("F7E8CC", "24150C")], startPoint: .top, endPoint: .bottom)
                .overlay(alignment: .bottomTrailing) { Stripes(colours: [tone("DB2158", "E8316A"), Theme.marigold, tone("1F7A52", "4FCB94")]) }
        }
    }
}

/// Three stripes across a corner, like the sleeve of an old shirt. They stop short of where words can reach.
private struct Stripes: View {
    let colours: [Color]
    var body: some View {
        ZStack { ForEach(Array(colours.enumerated()), id: \.offset) { index, colour in Corner(from: 16 + Double(index) * 6.5).stroke(colour.opacity(0.6), lineWidth: 4) } }.frame(width: 80, height: 80).clipped()
    }
    private struct Corner: Shape {
        let from: Double
        func path(in box: CGRect) -> Path { Path { $0.move(to: CGPoint(x: box.maxX - from - 9, y: box.maxY + 9)); $0.addLine(to: CGPoint(x: box.maxX + 9, y: box.maxY - from - 9)) } }
    }
}

extension EnvironmentValues { @Entry var skin = Skin() }

/// How much room a board has. Widgets take it from macOS, and the desktop card from its settings.
extension EnvironmentValues { @Entry var boardSize = WidgetFamily.systemMedium }

/// Which board to draw.
package enum BoardKind: String, Codable, CaseIterable { case scores, team, countdown, rankings }

struct BoardView: View {
    let kind: BoardKind
    let entry: ScoresEntry
    var body: some View {
        switch kind { case .scores: ScoresView(entry: entry); case .team: TeamView(entry: entry); case .countdown: CountdownView(entry: entry); case .rankings: RankingsBoard(entry: entry) }
    }
}

/// A board as one of macOS's widgets.
package struct WidgetBoardView: View {
    @Environment(\.widgetFamily) private var family
    let kind: BoardKind
    let entry: ScoresEntry
    package init(_ kind: BoardKind, entry: ScoresEntry) { self.kind = kind; self.entry = entry }
    package var body: some View {
        BoardView(kind: kind, entry: entry).environment(\.boardSize, family).modifier(Skinned(look: entry.look.onGlass)).containerBackground(for: .widget) { entry.look.onGlass.base }
    }
}

/// A board in ScoreDeck's own window. Nothing lies behind it but the desktop, so its background is exactly as thin as asked.
package struct CardBoardView: View {
    let kind: BoardKind
    let entry: ScoresEntry
    let size: WidgetFamily
    package init(_ kind: BoardKind, entry: ScoresEntry, size: WidgetFamily) { self.kind = kind; self.entry = entry; self.size = size }
    package var body: some View {
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous), room = size.room
        BoardView(kind: kind, entry: entry).environment(\.boardSize, size).padding(18).frame(width: room.width, height: room.height).modifier(Dressed(look: entry.look.onDesktop))
            .background { entry.look.onDesktop.ground }.clipShape(shape).containerShape(shape)
    }
}

extension WidgetFamily {
    /// The sizes macOS gives widgets on a desktop.
    package var room: CGSize { switch self { case .systemSmall: CGSize(width: 164, height: 164); case .systemLarge: CGSize(width: 344, height: 344); default: CGSize(width: 344, height: 164) } }
}

struct Skinned: ViewModifier {
    @Environment(\.widgetRenderingMode) private var mode
    @Environment(\.widgetContentMargins) private var margins
    let look: Skin
    func body(content: Content) -> some View {
        if mode == .accented { Painted(look: look, content: content.padding(margins)) } else {
            content.padding(margins).frame(maxWidth: .infinity, maxHeight: .infinity).modifier(Dressed(look: look))
                .background { if mode == .fullColor { look.ground.clipShape(ContainerRelativeShape()) } }
        }
    }
}

struct Dressed: ViewModifier {
    @Environment(\.widgetRenderingMode) private var mode
    @Environment(\.colorScheme) private var scheme
    let look: Skin
    func body(content: Content) -> some View {
        var skin = look
        let _ = skin.isPlain = mode != .fullColor
        content.environment(\.skin, skin).foregroundStyle(skin.ink, skin.soft).fontDesign(skin.design).fontWidth(skin.width)
            .shadow(color: skin.halo, radius: 0.8).shadow(color: skin.halo, radius: 3)
            // In one colour macOS picks light or dark to suit the glass behind.
            .environment(\.colorScheme, skin.isPlain ? scheme : skin.scheme ?? scheme)
    }
}

/// At rest on the desktop macOS takes away a widget's background, puts glass there and turns every word white. A picture may keep its colours,
/// so the whole widget becomes one, with its own background in it. Transparent leaves that background thin, and the desktop shows through.
struct Painted<Content: View>: View {
    @Environment(\.self) private var values
    let look: Skin
    let content: Content
    var body: some View {
        GeometryReader { box in
            if let picture = paint(box.size) {
                Image(decorative: picture, scale: values.displayScale).resizable().widgetAccentedRenderingMode(.fullColor)
                    .clipShape(ContainerRelativeShape()).accessibilityRepresentation { content }
            }
        }
    }
    private func paint(_ size: CGSize) -> CGImage? {
        var skin = look
        skin.isPicture = true
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
        let view = content.frame(width: size.width, height: size.height).modifier(Dressed(look: skin)).background { skin.ground }.containerShape(shape)
            .environment(\.widgetRenderingMode, .fullColor).environment(\.self, values)
        let renderer = ImageRenderer(content: view)
        renderer.scale = max(2, values.displayScale)
        return renderer.cgImage
    }
}

// MARK: Parts that change with the style

/// A line between rows. Minimal leaves the space to do it.
struct Rule: View {
    @Environment(\.skin) private var skin
    var body: some View { skin.line.frame(height: skin.style == .classic || skin.style == .retro ? 1 : 0.5).frame(maxWidth: .infinity) }
}

/// Numbers on plates: hung on the painted board, or on flaps that turn when a digit changes.
struct Plates: View {
    @Environment(\.skin) private var skin
    let text: String
    let size: CGFloat
    init(_ text: String, size: CGFloat) { self.text = text; self.size = size }
    var body: some View {
        HStack(spacing: max(1, size * 0.08)) {
            ForEach(Array(text.enumerated()), id: \.offset) { _, letter in
                if letter.isNumber { plate(String(letter)) } else if letter == " " { Color.clear.frame(width: size * 0.05, height: 1) } else { Text(String(letter)).font(.system(size: size * 0.9, weight: .bold)).foregroundStyle(.secondary) }
            }
        }
        .fixedSize().accessibilityElement(children: .ignore).accessibilityLabel(text)
    }
    private func plate(_ digit: String) -> some View {
        ZStack { Text(digit).font(.system(size: size, weight: .bold, design: skin.style == .classic ? .serif : .rounded)).fontWidth(.standard).monospacedDigit().foregroundStyle(PlateLook(skin).ink).id(digit).transition(.push(from: .top)) }
            .frame(width: size * 0.84, height: size * 1.3).modifier(PlateBack(size: size)).widgetAccentable()
    }
}

struct PlateLook {
    let ink: Color, top: Color, bottom: Color, edge: Color
    init(_ skin: Skin) {
        if skin.isPlain { ink = .primary; top = .primary.opacity(0.14); bottom = top; edge = .primary.opacity(0.18); return }
        switch skin.style {
        case .classic: ink = Theme.cream; top = Color(hex: "10291E"); bottom = Color(hex: "0B1E16"); edge = Theme.cream.opacity(0.28)
        case .retro: ink = skin.tone("FFB73B", "3A2416"); top = skin.tone("43295F", "F6E8CB"); bottom = skin.tone("2A1745", "DFCBA3"); edge = .white.opacity(0.14)
        default: ink = Theme.cream; top = Color(hex: "3E2A59"); bottom = Theme.plum; edge = .white.opacity(0.12)
        }
    }
}

struct PlateBack: ViewModifier {
    @Environment(\.skin) private var skin
    let size: CGFloat
    func body(content: Content) -> some View {
        let look = PlateLook(skin), shape = RoundedRectangle(cornerRadius: skin.style == .classic ? 1.5 : skin.style == .retro ? size * 0.16 : size * 0.38)
        content.background(LinearGradient(colors: [look.top, look.bottom], startPoint: .top, endPoint: .bottom), in: shape).clipShape(shape)
            // The gap a flap turns on.
            .overlay { if skin.style == .retro { (skin.isPlain ? Color.black.opacity(0.12) : skin.tone("000000", "3A2416").opacity(0.4)).frame(height: max(0.5, size * 0.05)) } }
            // The nail a plate hangs from.
            .overlay(alignment: .top) { if skin.style == .classic, size >= 18 { Circle().fill(look.edge).frame(width: 2, height: 2).padding(.top, 2) } }
            .overlay { shape.strokeBorder(look.edge, lineWidth: 0.5) }
    }
}

import AppIntents
import ScoreDeckBoards

enum WidgetStyle: String, AppEnum, CaseIterable {
    case standard, classic, retro, minimal, transparent
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Style"
    static let caseDisplayRepresentations: [WidgetStyle: DisplayRepresentation] = [.standard: "Default", .classic: "Classic", .retro: "Retro", .minimal: "Minimal", .transparent: "Transparent"]
}

enum WidgetTheme: String, AppEnum, CaseIterable {
    case auto, day, night
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Theme"
    static let caseDisplayRepresentations: [WidgetTheme: DisplayRepresentation] = [.auto: "Match my Mac", .day: "Day", .night: "Night"]
}

extension Skin {
    /// From what was picked in Edit. The slider counts to 100.
    init(_ style: WidgetStyle, _ theme: WidgetTheme, _ clear: Double) { self.init(style: BoardStyle(rawValue: style.rawValue) ?? .standard, theme: BoardTheme(rawValue: theme.rawValue) ?? .auto, clear: clear / 100) }
}

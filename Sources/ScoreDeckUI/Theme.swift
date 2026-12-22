import AppKit
import ScoreDeckCore
import SwiftUI

/// Colours come from a day-night match: the pink ball, the marigold sunset and the plum sky after it.
/// Every screen takes its colours from here.
package enum Theme {
    package static let background = dynamic("F8F6FB", "17101F")
    package static let card = dynamic("FFFFFF", "231A30")
    package static let line = dynamic("E6E0EE", "3A2D4D")
    package static let accent = dynamic("6A3FC8", "B99BFF")

    /// The pink ball. Only for play happening now, wickets and the umpire's backdrop.
    package static let ball = dynamic("DB2158", "E8316A")
    package static let sun = dynamic("B86A00", "FFB73B")
    package static let field = dynamic("1F7A52", "4FCB94")
    package static let sky = dynamic("2D6BD0", "6CA6FF")
    package static let hoop = dynamic("C2410C", "FF8650")
    package static let six = dynamic("6A3FC8", "8357E0")

    // The two sides of a title star. Deep gold is the greatest prize, champagne a T20 World Cup.
    package static let goldLight = dynamic("E9A93A", "FFE19A"), goldShade = dynamic("B06A04", "DE9019")
    package static let champagneLight = dynamic("DDB978", "FFF6DF"), champagneShade = dynamic("96713A", "BFA069")
    /// A number beside a champagne star.
    package static let champagne = dynamic("8A6A33", "EBD5A6")

    // The umpire looks the same day and night.
    package static let pink = Color(hex: "FF3D6E"), marigold = Color(hex: "FFB73B"), plum = Color(hex: "2A1745"), cream = Color(hex: "FFF6E3")

    private static func dynamic(_ light: String, _ dark: String) -> Color { Color(day: light, night: dark) }
}

package enum Appearance: String, CaseIterable, Identifiable {
    case system = "Match my Mac", light = "Day", dark = "Night"
    package var id: Self { self }
    package static let key = "appearance"
    package static var saved: Appearance { UserDefaults.standard.string(forKey: key).flatMap(Appearance.init) ?? .system }
    @MainActor package func apply() {
        NSApplication.shared.appearance = switch self { case .system: nil; case .light: NSAppearance(named: .aqua); case .dark: NSAppearance(named: .darkAqua) }
    }
}

extension Sport {
    package var colour: Color { switch self { case .cricket: Theme.field; case .football: Theme.sky; case .basketball: Theme.hoop; case .formula1: Theme.sun } }
}

extension Color {
    /// One colour by day and another by night, following the Mac or the view around it.
    package init(day: String, night: String) {
        self.init(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(Color(hex: night)) : NSColor(Color(hex: day)) })
    }
    package init(hex: String) {
        let value = UInt32(hex.trimmingCharacters(in: CharacterSet(charactersIn: "#")), radix: 16) ?? 0x888888
        self.init(red: Double(value >> 16 & 255) / 255, green: Double(value >> 8 & 255) / 255, blue: Double(value & 255) / 255)
    }
}

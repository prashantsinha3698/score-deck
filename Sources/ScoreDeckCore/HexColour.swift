import Foundation

/// A colour as a hex code. Like a PNG's, it can end with how solid it is: 00 is clear and FF is solid.
public struct HexColour: Equatable, Sendable {
    /// Six digits, in capitals and without the #.
    public let rgb: String
    /// From 0, clear, to 1, solid. Nil when the code does not say.
    public let alpha: Double?

    /// Reads #RGB, #RGBA, #RRGGBB and #RRGGBBAA, with or without the #.
    public init?(_ text: String) {
        var digits = text.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if digits.hasPrefix("#") { digits.removeFirst() }
        guard digits.allSatisfy({ $0.isASCII && $0.isHexDigit }) else { return nil }
        if digits.count == 3 || digits.count == 4 { digits = digits.map { "\($0)\($0)" }.joined() }
        guard digits.count == 6 || digits.count == 8 else { return nil }
        rgb = String(digits.prefix(6))
        alpha = digits.count == 8 ? Int(digits.suffix(2), radix: 16).map { Double($0) / 255 } : nil
    }
    public static func code(_ rgb: String, alpha: Double) -> String { "#" + rgb + String(format: "%02X", Int((min(1, max(0, alpha)) * 255).rounded())) }

    /// Light words read better on it than dark ones.
    public var isDark: Bool {
        let value = Int(rgb, radix: 16) ?? 0
        let light = [(16, 0.2126), (8, 0.7152), (0, 0.0722)].reduce(0.0) { sum, part in
            let c = Double(value >> part.0 & 255) / 255
            return sum + part.1 * (c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4))
        }
        return light < 0.179
    }
}

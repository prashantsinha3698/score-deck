import Foundation

/// The notch card has room for a word or two beside the camera and one short line below it.
extension Moment {
    /// Long titles said shorter. The app's own banner and VoiceOver keep the full ones.
    private static let shorter = [
        "Penalty shoot-out": "Shoot-out", "Substitution": "Sub", "Review successful": "Review won", "Review unsuccessful": "Review lost", "The chase begins": "Chase begins", "The toss": "Toss",
        "Rain stops play": "Rain break", "Bad light stops play": "Bad light", "Play has stopped": "Play stopped", "Half-time in extra time": "Half-time", "Last 15 minutes": "Last 15 min", "Match shortened": "Fewer overs", "Real Madrid win!": "Madrid win!",
    ]
    /// What happened, on one or two lines.
    public var headline: String { Self.headline(title) }
    public static func headline(_ title: String) -> String {
        var text = shorter[title] ?? title
        if text.hasPrefix("Starts in ") { text = "In " + text.dropFirst(10) }
        text = text.replacing(" partnership", with: " stand").replacing(" substitutions", with: " subs")
        // A number stays with its unit.
        for unit in ["min", "hr"] { text = text.replacing(" \(unit)", with: "\u{A0}\(unit)") }
        let words = text.split(separator: " ")
        guard words.count > 1, text.count > 7 else { return text }
        // Break where the longer line is shortest.
        return (1..<words.count).map { (words[..<$0].joined(separator: " "), words[$0...].joined(separator: " ")) }
            .min { max($0.0.count, $0.1.count) < max($1.0.count, $1.1.count) }.map { "\($0.0)\n\($0.1)" } ?? text
    }

    /// The rest, in lines that take turns below the camera. Long ones break between facts or names.
    public var lines: [String] { [detail, score].filter { !$0.isEmpty }.flatMap { Self.fit($0) } }
    private static func fit(_ text: String, _ limit: Int = 40) -> [String] {
        guard text.count > limit else { return [text] }
        for mark in [" · ", ", "] {
            let parts = text.components(separatedBy: mark)
            guard parts.count > 1 else { continue }
            var lines = [parts[0]]
            for part in parts.dropFirst() {
                if lines[lines.count - 1].count + mark.count + part.count <= limit { lines[lines.count - 1] += mark + part } else { lines.append(part) }
            }
            return lines.flatMap { mark == " · " ? fit($0, limit) : [$0] }
        }
        // The card can shrink a line a little. Beyond that, break a sentence where the longer half is shortest.
        guard text.count > limit + 4 else { return [text] }
        let words = text.split(separator: " ").map(String.init)
        return (1..<max(2, words.count)).map { [words.prefix($0), words.dropFirst($0)].map { $0.joined(separator: " ") } }.min { $0.map(\.count).max()! < $1.map(\.count).max()! }!.filter { !$0.isEmpty }
    }
}

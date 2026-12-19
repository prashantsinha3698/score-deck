import Foundation

/// A Grand Prix circuit, drawn from above. Tall ones are turned on their side, because the places they are shown are wide.
public struct Circuit: Sendable, Hashable {
    public var place: String
    public var name: String
    /// In metres.
    public var length: Int
    public var firstRace: Int
    /// Points around the lap, on a square of 1,000.
    public var outline: [CGPoint]

    static let all: [Circuit] = list.split(separator: "\n").compactMap { line in
        let part = line.split(separator: "|").map(String.init)
        guard part.count == 5, let length = Int(part[2]), let first = Int(part[3]) else { return nil }
        let points = part[4].split(separator: " ").compactMap { pair -> CGPoint? in
            let xy = pair.split(separator: ",").compactMap { Double($0) }
            return xy.count == 2 ? CGPoint(x: xy[0], y: xy[1]) : nil
        }
        // The longer side is always 1,000.
        let isTall = (points.map(\.y).max() ?? 0) > (points.map(\.x).max() ?? 0)
        return Circuit(place: part[0], name: part[1], length: length, firstRace: first, outline: isTall ? points.map { CGPoint(x: 1000 - $0.y, y: $0.x) } : points)
    }
    private static let names = all.map { (key: Catalogue.plain("\($0.place) \($0.name)"), circuit: $0) }
    /// Where OpenF1 uses a name the outlines do not.
    private static let others = ["monte carlo": "monaco", "algarve international circuit": "portimao", "kuala lumpur": "sepang", "yas island": "yas marina", "spa": "spa francorchamps"]
    /// The circuit by OpenF1's short name for it: "Sakhir", "Monte Carlo". Nil for a new one that is not drawn yet.
    public static func named(_ name: String) -> Circuit? {
        let plain = Catalogue.plain(name), wanted = others[plain] ?? plain
        return wanted.isEmpty ? nil : names.first { $0.key.contains(wanted) }?.circuit
    }

    /// `count` points at even distances around the lap, the last of which joins the first.
    public func lap(_ count: Int) -> [CGPoint] {
        guard let first = outline.first else { return [] }
        let closed = outline + [first]
        var lengths = [0.0]
        for (a, b) in zip(closed, closed.dropFirst()) { lengths.append(lengths.last! + hypot(b.x - a.x, b.y - a.y)) }
        var points: [CGPoint] = [], piece = 0
        for index in 0..<count {
            let wanted = lengths.last! * Double(index) / Double(count)
            while lengths[piece + 1] < wanted { piece += 1 }
            let span = lengths[piece + 1] - lengths[piece], share = span > 0 ? (wanted - lengths[piece]) / span : 0
            points.append(CGPoint(x: closed[piece].x + (closed[piece + 1].x - closed[piece].x) * share, y: closed[piece].y + (closed[piece + 1].y - closed[piece].y) * share))
        }
        return points
    }
    /// When a car passes each of those points, from 0 to 1. It slows for corners, as cars do.
    public static func times(_ lap: [CGPoint]) -> [Double] {
        let count = lap.count
        guard count > 8 else { return lap.indices.map { Double($0) / Double(max(1, count)) } }
        func angle(_ a: CGPoint, _ b: CGPoint) -> Double { atan2(b.y - a.y, b.x - a.x) }
        let bends = lap.indices.map { i in
            let turn = angle(lap[i], lap[(i + 3) % count]) - angle(lap[(i + count - 3) % count], lap[i])
            return min(1, abs(atan2(sin(turn), cos(turn))) / 0.9)
        }
        // Braking starts before the corner and speed comes back after it.
        let cost = lap.indices.map { i in 1 + 1.8 * (-6...6).map { bends[(i + $0 + count) % count] }.reduce(0, +) / 13 }
        var times = [0.0]
        for value in cost { times.append(times.last! + value) }
        return times.map { $0 / times.last! }
    }
}

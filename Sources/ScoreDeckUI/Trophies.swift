import ScoreDeckCore
import SwiftUI

/// Stars for the greatest prize in a team's sport, drawn beside its name.
/// Up to five of a kind are drawn. After that one star and a number say it better.
package struct TitleStars: View {
    let stars: [Honours.Stars]
    let size: CGFloat
    /// How many may show, so that they can arrive one after another.
    var shown = Int.max
    package init(_ stars: [Honours.Stars], size: CGFloat = 12, shown: Int = .max) { self.stars = stars; self.size = size; self.shown = shown }
    package var body: some View {
        if !stars.isEmpty {
            HStack(spacing: size * 0.45) {
                ForEach(Array(stars.enumerated()), id: \.element.id) { index, kind in
                    let before = stars.prefix(index).reduce(0) { $0 + Self.drawn($1) }
                    HStack(spacing: size * 0.12) {
                        ForEach(0..<Self.drawn(kind), id: \.self) { place in
                            StarMark(star: kind.star, size: size).scaleEffect(before + place < shown ? 1 : 0.01).opacity(before + place < shown ? 1 : 0)
                        }
                        if kind.years.count > Honours.Stars.most {
                            Text("\(kind.years.count)").font(.system(size: size, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(StarMark.colour(kind.star)).padding(.leading, size * 0.1)
                        }
                    }
                }
            }
            .fixedSize().help(words).accessibilityElement(children: .ignore).accessibilityLabel(words)
        }
    }
    package static func drawn(_ stars: Honours.Stars) -> Int { stars.years.count > Honours.Stars.most ? 1 : stars.years.count }
    package static func drawn(_ stars: [Honours.Stars]) -> Int { stars.reduce(0) { $0 + drawn($1) } }
    /// "ODI World Cup 1983, 2011. T20 World Cup 2007, 2024, 2026." A long list gives only the number.
    private var words: String { stars.map { $0.years.count > 8 ? "\($0.years.count) times: \($0.title)" : "\($0.title) \($0.years.joined(separator: ", "))" }.joined(separator: ". ") + "." }
}

/// A star cut like metal, each point with a bright side and a shaded one.
/// The deep gold one is the greatest prize. The smaller champagne one is a T20 World Cup.
package struct StarMark: View {
    let star: Honours.Star
    let size: CGFloat
    package init(star: Honours.Star, size: CGFloat) { self.star = star; self.size = size }
    package var body: some View {
        Group {
            switch star {
            case .gold: cut(Theme.goldLight, Theme.goldShade)
            case .champagne: cut(Theme.champagneLight, Theme.champagneShade)
            case .outline: StarShape().stroke(Theme.sun, style: .init(lineWidth: max(1, size * 0.11), lineJoin: .round)).padding(size * 0.05)
            }
        }
        .frame(width: size * Self.scale(star), height: size * Self.scale(star))
    }
    /// One group, so that a glow behind the star does not fall between its two sides.
    private func cut(_ light: Color, _ shade: Color) -> some View { StarShape().fill(light).overlay { StarShade().fill(shade) }.compositingGroup() }
    private static func scale(_ star: Honours.Star) -> CGFloat { star == .champagne ? 0.84 : 1 }
    static func colour(_ star: Honours.Star) -> Color { star == .champagne ? Theme.champagne : Theme.sun }
}

private struct StarShape: Shape {
    func path(in box: CGRect) -> Path { Path { $0.addLines(Self.corners(box)); $0.closeSubpath() } }
    /// Ten corners from the top, clockwise: a point, then a dip.
    static func corners(_ box: CGRect) -> [CGPoint] {
        let middle = middle(box), radius = min(box.width, box.height) / 2
        return (0..<10).map { step in
            let angle = Double(step) * .pi / 5 - .pi / 2, length = radius * (step.isMultiple(of: 2) ? 1 : 0.46)
            return CGPoint(x: middle.x + cos(angle) * length, y: middle.y + sin(angle) * length)
        }
    }
    static func middle(_ box: CGRect) -> CGPoint { CGPoint(x: box.midX, y: box.midY + box.height * 0.04) }
}

/// The side of each point that is turned from the light.
private struct StarShade: Shape {
    func path(in box: CGRect) -> Path {
        let corners = StarShape.corners(box)
        return Path { path in
            for point in stride(from: 0, to: 10, by: 2) { path.addLines([StarShape.middle(box), corners[point], corners[point + 1]]); path.closeSubpath() }
        }
    }
}

/// A cup for each kind of competition. They are ScoreDeck's own drawings, because the real ones are their organisers' designs.
package struct CupMark: View {
    let cup: Honours.Cup
    let height: CGFloat
    package init(_ cup: Honours.Cup, height: CGFloat) { self.cup = cup; self.height = height }
    package var body: some View {
        let isGold = ![.eared, .bowl, .plate, .urn].contains(cup)
        let metal = isGold ? [Color(hex: "D98F14"), Theme.marigold, Color(hex: "FFE2A3"), Theme.marigold, Color(hex: "C27A0A")] : [Color(hex: "8F86A6"), Color(hex: "CFC8DC"), Color(hex: "F6F3FA"), Color(hex: "C4BCD3"), Color(hex: "857B9C")]
        let edge = isGold ? Color(hex: "8A5200") : Color(hex: "5F5676")
        let shine = LinearGradient(colors: metal, startPoint: .leading, endPoint: .trailing)
        ZStack {
            CupLine(cup: cup, part: .handles).stroke(shine, style: .init(lineWidth: height * 0.055, lineCap: .round, lineJoin: .round))
            CupLine(cup: cup, part: .body).fill(shine)
            CupLine(cup: cup, part: .body).stroke(edge.opacity(0.45), style: .init(lineWidth: max(0.5, height * 0.008), lineJoin: .round))
            CupLine(cup: cup, part: .detail).stroke(edge.opacity(0.5), style: .init(lineWidth: max(0.6, height * 0.016), lineCap: .round, lineJoin: .round))
            CupLine(cup: cup, part: .base).fill(LinearGradient(colors: [Theme.plum.mix(with: .white, by: 0.12), Theme.plum.mix(with: .white, by: 0.3), Theme.plum], startPoint: .leading, endPoint: .trailing))
        }
        .frame(width: height * 100 / 120, height: height).accessibilityHidden(true)
    }
}

/// Drawn in a box 100 wide and 120 high, standing on its base.
private struct CupLine: Shape {
    enum Part { case base, body, handles, detail }
    let cup: Honours.Cup
    let part: Part
    func path(in box: CGRect) -> Path {
        var path = Path()
        func to(_ x: Double, _ y: Double) { path.addLine(to: .init(x: x, y: y)) }
        func move(_ x: Double, _ y: Double) { path.move(to: .init(x: x, y: y)) }
        func curve(_ x: Double, _ y: Double, _ ax: Double, _ ay: Double, _ bx: Double, _ by: Double) { path.addCurve(to: .init(x: x, y: y), control1: .init(x: ax, y: ay), control2: .init(x: bx, y: by)) }
        func circle(_ x: Double, _ y: Double, _ r: Double) { path.addEllipse(in: .init(x: x - r, y: y - r, width: 2 * r, height: 2 * r)) }
        /// The foot every goblet stands on, from the bottom of its bowl.
        func foot(_ y: Double) { to(54, y); to(54, 88); curve(66, 99, 55, 95, 62, 97); to(34, 99); curve(46, 88, 38, 97, 45, 95); to(46, y) }
        switch (part, cup) {
        case (.base, _):
            path.addRoundedRect(in: .init(x: 32, y: 98, width: 36, height: 7), cornerSize: .init(width: 1.5, height: 1.5))
            path.addRoundedRect(in: .init(x: 26, y: 104, width: 48, height: 16), cornerSize: .init(width: 2.5, height: 2.5))

        // A ball held up by two hands of metal.
        case (.body, .globe):
            move(38, 99); curve(27, 42, 45, 78, 28, 66); curve(73, 42, 38, 58, 62, 58); curve(62, 99, 72, 66, 55, 78); path.closeSubpath()
            circle(50, 28, 23)
        case (.detail, .globe):
            path.addEllipse(in: .init(x: 40, y: 5, width: 20, height: 46)); move(27.5, 28); to(72.5, 28)
            move(43, 96); curve(40, 60, 47, 80, 43, 70); move(57, 96); curve(60, 60, 53, 80, 57, 70)
        // Two ribbons that turn round each other.
        case (.body, .twist):
            move(40, 99); curve(26, 40, 46, 76, 24, 66); curve(52, 6, 28, 22, 42, 12); curve(60, 46, 48, 22, 64, 30); curve(74, 22, 68, 40, 74, 32); curve(60, 99, 82, 58, 54, 74); path.closeSubpath()
        case (.detail, .twist): move(48, 96); curve(60, 46, 46, 74, 64, 62); move(38, 42); curve(50, 16, 38, 30, 44, 22)
        case (.body, .tall):
            move(29, 10); to(71, 10); curve(54, 74, 71, 46, 64, 66); foot(74); curve(29, 10, 36, 66, 29, 46); path.closeSubpath()
        case (.handles, .tall): move(30, 20); curve(38, 58, 8, 22, 18, 54); move(70, 20); curve(62, 58, 92, 22, 82, 54)
        case (.detail, .tall): move(30, 18); to(70, 18); move(42, 26); curve(47, 66, 42, 46, 44, 58)
        // Known for its handles.
        case (.body, .eared):
            move(30, 14); to(70, 14); curve(54, 80, 74, 52, 66, 74); foot(80); curve(30, 14, 34, 74, 26, 52); path.closeSubpath()
        case (.handles, .eared): move(31, 18); curve(36, 70, -6, 8, 4, 62); move(69, 18); curve(64, 70, 106, 8, 96, 62)
        case (.detail, .eared): move(30, 21); to(70, 21); move(40, 28); curve(46, 72, 38, 52, 42, 64)
        case (.body, .bowl):
            move(14, 30); to(86, 30); curve(54, 78, 84, 62, 68, 74); foot(78); curve(14, 30, 32, 74, 16, 62); path.closeSubpath()
        case (.handles, .bowl): move(17, 38); curve(24, 60, 4, 38, 8, 58); move(83, 38); curve(76, 60, 96, 38, 92, 58)
        case (.detail, .bowl): move(15, 38); to(85, 38); move(28, 46); curve(44, 72, 30, 60, 36, 68)
        // A lid with a knob on it.
        case (.body, .urn):
            circle(50, 7, 5)
            move(30, 28); curve(70, 28, 34, 8, 66, 8); path.closeSubpath()
            move(28, 31); to(72, 31); curve(54, 80, 84, 60, 68, 74); foot(80); curve(28, 31, 32, 74, 16, 60); path.closeSubpath()
        case (.handles, .urn): move(27, 36); curve(26, 64, 8, 34, 10, 60); move(73, 36); curve(74, 64, 92, 34, 90, 60)
        case (.detail, .urn): move(24, 48); curve(76, 48, 40, 54, 60, 54); move(33, 58); curve(46, 76, 35, 67, 39, 72)
        case (.body, .plate): circle(50, 48, 44); move(38, 99); to(43, 88); to(57, 88); to(62, 99); path.closeSubpath()
        case (.detail, .plate):
            circle(50, 48, 33); circle(50, 48, 17)
            for step in 0..<12 { let angle = Double(step) * .pi / 6; circle(50 + cos(angle) * 38.5, 48 + sin(angle) * 38.5, 1.4) }
        // A ball about to drop through the hoop.
        case (.body, .ball):
            circle(50, 25, 22)
            move(26, 44); to(74, 44); curve(56, 86, 72, 62, 62, 76); curve(64, 99, 57, 92, 60, 96); to(36, 99); curve(44, 86, 40, 96, 43, 92); curve(26, 44, 38, 76, 28, 62); path.closeSubpath()
        case (.detail, .ball):
            move(28, 25); to(72, 25); move(50, 3); to(50, 44); move(34, 10); curve(34, 40, 43, 18, 43, 32); move(66, 10); curve(66, 40, 57, 18, 57, 32)
            move(34, 47); to(56, 80); move(50, 47); to(60, 68); move(66, 47); to(44, 80); move(50, 47); to(40, 68)
        case (.body, .wheel): move(40, 99); curve(45, 74, 45, 94, 46, 84); to(55, 74); curve(60, 99, 54, 84, 55, 94); path.closeSubpath(); circle(50, 40, 11)
        case (.handles, .wheel): circle(50, 40, 34); move(17, 40); to(39, 40); move(61, 40); to(83, 40); move(50, 51); to(50, 73)
        case (.detail, .wheel): circle(50, 40, 5)
        default: break
        }
        return path.applying(.init(scaleX: box.width / 100, y: box.height / 120)).offsetBy(dx: box.minX, dy: box.minY)
    }
}

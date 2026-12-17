import ScoreDeckCore
import SwiftUI

/// What the umpire is telling the scorer.
package enum Signal: Hashable {
    case ready, four, six, out, wide, noBall, bye, legBye
    package init(_ ball: CricketCard.Ball) {
        self = switch ball.kind {
        case .wicket: .out
        case .six: .six
        case .four: .four
        default: ball.label.contains("WD") ? .wide : ball.label.contains("NB") ? .noBall : ball.label.hasSuffix("LB") ? .legBye : ball.label.hasSuffix("B") ? .bye : .ready
        }
    }
    package init(_ moment: Moment.Kind) { self = switch moment { case .four: .four; case .wicket: .out; default: .six } }
    /// Where each arm points, in degrees outwards from straight up.
    var arms: (left: Double, right: Double) {
        switch self {
        case .ready: (166, 166)
        case .six: (18, 18)
        case .four: (166, 84)
        case .out: (166, 8)
        case .wide: (90, 90)
        case .noBall: (166, 90)
        case .bye: (166, 14)
        case .legBye: (166, 97)
        }
    }
    var waves: Bool { self == .four }
    var smiles: Bool { self == .six || self == .four }
}

/// The cricket umpire, giving the signal for the last ball.
package struct Umpire: View {
    let signal: Signal
    /// Changes with each ball, so two fours in a row are both signalled.
    var trigger: Int = 0
    var height: CGFloat = 56
    @Environment(\.accessibilityReduceMotion) private var still
    package init(signal: Signal, trigger: Int = 0, height: CGFloat = 56) { self.signal = signal; self.trigger = trigger; self.height = height }
    package var body: some View {
        Group {
            if signal.waves && !still {
                figure(signal.arms).phaseAnimator([0.0, -34, 14, -34, 0], trigger: trigger) { _, sway in
                    figure((signal.arms.left, signal.arms.right + sway))
                } animation: { _ in .easeInOut(duration: 0.22) }
            } else { figure(signal.arms) }
        }
        .animation(still ? nil : .spring(duration: 0.5, bounce: 0.4), value: signal)
        .frame(width: height * 1.5, height: height)
        .accessibilityHidden(true)
    }
    private func figure(_ arms: (left: Double, right: Double)) -> some View {
        ZStack {
            if signal == .legBye { Knee().fill(Theme.plum).transition(.move(edge: .bottom)) }
            Coat(left: arms.left, right: arms.right).fill(Theme.cream)
            Skin(left: arms.left, right: arms.right, finger: signal == .out).fill(Theme.marigold)
            Features(smiles: signal.smiles).fill(Theme.plum)
            Hat().fill(Theme.cream)
            Band().fill(Theme.plum)
        }
        .compositingGroup().shadow(color: Theme.plum.opacity(0.35), radius: height * 0.02, y: height * 0.01)
    }

    // All shapes share the icon's 1024-point drawing, centred in a wider frame so the arms can reach out.
    nonisolated fileprivate static func fit(_ path: Path, _ rect: CGRect) -> Path {
        let scale = rect.height / 1024
        return path.applying(CGAffineTransform(translationX: rect.midX - 512 * scale, y: rect.minY).scaledBy(x: scale, y: scale))
    }
    /// The hand's place for one arm. `side` is -1 for the left of the picture, 1 for the right.
    nonisolated fileprivate static func hand(_ angle: Double, _ side: Double, reach: Double = 1) -> CGPoint {
        let turn = angle * .pi / 180, length = (angle > 60 && angle < 130 ? 440 : 560) * reach
        return CGPoint(x: 512 + side * 170 + side * sin(turn) * length, y: 790 - cos(turn) * length)
    }
    fileprivate struct Coat: Shape {
        var left, right: Double
        var animatableData: AnimatablePair<Double, Double> { get { .init(left, right) } set { left = newValue.first; right = newValue.second } }
        func path(in rect: CGRect) -> Path {
            var path = Path()
            for (angle, side) in [(left, -1.0), (right, 1.0)] {
                var arm = Path(); arm.move(to: CGPoint(x: 512 + side * 170, y: 790)); arm.addLine(to: hand(angle, side, reach: 0.9))
                path = path.union(arm.strokedPath(.init(lineWidth: 124, lineCap: .round)))
            }
            path = path.union(Path(roundedRect: CGRect(x: 274, y: 706, width: 476, height: 500), cornerRadius: 110))
            return fit(path, rect).intersection(Path(rect.insetBy(dx: -rect.width, dy: 0)))
        }
    }
    fileprivate struct Skin: Shape {
        var left, right: Double
        let finger: Bool
        var animatableData: AnimatablePair<Double, Double> { get { .init(left, right) } set { left = newValue.first; right = newValue.second } }
        func path(in rect: CGRect) -> Path {
            var path = Path(roundedRect: CGRect(x: 372, y: 430, width: 280, height: 276), cornerRadius: 130)
            for (angle, side) in [(left, -1.0), (right, 1.0)] {
                let point = hand(angle, side)
                path = path.union(Path(ellipseIn: CGRect(x: point.x - 78, y: point.y - 78, width: 156, height: 156)))
                if finger, side > 0 { path = path.union(Path(roundedRect: CGRect(x: point.x - 30, y: point.y - 180, width: 60, height: 190), cornerRadius: 30)) }
            }
            return fit(path, rect).intersection(Path(rect.insetBy(dx: -rect.width, dy: 0)))
        }
    }
    fileprivate struct Features: Shape {
        let smiles: Bool
        var hasTie = true, hasMouth = true
        func path(in rect: CGRect) -> Path {
            var path = Path()
            for x in [452.0, 572] { path.addEllipse(in: CGRect(x: x - 23, y: 513, width: 46, height: 46)) }
            if hasMouth {
                if smiles {
                    path.move(to: CGPoint(x: 452, y: 594)); path.addLine(to: CGPoint(x: 572, y: 594))
                    path.addQuadCurve(to: CGPoint(x: 512, y: 660), control: CGPoint(x: 572, y: 660)); path.addQuadCurve(to: CGPoint(x: 452, y: 594), control: CGPoint(x: 452, y: 660))
                } else { path.addRoundedRect(in: CGRect(x: 466, y: 606, width: 92, height: 24), cornerSize: .init(width: 12, height: 12)) }
            }
            if hasTie { for side in [-1.0, 1] {
                path.move(to: CGPoint(x: 512, y: 797)); path.addLine(to: CGPoint(x: 512 + side * 68, y: 744)); path.addLine(to: CGPoint(x: 512 + side * 68, y: 850)); path.closeSubpath()
            } }
            return fit(path, rect)
        }
    }
    private struct Hat: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path(roundedRect: CGRect(x: 318, y: 420, width: 388, height: 72), cornerRadius: 36)
            path.move(to: CGPoint(x: 388, y: 440)); path.addQuadCurve(to: CGPoint(x: 512, y: 244), control: CGPoint(x: 388, y: 244)); path.addQuadCurve(to: CGPoint(x: 636, y: 440), control: CGPoint(x: 636, y: 244)); path.closeSubpath()
            return fit(path, rect)
        }
    }
    /// A raised knee to tap for a leg bye.
    private struct Knee: Shape { func path(in rect: CGRect) -> Path { fit(Path(roundedRect: CGRect(x: 1010, y: 890, width: 200, height: 400), cornerRadius: 90), rect).intersection(Path(rect.insetBy(dx: -rect.width, dy: 0))) } }
    private struct Band: Shape { func path(in rect: CGRect) -> Path { fit(Path(CGRect(x: 386, y: 366, width: 252, height: 56)), rect) } }
}

/// Whoever runs a match in that sport: cricket's umpire, football's referee or Formula 1's marshal, on their own backdrop.
package struct Official: View {
    let sport: Sport
    var height: CGFloat = 60
    /// Only the umpire gives signals.
    var signal = Signal.ready
    package init(_ sport: Sport, height: CGFloat = 60, signal: Signal = .ready) { self.sport = sport; self.height = height; self.signal = signal }
    package var body: some View {
        Group {
            switch sport {
            case .cricket: Umpire(signal: signal, height: height)
            case .football: Referee(height: height)
            case .formula1: Marshal(height: height)
            }
        }
        .padding(.top, height * 0.13).background(backdrop.gradient, in: .rect(cornerRadius: height * 0.2)).clipShape(.rect(cornerRadius: height * 0.2)).accessibilityHidden(true)
    }
    private var backdrop: Color { switch sport { case .cricket: Theme.pink; case .football: Color(hex: "2F9E6A"); case .formula1: Color(hex: "7C4DE0") } }
}

/// Black kit, whistle in the mouth, one arm up for the kick-off. The arm goes up when the view appears.
private struct Referee: View {
    let height: CGFloat
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var isUp = false
    var body: some View {
        let right: Double = isUp || still ? 22 : 166
        ZStack {
            Umpire.Coat(left: 166, right: right).fill(Theme.plum)
            Umpire.Skin(left: 166, right: right, finger: false).fill(Theme.marigold)
            Drawn(.cuff(right)).fill(Theme.cream)
            Drawn(.hair).fill(Theme.plum)
            Umpire.Features(smiles: false, hasTie: false, hasMouth: false).fill(Theme.plum)
            Drawn(.collar).fill(Theme.cream)
            Drawn(.pocket).fill(Theme.pink)
            Drawn(.whistle).fill(Theme.plum)
            Drawn(.pea).fill(Theme.cream)
        }
        .compositingGroup().shadow(color: .black.opacity(0.25), radius: height * 0.02, y: height * 0.01).frame(width: height * 1.5, height: height)
        .onAppear { withAnimation(.spring(duration: 0.6, bounce: 0.4).delay(0.25)) { isUp = true } }
    }
}

/// Orange overalls, a cap and the chequered flag, which waves twice when the view appears.
private struct Marshal: View {
    let height: CGFloat
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var waves = 0
    var body: some View {
        Group { if still { figure(24) } else { figure(24).phaseAnimator([24.0, 2, 36, 6, 24], trigger: waves) { _, arm in figure(arm) } animation: { _ in .easeInOut(duration: 0.28) } } }
            .frame(width: height * 1.5, height: height).onAppear { waves += 1 }
    }
    private func figure(_ arm: Double) -> some View {
        ZStack {
            Drawn(.pole(arm)).fill(Theme.cream)
            Drawn(.flag(arm)).fill(Theme.cream)
            Drawn(.checks(arm)).fill(Theme.plum)
            Umpire.Coat(left: 166, right: arm).fill(Color(hex: "FF6B2C"))
            Drawn(.stripes).fill(Theme.cream)
            Umpire.Skin(left: 166, right: arm, finger: false).fill(Theme.marigold)
            Umpire.Features(smiles: true, hasTie: false).fill(Theme.plum)
            Drawn(.cap).fill(Theme.plum)
        }
        .compositingGroup().shadow(color: .black.opacity(0.25), radius: height * 0.02, y: height * 0.01)
    }
}

/// The parts only one official wears, on the umpire's 1024-point drawing.
private struct Drawn: Shape {
    enum Part { case hair, collar, pocket, whistle, pea, cap, stripes, cuff(Double), pole(Double), flag(Double), checks(Double) }
    var part: Part
    init(_ part: Part) { self.part = part }
    var animatableData: Double {
        get { switch part { case .cuff(let a), .pole(let a), .flag(let a), .checks(let a): a; default: 0 } }
        set { switch part { case .cuff: part = .cuff(newValue); case .pole: part = .pole(newValue); case .flag: part = .flag(newValue); case .checks: part = .checks(newValue); default: break } }
    }
    func path(in rect: CGRect) -> Path { Umpire.fit(drawing, rect).intersection(Path(rect.insetBy(dx: -rect.width, dy: -rect.height).intersection(CGRect(x: rect.minX - rect.width, y: rect.minY - rect.height, width: rect.width * 3, height: rect.height * 2)))) }
    /// Turns a drawing made straight up from the right hand by the arm's angle.
    private func held(_ path: Path, _ arm: Double) -> Path {
        let hand = Umpire.hand(arm, 1)
        return path.applying(CGAffineTransform(translationX: hand.x, y: hand.y).rotated(by: (arm - 24) * .pi / 180))
    }
    private var drawing: Path {
        var path = Path()
        switch part {
        case .hair:
            // A quiff with sideburns, so it cannot be taken for a cap.
            path.move(to: CGPoint(x: 360, y: 560)); path.addLine(to: CGPoint(x: 360, y: 450)); path.addQuadCurve(to: CGPoint(x: 470, y: 344), control: CGPoint(x: 360, y: 360)); path.addQuadCurve(to: CGPoint(x: 640, y: 330), control: CGPoint(x: 570, y: 344))
            path.addQuadCurve(to: CGPoint(x: 664, y: 470), control: CGPoint(x: 680, y: 400)); path.addLine(to: CGPoint(x: 664, y: 560)); path.addLine(to: CGPoint(x: 634, y: 560)); path.addLine(to: CGPoint(x: 634, y: 484))
            path.addQuadCurve(to: CGPoint(x: 440, y: 440), control: CGPoint(x: 520, y: 486)); path.addQuadCurve(to: CGPoint(x: 390, y: 500), control: CGPoint(x: 396, y: 456)); path.addLine(to: CGPoint(x: 390, y: 560)); path.closeSubpath()
        case .collar:
            for side in [-1.0, 1] { path.move(to: CGPoint(x: 512, y: 800)); path.addLine(to: CGPoint(x: 512 + side * 120, y: 700)); path.addLine(to: CGPoint(x: 512 + side * 40, y: 690)); path.addLine(to: CGPoint(x: 512, y: 730)); path.closeSubpath() }
        case .pocket: path = Path(roundedRect: CGRect(x: 586, y: 830, width: 96, height: 120), cornerRadius: 18)
        case .whistle:
            // Blown from the middle of the mouth, out to one side.
            path = Path(roundedRect: CGRect(x: 398, y: 600, width: 142, height: 46), cornerRadius: 12).union(Path(ellipseIn: CGRect(x: 340, y: 600, width: 124, height: 124)))
        case .pea: path = Path(ellipseIn: CGRect(x: 378, y: 638, width: 48, height: 48))
        case .cap:
            path = Path(roundedRect: CGRect(x: 360, y: 322, width: 304, height: 300), cornerRadius: 140).subtracting(Path(CGRect(x: 300, y: 470, width: 424, height: 260))).union(Path(roundedRect: CGRect(x: 360, y: 432, width: 400, height: 52), cornerRadius: 26))
        case .stripes:
            for x in [366.0, 602] { path.addRect(CGRect(x: x, y: 716, width: 56, height: 400)) }
        case .cuff(let arm):
            let a = Umpire.hand(arm, 1, reach: 0.78), b = Umpire.hand(arm, 1, reach: 0.86)
            path.move(to: a); path.addLine(to: b); path = path.strokedPath(.init(lineWidth: 126))
        case .pole(let arm): path = held(Path(roundedRect: CGRect(x: -14, y: -330, width: 28, height: 400), cornerRadius: 14), arm)
        case .flag(let arm): path = held(Path(CGRect(x: -330, y: -330, width: 330, height: 220)), arm)
        case .checks(let arm):
            for row in 0..<4 { for column in 0..<6 where (row + column).isMultiple(of: 2) { path.addRect(CGRect(x: -330 + Double(column) * 55, y: -330 + Double(row) * 55, width: 55, height: 55)) } }
            path = held(path, arm)
        }
        return path
    }
}

/// The app icon's ball in one colour, for the menu bar when nothing is on: a tyre, a cricket ball and a football.
package enum Mark {
    package static let glyph: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            let middle = CGPoint(x: 9, y: 9), radius = 8.0
            func at(_ angle: Double, _ distance: Double) -> CGPoint { CGPoint(x: middle.x + cos(angle * .pi / 180) * distance, y: middle.y + sin(angle * .pi / 180) * distance) }
            func cut(_ width: Double, _ from: CGPoint, _ to: CGPoint, bend: CGPoint? = nil) {
                context.setLineWidth(width); context.move(to: from)
                if let bend { context.addQuadCurve(to: to, control: bend) } else { context.addLine(to: to) }
                context.strokePath()
            }
            context.fillEllipse(in: CGRect(x: 1, y: 1, width: 16, height: 16))
            context.setBlendMode(.clear)
            // The tyre's stripe, the cricket ball's seam and the football's patches.
            context.setLineWidth(1.3); context.addArc(center: middle, radius: 4.9, startAngle: 172 * .pi / 180, endAngle: 268 * .pi / 180, clockwise: false); context.strokePath()
            cut(1.3, at(-30, 2), at(-30, 9))
            context.beginPath(); for k in 0..<5 { let turn = (-90 + Double(k) * 72) * .pi / 180, p = CGPoint(x: 9 + cos(turn) * 1.9, y: 13.6 + sin(turn) * 1.9); if k == 0 { context.move(to: p) } else { context.addLine(to: p) } }; context.closePath(); context.fillPath()
            for start in [-90.0, 30, 150] { let half = at(start, radius * 0.7); cut(1.5, middle, at(start, radius * 1.4), bend: CGPoint(x: half.x + cos((start + 90) * .pi / 180) * 2.2, y: half.y + sin((start + 90) * .pi / 180) * 2.2)) }
            return true
        }
        image.isTemplate = true
        return image
    }()
}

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
    var smiles: Bool { self == .six || self == .four }
    /// How far both arms move, in turn, while the signal is given. Every list ends where it began.
    var moves: [(left: Double, right: Double)] {
        switch self {
        case .ready: [(0, 0)]
        case .four: [(0, 0), (0, -34), (0, 14), (0, -34), (0, 14), (0, 0)]
        case .six: [(0, 0), (20, 20), (0, 0), (20, 20), (0, 0)]
        case .out: [(0, 0), (0, 70), (0, 0), (0, 14), (0, 0)]
        case .wide: [(0, 0), (52, 52), (-8, -8), (0, 0)]
        case .noBall: [(0, 0), (0, 52), (0, -8), (0, 0)]
        case .bye: [(0, 0), (0, -14), (0, 14), (0, -14), (0, 0)]
        case .legBye: [(0, 0), (0, -22), (0, 4), (0, -22), (0, 0)]
        }
    }
}

/// The cricket umpire, giving the signal for the last ball.
package struct Umpire: View {
    let signal: Signal
    /// Changes with each ball, so two fours in a row are both signalled.
    var trigger: Int = 0
    var height: CGFloat = 56
    /// Says hello with a four and then a six. Only where there is no ball to signal.
    var greets = false
    @State private var shown = 0
    @Environment(\.accessibilityReduceMotion) private var still
    package init(signal: Signal, trigger: Int = 0, height: CGFloat = 56, greets: Bool = false) { self.signal = signal; self.trigger = trigger; self.height = height; self.greets = greets }
    /// Where the arms go, in turn.
    private var routine: [(left: Double, right: Double)] {
        if greets && signal == .ready {
            let four = Signal.four.arms, six = Signal.six.arms, rest = Signal.ready.arms
            return [rest, four] + Signal.four.moves.dropFirst().map { (four.left + $0.left, four.right + $0.right) } + [six] + Signal.six.moves.dropFirst().map { (six.left + $0.left, six.right + $0.right) } + [rest]
        }
        return signal.moves.map { (signal.arms.left + $0.left, signal.arms.right + $0.right) }
    }
    package var body: some View {
        let routine = routine
        Group {
            if routine.count > 1 && !still {
                figure(signal.arms).phaseAnimator(routine.indices, trigger: [trigger, shown, signal.hashValue]) { _, step in
                    // The list is shorter when the signal has just changed.
                    figure(routine[min(step, routine.count - 1)])
                } animation: { _ in .easeInOut(duration: 0.24) }
            } else { figure(signal.arms) }
        }
        .onAppear { shown += 1 }
        .animation(still ? nil : .spring(duration: 0.5, bounce: 0.4), value: signal)
        .frame(width: height * 1.5, height: height)
        .accessibilityHidden(true)
    }
    private func figure(_ arms: (left: Double, right: Double)) -> some View {
        ZStack {
            if signal == .legBye { Knee().fill(Theme.plum).transition(.move(edge: .bottom)) }
            Coat(left: arms.left, right: arms.right).fill(Theme.cream)
            Skin(left: arms.left, right: arms.right, finger: signal == .out).fill(Theme.marigold)
            Features(smiles: signal.smiles || greets).fill(Theme.plum)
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

/// Whoever runs a match in that sport: cricket's umpire, football's and basketball's referees or Formula 1's marshal, on their own backdrop.
package struct Official: View {
    let sport: Sport
    var height: CGFloat = 60
    /// Only the umpire gives signals.
    var signal = Signal.ready
    /// Goes up when the pointer arrives, which plays the official's movement again.
    @State private var plays = 0
    package init(_ sport: Sport, height: CGFloat = 60, signal: Signal = .ready) { self.sport = sport; self.height = height; self.signal = signal }
    package var body: some View {
        Group {
            switch sport {
            case .cricket: Umpire(signal: signal, height: height, greets: true)
            case .football: Referee(height: height)
            case .basketball: Starter(height: height)
            case .formula1: Marshal(height: height)
            }
        }
        .id(plays)
        .padding(.top, height * 0.13).background(backdrop.gradient, in: .rect(cornerRadius: height * 0.2)).clipShape(.rect(cornerRadius: height * 0.2)).accessibilityHidden(true)
            .onHover { if $0 { plays += 1 } }
    }
    private var backdrop: Color { switch sport { case .cricket: Theme.pink; case .football: Color(hex: "2F9E6A"); case .basketball: Color(hex: "3B7DD8"); case .formula1: Color(hex: "7C4DE0") } }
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

/// Grey shirt, hair in a bun, and the ball held up for the tip-off. It is tossed when the view appears.
private struct Starter: View {
    let height: CGFloat
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var tosses = 0
    var body: some View {
        Group { if still { figure(0) } else { figure(0).phaseAnimator([0.0, 1, 0, 0.35, 0], trigger: tosses) { _, lift in figure(lift) } animation: { _ in .easeInOut(duration: 0.3) } } }
            .frame(width: height * 1.5, height: height).onAppear { tosses += 1 }
    }
    private func figure(_ lift: Double) -> some View {
        ZStack {
            Drawn(.bun).fill(Theme.plum)
            Umpire.Coat(left: 166, right: 34).fill(Color(hex: "C9C5D8"))
            Drawn(.panel).fill(Theme.plum)
            Umpire.Skin(left: 166, right: 34, finger: false).fill(Theme.marigold)
            Drawn(.fringe).fill(Theme.plum)
            Umpire.Features(smiles: true, hasTie: false).fill(Theme.plum)
            Drawn(.ball(lift)).fill(Color(hex: "F2692B"))
            Drawn(.seams(lift)).fill(Theme.plum)
        }
        .compositingGroup().shadow(color: .black.opacity(0.25), radius: height * 0.02, y: height * 0.01)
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
    enum Part { case hair, collar, pocket, whistle, pea, cap, stripes, bun, fringe, panel, ball(Double), seams(Double), cuff(Double), pole(Double), flag(Double), checks(Double) }
    var part: Part
    init(_ part: Part) { self.part = part }
    var animatableData: Double {
        get { switch part { case .cuff(let a), .ball(let a), .seams(let a), .pole(let a), .flag(let a), .checks(let a): a; default: 0 } }
        set { switch part { case .cuff: part = .cuff(newValue); case .ball: part = .ball(newValue); case .seams: part = .seams(newValue); case .pole: part = .pole(newValue); case .flag: part = .flag(newValue); case .checks: part = .checks(newValue); default: break } }
    }
    func path(in rect: CGRect) -> Path { Umpire.fit(drawing, rect).intersection(Path(rect.insetBy(dx: -rect.width, dy: -rect.height).intersection(CGRect(x: rect.minX - rect.width, y: rect.minY - rect.height, width: rect.width * 3, height: rect.height * 2)))) }
    /// Turns a drawing made straight up from the right hand by the arm's angle.
    private func held(_ path: Path, _ arm: Double) -> Path {
        let hand = Umpire.hand(arm, 1)
        return path.applying(CGAffineTransform(translationX: hand.x, y: hand.y).rotated(by: (arm - 24) * .pi / 180))
    }
    /// The ball, resting on the hand or above it.
    private static func tossed(_ lift: Double) -> CGRect { let hand = Umpire.hand(34, 1); return CGRect(x: hand.x - 108, y: hand.y - 250 - lift * 90, width: 236, height: 236) }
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
        case .bun:
            path = Path(ellipseIn: CGRect(x: 444, y: 250, width: 136, height: 130)).union(Path(roundedRect: CGRect(x: 352, y: 350, width: 320, height: 300), cornerRadius: 150))
        case .fringe:
            // Swept to one side, over the forehead.
            path.move(to: CGPoint(x: 372, y: 530)); path.addQuadCurve(to: CGPoint(x: 512, y: 400), control: CGPoint(x: 372, y: 400)); path.addQuadCurve(to: CGPoint(x: 652, y: 530), control: CGPoint(x: 652, y: 400))
            path.addQuadCurve(to: CGPoint(x: 560, y: 462), control: CGPoint(x: 630, y: 470)); path.addQuadCurve(to: CGPoint(x: 372, y: 530), control: CGPoint(x: 470, y: 505)); path.closeSubpath()
        case .panel: path.move(to: CGPoint(x: 440, y: 704)); path.addLine(to: CGPoint(x: 584, y: 704)); path.addLine(to: CGPoint(x: 512, y: 800)); path.closeSubpath()
        case .ball(let lift): path = Path(ellipseIn: Self.tossed(lift))
        case .seams(let lift):
            let box = Self.tossed(lift), centre = CGPoint(x: box.midX, y: box.midY), r = box.width / 2
            var lines = Path()
            lines.move(to: CGPoint(x: box.minX, y: centre.y)); lines.addLine(to: CGPoint(x: box.maxX, y: centre.y)); lines.move(to: CGPoint(x: centre.x, y: box.minY)); lines.addLine(to: CGPoint(x: centre.x, y: box.maxY))
            for side in [-1.0, 1] { lines.addPath(Path { $0.addArc(center: CGPoint(x: centre.x + side * r * 1.25, y: centre.y), radius: r * 0.8, startAngle: .zero, endAngle: .degrees(360), clockwise: false) }) }
            path = lines.applying(CGAffineTransform(translationX: centre.x, y: centre.y).rotated(by: 0.5 + lift).translatedBy(x: -centre.x, y: -centre.y)).strokedPath(.init(lineWidth: 16)).intersection(Path(ellipseIn: box))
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

/// The app icon in one colour, for the menu bar when nothing is on: a scoreboard with three balls behind it.
package enum Mark {
    package static let glyph: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            for x in [3.5, 9, 14.5] { context.fillEllipse(in: CGRect(x: x - 2.4, y: 1.5, width: 4.8, height: 4.8)) }
            func board(_ grow: Double) { context.addPath(CGPath(roundedRect: CGRect(x: 0.5, y: 5.5, width: 17, height: 11).insetBy(dx: -grow, dy: -grow), cornerWidth: 3 + grow, cornerHeight: 3 + grow, transform: nil)); context.fillPath() }
            context.setBlendMode(.clear); board(1)
            context.setBlendMode(.normal); board(0)
            // The score, two to one, is cut out of the board.
            context.setBlendMode(.clear); context.setLineWidth(1.4); context.setLineCap(.round); context.setLineJoin(.round)
            context.move(to: CGPoint(x: 3.9, y: 9.4)); context.addCurve(to: CGPoint(x: 7.1, y: 9.6), control1: CGPoint(x: 4.1, y: 7.7), control2: CGPoint(x: 7.1, y: 7.7))
            context.addCurve(to: CGPoint(x: 3.9, y: 13.8), control1: CGPoint(x: 7.1, y: 10.9), control2: CGPoint(x: 5, y: 12.4)); context.addLine(to: CGPoint(x: 7.2, y: 13.8))
            context.move(to: CGPoint(x: 12.1, y: 9.3)); context.addLine(to: CGPoint(x: 13.6, y: 8.2)); context.addLine(to: CGPoint(x: 13.6, y: 13.8)); context.strokePath()
            for y in [9.7, 12.5] { context.fillEllipse(in: CGRect(x: 8.95, y: y - 0.75, width: 1.5, height: 1.5)) }
            return true
        }
        image.isTemplate = true
        return image
    }()
}

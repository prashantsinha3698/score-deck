import ScoreDeckCore
import SwiftUI

/// A short drawing of what happened: stumps flying, a catch, a ball in the net.
/// Every frame depends only on the time since it began, so any moment of it can be drawn and checked.
package struct MomentScene: View {
    let moment: Moment
    /// Seconds since it began. For a countdown, zero is ten seconds before the start.
    let time: Double
    package init(_ moment: Moment, time: Double) { self.moment = moment; self.time = time }

    /// By now every scene has settled, so this is also the still picture for Reduce Motion.
    package static let end = 2.4

    package var body: some View {
        Canvas { context, size in
            // Drawn on a 120 by 80 stage with the ground at 70.
            let scale = min(size.width / 120, size.height / 80)
            context.translateBy(x: (size.width - 120 * scale) / 2, y: (size.height - 80 * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            let stage = Stage(context: context, time: time)
            switch moment.kind {
            case .four: stage.four()
            case .six: stage.six()
            case .noBall: stage.noBall()
            case .wicket:
                switch moment.dismissal ?? .other {
                case .bowled: stage.bowled()
                case .caught: stage.caught()
                case .lbw: stage.lbw()
                case .runOut: stage.runOut()
                case .stumped: stage.stumped()
                case .hitWicket: stage.hitWicket()
                case .other: stage.given()
                }
            case .fifty, .hundred: stage.batRaised(stars: moment.kind == .hundred)
            case .goal: stage.goal(keeper: false)
            case .penalty: stage.goal(keeper: true)
            case .corner: stage.corner()
            case .win: stage.trophy()
            case .reminder: stage.bell()
            case .countdown: if time < 10 { stage.countdown() } else { let after = Stage(context: context, time: time - 10); switch moment.sport { case .formula1: after.setOff(); case .basketball: after.tipOff(); default: after.start(football: moment.isFootball) } }
            case .start: if moment.sport == .basketball { stage.tipOff() } else { stage.start(football: moment.isFootball) }
            case .toss: stage.toss()
            case .finish: if moment.sport == .basketball { stage.hoop("") } else { stage.whistle(times: 3) }
            case .quarter: stage.clock(sweep: moment.figure == "HT" ? 0.5 : moment.figure == "Q1" ? 0.25 : 0.75, label: moment.figure)
            case .leadChange: stage.leads(moment.figure)
            case .closeFinish: stage.shotClock(moment.figure)
            case .overtime: stage.clock(sweep: 0.42, label: moment.figure)
            case .bigScorer: stage.hoop(moment.figure)
            case .resume: moment.isFootball ? stage.whistle(times: 1) : stage.start(football: false)
            case .pause:
                switch moment.pause ?? .delay {
                case .rain, .wetGround: stage.rain(falling: moment.pause == .rain)
                case .badLight, .stumps: stage.dusk(stumpsDrawn: moment.pause == .stumps)
                case .drinks: stage.drinks()
                case .lunch, .tea, .dinner: stage.cup()
                case .innings, .halfTime: stage.swap()
                case .delay: stage.clock(sweep: 0.3, label: "")
                }
            case .fiveWickets: stage.fiveWickets()
            case .partnership: stage.partnership(moment.figure)
            case .teamTotal: stage.scoreboard(moment.figure)
            case .review: stage.review(won: moment.succeeded == true)
            case .noGoal: stage.review(won: false)
            case .penaltyGiven: stage.penaltySpot()
            case .penaltyMissed: stage.missed(saved: moment.succeeded == true)
            case .kick: stage.kicks(home: moment.kicks.home, away: moment.kicks.away)
            case .shootOut: stage.kicks(home: [], away: [])
            case .yellow: stage.card(Theme.marigold, red: false)
            case .red: stage.card(Color(hex: "E8283C"), red: true)
            case .substitution: stage.substitution()
            case .addedTime: stage.clock(sweep: 0.12, label: moment.figure)
            case .extraTime: stage.clock(sweep: 0.5, label: moment.figure)
            case .injury: stage.injury()
            case .lightsOut: stage.lights(green: moment.succeeded == true)
            case .newLeader: stage.overtake()
            case .position: stage.place(moment.figure, up: moment.succeeded == true)
            case .pole: stage.stopwatch()
            case .lastLaps: stage.laps(moment.figure)
            case .chequered: stage.podium()
            case .titleRace: stage.trophy()
            }
        }
        .accessibilityHidden(true)
    }
}

private struct Stage {
    let context: GraphicsContext
    let time: Double
    private let ground = 70.0, wood = Color(hex: "E3B36B"), white = Theme.cream

    // MARK: Timing

    /// 0 before `from`, 1 after `to`.
    private func run(_ from: Double, _ to: Double) -> Double { min(1, max(0, (time - from) / (to - from))) }
    private func easeOut(_ x: Double) -> Double { 1 - (1 - x) * (1 - x) }
    private func mix(_ a: Double, _ b: Double, _ x: Double) -> Double { a + (b - a) * x }
    /// A shake that starts at `from` and dies away.
    private func wobble(_ from: Double, speed: Double = 22) -> Double { time < from ? 0 : sin((time - from) * speed) * exp(-(time - from) * 4.5) }
    /// Where something thrown from `start` gets to. Angles are in degrees, upwards from the right.
    private func thrown(_ start: CGPoint, speed: Double, angle: Double, since: Double, gravity: Double = 190, floor: Double = 68) -> CGPoint {
        let t = max(0, time - since), turn = angle * .pi / 180
        let landing = (speed * sin(turn) + sqrt(max(0, pow(speed * sin(turn), 2) + 2 * gravity * (floor - start.y)))) / gravity
        let flight = min(t, landing)
        return CGPoint(x: start.x + cos(turn) * speed * flight, y: start.y - sin(turn) * speed * flight + gravity * flight * flight / 2)
    }

    // MARK: Props

    private func turf(_ colour: Color = Theme.field) {
        context.fill(Path(roundedRect: CGRect(x: 4, y: ground, width: 112, height: 3), cornerRadius: 1.5), with: .color(colour))
    }
    private func ball(_ at: CGPoint, radius: Double = 4.5) {
        context.fill(Path(ellipseIn: CGRect(x: at.x - radius, y: at.y - radius, width: radius * 2, height: radius * 2)), with: .color(Theme.pink))
        var seam = Path(); seam.addArc(center: CGPoint(x: at.x - radius * 1.1, y: at.y), radius: radius * 1.2, startAngle: .degrees(-42), endAngle: .degrees(42), clockwise: false)
        context.stroke(seam, with: .color(white.opacity(0.9)), lineWidth: radius * 0.22)
    }
    private func football(_ at: CGPoint, turn: Double, radius: Double = 6) {
        var context = context
        context.translateBy(x: at.x, y: at.y); context.rotate(by: .radians(turn))
        let circle = Path(ellipseIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2))
        context.fill(circle, with: .color(.white))
        context.clip(to: circle)
        func patch(_ centre: CGPoint, _ size: Double) -> Path {
            Path { path in path.addLines((0..<5).map { let a = Double($0) * 2 * .pi / 5 - .pi / 2; return CGPoint(x: centre.x + cos(a) * size, y: centre.y + sin(a) * size) }); path.closeSubpath() }
        }
        context.fill(patch(.zero, radius * 0.42), with: .color(Theme.plum))
        for index in 0..<5 { let a = Double(index) * 2 * .pi / 5 - .pi / 2; context.fill(patch(CGPoint(x: cos(a) * radius * 1.02, y: sin(a) * radius * 1.02), radius * 0.36), with: .color(Theme.plum)) }
    }
    /// Fading dots behind a moving ball.
    private func trail(from: Double, to: Double, _ place: (Double) -> CGPoint) {
        for step in 1...7 {
            let x = run(from, to) - Double(step) * 0.05
            guard x > 0, run(from, to) < 1 else { continue }
            let at = place(x), size = 3 - Double(step) * 0.3
            context.fill(Path(ellipseIn: CGRect(x: at.x - size, y: at.y - size, width: size * 2, height: size * 2)), with: .color(Theme.pink.opacity(0.4 - Double(step) * 0.05)))
        }
    }
    private func stick(foot: CGPoint, length: Double, degrees: Double, width: Double = 3.6, colour: Color) {
        var context = context
        context.translateBy(x: foot.x, y: foot.y); context.rotate(by: .degrees(degrees))
        context.fill(Path(roundedRect: CGRect(x: -width / 2, y: -length, width: width, height: length), cornerRadius: width / 2), with: .color(colour))
    }
    /// Three stumps around `x`. From `hit` they are knocked away, and `lean` says how hard.
    private func stumps(_ x: Double, hit: Double?, lean: Double = 1) {
        let since = hit.map { max(0, time - $0) } ?? 0, fall = easeOut(min(1, since / 0.55))
        for (index, tilt) in [(-1.0, -24.0), (0, 52), (1, 30)] {
            let foot = CGPoint(x: x + index * 8 + fall * lean * (index == 0 ? 15 : index * 4), y: ground - (index == 0 ? sin(min(1, since / 0.7) * .pi) * 20 * lean : 0))
            stick(foot: foot, length: 36, degrees: tilt * fall * lean, colour: white)
        }
        for side in [-1.0, 1] {
            let start = CGPoint(x: x + side * 4, y: ground - 38)
            let at = hit == nil || time < hit! ? start : thrown(start, speed: 62 + side * 10, angle: 78 - side * 24, since: hit!)
            stick(foot: CGPoint(x: at.x - 4, y: at.y), length: 8, degrees: 90 + (since > 0 ? min(since, 0.9) * 620 * side : 0), width: 2.6, colour: Theme.marigold)
        }
    }
    private func flash(_ at: CGPoint, from: Double, colour: Color = Theme.marigold) {
        let x = run(from, from + 0.35); guard x > 0, x < 1 else { return }
        for ray in 0..<8 {
            let a = Double(ray) * .pi / 4, near = 5 + x * 9, far = near + 6 * (1 - x)
            var line = Path(); line.move(to: CGPoint(x: at.x + cos(a) * near, y: at.y + sin(a) * near)); line.addLine(to: CGPoint(x: at.x + cos(a) * far, y: at.y + sin(a) * far))
            context.stroke(line, with: .color(colour.opacity(1 - x)), style: .init(lineWidth: 2, lineCap: .round))
        }
    }
    /// A bat held by its handle at `hand`. At 0 degrees the blade points straight up.
    private func bat(hand: CGPoint, degrees: Double, size: Double = 1) {
        var context = context
        context.translateBy(x: hand.x, y: hand.y); context.rotate(by: .degrees(degrees)); context.scaleBy(x: size, y: size)
        context.fill(Path(roundedRect: CGRect(x: -1.8, y: -16, width: 3.6, height: 20), cornerRadius: 1.8), with: .color(Theme.pink))
        context.fill(Path(roundedRect: CGRect(x: -5, y: -50, width: 10, height: 36), cornerRadii: .init(topLeading: 3, bottomLeading: 5, bottomTrailing: 5, topTrailing: 3)), with: .color(wood))
        context.fill(Path(CGRect(x: -0.7, y: -46, width: 1.4, height: 28)), with: .color(.white.opacity(0.35)))
    }
    private func glove(_ at: CGPoint, mirrored: Bool, degrees: Double = 0) {
        var context = context
        context.translateBy(x: at.x, y: at.y); context.rotate(by: .degrees(degrees)); context.scaleBy(x: mirrored ? -1 : 1, y: 1)
        // A cupped hand seen from the side: the palm and a thumb.
        let hand = Path { path in
            path.move(to: CGPoint(x: -14, y: -9)); path.addQuadCurve(to: CGPoint(x: 0, y: 9), control: CGPoint(x: -15, y: 8))
            path.addLine(to: CGPoint(x: 0, y: 3)); path.addQuadCurve(to: CGPoint(x: -8, y: -9), control: CGPoint(x: -8, y: 3)); path.closeSubpath()
        }
        context.fill(hand, with: .color(Theme.marigold)); context.stroke(hand, with: .color(Theme.marigold), style: .init(lineWidth: 3, lineJoin: .round))
    }

    // MARK: Cricket

    func bowled() {
        turf()
        let hit = 0.5, x = run(0, hit)
        stumps(72, hit: hit)
        // Pitches short of the stumps, then skids on.
        func place(_ x: Double) -> CGPoint { x < 0.6 ? CGPoint(x: mix(4, 46, x / 0.6), y: mix(22, 64, pow(x / 0.6, 1.7))) : CGPoint(x: mix(46, 66, (x - 0.6) / 0.4), y: mix(64, 50, (x - 0.6) / 0.4)) }
        trail(from: 0, to: hit, place)
        ball(time < hit ? place(x) : thrown(CGPoint(x: 66, y: 50), speed: 34, angle: 118, since: hit, floor: 65))
        flash(CGPoint(x: 68, y: 48), from: hit)
    }
    func caught() {
        let land = 0.95, x = run(0, land), dip = time < land ? 0 : sin(min(1, (time - land) / 0.45) * .pi) * 6
        let rise = easeOut(run(land + 0.4, land + 0.9)) * 14, hands = CGPoint(x: 76, y: 52 + dip - rise)
        func place(_ x: Double) -> CGPoint { CGPoint(x: mix(4, 76, x), y: mix(60, 48, x) - sin(x * .pi) * 44) }
        trail(from: 0, to: land, place)
        ball(time < land ? place(x) : CGPoint(x: hands.x, y: hands.y - 4))
        let open = mix(5, 0, run(land - 0.15, land))
        glove(CGPoint(x: hands.x - open, y: hands.y), mirrored: false); glove(CGPoint(x: hands.x + open, y: hands.y), mirrored: true)
        for side in [-1.0, 1] { stick(foot: CGPoint(x: hands.x + side * 15, y: ground), length: max(0, ground - hands.y - 6), degrees: -side * 16, width: 8, colour: white) }
        turf(); flash(CGPoint(x: hands.x, y: hands.y - 6), from: land)
    }
    func lbw() {
        turf()
        let hit = 0.5
        stumps(94, hit: nil)
        let push = wobble(hit) * 2
        // The pad, in front of the stumps.
        let pad = CGRect(x: 58 + push, y: 30, width: 16, height: 40)
        context.fill(Path(roundedRect: pad, cornerRadii: .init(topLeading: 8, bottomLeading: 3, bottomTrailing: 3, topTrailing: 8)), with: .color(.white))
        for row in 0..<4 { context.fill(Path(CGRect(x: pad.minX + 2, y: pad.minY + 9 + Double(row) * 8, width: 12, height: 1.4)), with: .color(Theme.plum.opacity(0.35))) }
        context.fill(Path(roundedRect: CGRect(x: 52 + push, y: 64, width: 22, height: 7), cornerRadius: 3.5), with: .color(.white))
        func place(_ x: Double) -> CGPoint { CGPoint(x: mix(4, 53, x), y: mix(30, 52, pow(x, 1.4))) }
        trail(from: 0, to: hit, place)
        ball(time < hit ? place(run(0, hit)) : thrown(CGPoint(x: 53, y: 52), speed: 20, angle: 150, since: hit, floor: 65))
        flash(CGPoint(x: 56, y: 52), from: hit)
        // Where it was going.
        var path = Path(); path.move(to: CGPoint(x: 56, y: 52)); path.addLine(to: CGPoint(x: mix(56, 94, run(0.95, 1.4)), y: mix(52, 54, run(0.95, 1.4))))
        if time > 0.95 { context.stroke(path, with: .color(Theme.pink), style: .init(lineWidth: 2.4, lineCap: .round, dash: [0.1, 5])) }
        flash(CGPoint(x: 94, y: 54), from: 1.4, colour: Theme.pink)
    }
    func runOut() {
        turf()
        // The crease, and a bat that does not reach it.
        context.fill(Path(CGRect(x: 64, y: 69, width: 2.4, height: 5)), with: .color(.white))
        let hit = 0.6
        stumps(88, hit: hit, lean: 0.8)
        bat(hand: CGPoint(x: mix(-34, 2, easeOut(run(0, 0.9))), y: 60), degrees: 98)
        func place(_ x: Double) -> CGPoint { CGPoint(x: mix(118, 92, x), y: mix(4, 44, x)) }
        trail(from: 0.1, to: hit, place)
        ball(time < hit ? place(run(0.1, hit)) : thrown(CGPoint(x: 90, y: 44), speed: 30, angle: 60, since: hit, floor: 65))
        flash(CGPoint(x: 90, y: 42), from: hit)
    }
    func stumped() {
        turf()
        context.fill(Path(CGRect(x: 42, y: 69, width: 2.4, height: 5)), with: .color(.white))
        let hit = 0.7
        stumps(66, hit: hit, lean: 0.55)
        func place(_ x: Double) -> CGPoint { CGPoint(x: mix(2, 100, x), y: mix(44, 36, x) + sin(x * .pi) * 10) }
        trail(from: 0, to: 0.42, place)
        // The keeper takes it behind the stumps and whips it back.
        let back = easeOut(run(0.5, hit)) - easeOut(run(hit, hit + 0.5)) * 0.5, hands = CGPoint(x: mix(102, 74, back), y: 36)
        ball(time < 0.42 ? place(run(0, 0.42)) : CGPoint(x: hands.x - 1, y: hands.y - 2))
        glove(hands, mirrored: false, degrees: -70); glove(CGPoint(x: hands.x + 1, y: hands.y + 3), mirrored: true, degrees: -70)
        flash(CGPoint(x: 70, y: 34), from: hit)
    }
    /// The batter's own bat comes back into the stumps.
    func hitWicket() {
        turf()
        let hit = 0.6, swing = run(0.1, hit)
        stumps(86, hit: hit, lean: 0.7)
        bat(hand: CGPoint(x: 36, y: 50), degrees: mix(-20, 88, swing * swing) - easeOut(run(hit, hit + 0.5)) * 14)
        flash(CGPoint(x: 82, y: 46), from: hit)
    }
    /// An umpire's raised finger, for the rare ways of being out that have no drawing of their own.
    func given() {
        let up = easeOut(run(0.1, 0.6)), y = mix(74, 0, up) + wobble(0.6, speed: 16) * 3, skin = Color(hex: "C98A5E")
        context.fill(Path(roundedRect: CGRect(x: 49, y: 50 + y, width: 22, height: 60), cornerRadius: 5), with: .color(white))
        context.fill(Path(roundedRect: CGRect(x: 47, y: 48 + y, width: 26, height: 7), cornerRadius: 3), with: .color(Theme.sky))
        context.fill(Path(roundedRect: CGRect(x: 49, y: 28 + y, width: 22, height: 21), cornerRadius: 7), with: .color(skin))
        context.fill(Path(roundedRect: CGRect(x: 50, y: 8 + y, width: 7, height: 28), cornerRadius: 3.5), with: .color(skin))
        for finger in 0..<3 { context.fill(Path(roundedRect: CGRect(x: 58 + Double(finger) * 4.4, y: 29 + y, width: 1, height: 9), cornerRadius: 0.5), with: .color(.black.opacity(0.3))) }
        flash(CGPoint(x: 53.5, y: 8), from: 0.55, colour: Theme.pink)
    }
    func four() {
        turf()
        let reach = 0.85, x = easeOut(run(0.05, reach))
        // The rope gives when the ball reaches it.
        let push = wobble(reach - 0.1, speed: 26) * 5
        for index in 0..<4 {
            let cushion = CGRect(x: 96 + push, y: 66 - Double(index) * 7, width: 11, height: 6.4)
            context.fill(Path(roundedRect: cushion, cornerRadius: 2.4), with: .color(index % 2 == 0 ? Theme.marigold : white))
        }
        for line in 0..<3 where time > 0.1 && time < reach + 0.2 {
            let y = 56 + Double(line) * 5, end = mix(8, 86, x) - 12
            var streak = Path(); streak.move(to: CGPoint(x: max(4, end - 22 + Double(line) * 5), y: y)); streak.addLine(to: CGPoint(x: max(4, end), y: y))
            context.stroke(streak, with: .color(.white.opacity(0.5 * (1 - run(reach - 0.2, reach + 0.2)))), style: .init(lineWidth: 1.8, lineCap: .round))
        }
        ball(CGPoint(x: mix(8, 90, x) - max(0, run(reach, reach + 0.5)) * 5, y: 64 - abs(sin(x * .pi * 3)) * (1 - x) * 9), radius: 5.5)
    }
    func six() {
        // The stand it clears.
        for row in 0..<3 { context.fill(Path(roundedRect: CGRect(x: 74 + Double(row) * 12, y: 58 - Double(row) * 11, width: 46 - Double(row) * 12, height: 12 + Double(row) * 11), cornerRadius: 2), with: .color(Theme.six.opacity(0.55 + Double(row) * 0.2))) }
        turf()
        let hit = 0.22
        bat(hand: CGPoint(x: 15, y: 52), degrees: mix(190, 40, easeOut(run(0.02, 0.5))), size: 0.72)
        func place(_ x: Double) -> CGPoint { CGPoint(x: mix(30, 118, x), y: mix(58, 18, x) - sin(x * .pi) * 34) }
        trail(from: hit, to: 1.25, place)
        if time < 1.25 { ball(place(run(hit, 1.25)), radius: mix(5, 3, run(hit, 1.25))) }
        flash(CGPoint(x: 30, y: 58), from: hit)
        // The crowd jumps once it lands.
        for index in 0..<7 {
            let jump = abs(sin(max(0, time - 1.15) * 9 + Double(index))) * (time > 1.15 ? 1 - run(1.9, 2.4) : 0) * 5
            let row = Double(index % 3), at = CGPoint(x: 82 + Double(index) * 5.4, y: 54 - row * 11 - jump)
            guard at.x < 118, at.x > 74 + row * 12 else { continue }
            context.fill(Path(ellipseIn: CGRect(x: at.x - 2, y: at.y - 2, width: 4, height: 4)), with: .color([Theme.marigold, white, Theme.pink][index % 3]))
        }
    }
    func noBall() {
        turf()
        // A boot landing over the line.
        context.fill(Path(CGRect(x: 60, y: 64, width: 3, height: 10)), with: .color(.white))
        let land = easeOut(run(0, 0.4)), at = CGPoint(x: mix(10, 66, land), y: mix(26, 56, land * land))
        var boot = context
        boot.translateBy(x: at.x, y: at.y); boot.rotate(by: .degrees(mix(-28, 0, land)))
        boot.fill(Path { path in
            path.move(to: CGPoint(x: -14, y: -16)); path.addLine(to: CGPoint(x: -2, y: -16)); path.addLine(to: CGPoint(x: 1, y: -3))
            path.addQuadCurve(to: CGPoint(x: 20, y: 8), control: CGPoint(x: 19, y: 0)); path.addLine(to: CGPoint(x: -14, y: 8)); path.closeSubpath()
        }, with: .color(white))
        boot.fill(Path(roundedRect: CGRect(x: -15, y: 8, width: 36, height: 4), cornerRadius: 2), with: .color(Theme.pink))
        if time > 0.4 { context.fill(Path(CGRect(x: 60, y: 64, width: 3, height: 10)), with: .color(Theme.pink.opacity(0.5 + 0.5 * cos((time - 0.4) * 12) * (1 - run(1, 2))))) }
        flash(CGPoint(x: 62, y: 66), from: 0.4, colour: Theme.pink)
    }
    func batRaised(stars: Bool) {
        turf()
        let up = easeOut(run(0.1, 0.7)), sway = time > 0.7 ? sin((time - 0.7) * 5) * 5 * (1 - run(1.6, 2.4)) : 0
        // Helmet in the other hand.
        let helmet = CGPoint(x: 38, y: mix(60, 30, up))
        stick(foot: CGPoint(x: 52, y: 70), length: hypot(12, 70 - helmet.y - 4), degrees: -atan2(12, 70 - helmet.y - 4) * 180 / .pi, width: 7, colour: white)
        context.fill(Path { $0.addArc(center: helmet, radius: 11, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false); $0.closeSubpath() }, with: .color(Theme.sky))
        context.fill(Path(roundedRect: CGRect(x: helmet.x - 16, y: helmet.y - 2, width: 20, height: 3.4), cornerRadius: 1.7), with: .color(Theme.sky))
        let hand = CGPoint(x: 78, y: mix(64, 46, up))
        stick(foot: CGPoint(x: 66, y: 70), length: hypot(12, 70 - hand.y), degrees: atan2(12, 70 - hand.y) * 180 / .pi, width: 7, colour: white)
        bat(hand: hand, degrees: mix(150, 14, up) + sway, size: 0.86)
        guard stars else { return }
        for index in 0..<5 {
            let x = run(0.6 + Double(index) * 0.12, 1.0 + Double(index) * 0.12), a = Double(index) * 0.75 - 2.9
            star(CGPoint(x: 60 + cos(a) * 46, y: 42 + sin(a) * 34), size: 5 * easeOut(x), turn: time * 1.5)
        }
    }
    private func star(_ at: CGPoint, size: Double, turn: Double, colour: Color = Theme.marigold) {
        guard size > 0 else { return }
        let points = (0..<10).map { index in let a = Double(index) * .pi / 5 + turn, r = index % 2 == 0 ? size : size * 0.45; return CGPoint(x: at.x + cos(a) * r, y: at.y + sin(a) * r) }
        context.fill(Path { $0.addLines(points); $0.closeSubpath() }, with: .color(colour))
    }

    // MARK: Football

    func goal(keeper: Bool) {
        turf()
        let hit = 0.6, centre = CGPoint(x: 84, y: 34), left = 40.0, right = 114.0, top = 16.0
        // The net stretches around the ball.
        let bulge = time < hit ? 0 : 9 * exp(-(time - hit) * 1.6) + wobble(hit, speed: 18) * 4
        func net(_ x: Double, _ y: Double) -> CGPoint {
            let near = exp(-(pow(x - centre.x, 2) + pow(y - centre.y, 2)) / 260)
            return CGPoint(x: x + (x - centre.x) * near * bulge * 0.05, y: y - near * bulge * 0.8)
        }
        var mesh = Path()
        for x in stride(from: left, through: right, by: 7.4) { mesh.addLines(stride(from: top, through: ground, by: 3).map { net(x, $0) }) }
        for y in stride(from: top, through: ground, by: 7.4) { mesh.addLines(stride(from: left, through: right, by: 3).map { net($0, y) }) }
        context.stroke(mesh, with: .color(.white.opacity(0.42)), lineWidth: 0.8)
        var frame = Path(); frame.move(to: CGPoint(x: left, y: ground)); frame.addLine(to: CGPoint(x: left, y: top)); frame.addLine(to: CGPoint(x: right, y: top)); frame.addLine(to: CGPoint(x: right, y: ground))
        context.stroke(frame, with: .color(.white), style: .init(lineWidth: 3.4, lineCap: .round, lineJoin: .round))
        if keeper {
            // Dives the wrong way.
            let dive = easeOut(run(0.3, 0.85))
            var body = context
            body.translateBy(x: mix(76, 58, dive), y: mix(54, 60, dive)); body.rotate(by: .degrees(-76 * dive))
            body.fill(Path(roundedRect: CGRect(x: -5, y: -10, width: 10, height: 26), cornerRadius: 5), with: .color(Theme.marigold))
            body.fill(Path(ellipseIn: CGRect(x: -4.5, y: -20, width: 9, height: 9)), with: .color(white))
            for side in [-1.0, 1] { body.fill(Path(roundedRect: CGRect(x: side * 6 - 2, y: -24, width: 4, height: 18), cornerRadius: 2), with: .color(Theme.marigold)) }
        }
        let x = run(0.05, hit), drop = easeOut(0) + pow(run(hit + 0.35, hit + 0.9), 2)
        let at = time < hit ? CGPoint(x: mix(8, centre.x, x), y: mix(64, centre.y, x) - sin(x * .pi) * 12) : CGPoint(x: centre.x, y: mix(centre.y, 63, drop))
        football(at, turn: time < hit ? x * 9 : 9, radius: mix(8.5, 6, x))
        flash(centre, from: hit)
    }
    // MARK: Basketball

    private func basketball(_ at: CGPoint, turn: Double, radius: Double = 8) {
        var context = context
        context.translateBy(x: at.x, y: at.y); context.rotate(by: .radians(turn))
        let circle = Path(ellipseIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2))
        context.fill(circle, with: .color(Color(hex: "F2692B")))
        context.clip(to: circle)
        var seams = Path()
        seams.move(to: CGPoint(x: -radius, y: 0)); seams.addLine(to: CGPoint(x: radius, y: 0)); seams.move(to: CGPoint(x: 0, y: -radius)); seams.addLine(to: CGPoint(x: 0, y: radius))
        for side in [-1.0, 1] { seams.addEllipse(in: CGRect(x: side * radius * 1.25 - radius * 0.8, y: -radius * 0.8, width: radius * 1.6, height: radius * 1.6)) }
        context.stroke(seams, with: .color(Theme.plum), lineWidth: radius * 0.14)
    }
    private static let wood = Color(hex: "C98B4B")

    /// The ball goes up between two hands, and one gets there first.
    func tipOff() {
        turf(Self.wood)
        let tap = 0.75, up = easeOut(run(0, tap)), away = easeOut(run(tap, 1.7))
        for side in [-1.0, 1] {
            let reach = easeOut(run(0.25, tap + (side < 0 ? 0 : 0.08))) * (side < 0 ? 1 : 0.84), down = run(1.2, 2) * 14
            let foot = CGPoint(x: 60 + side * 30, y: ground), hand = CGPoint(x: 60 + side * mix(22, 9, reach), y: mix(58, 27, reach) + down)
            let length = hypot(hand.x - foot.x, foot.y - hand.y)
            stick(foot: foot, length: length, degrees: atan2(hand.x - foot.x, foot.y - hand.y) * 180 / .pi, width: 8, colour: side < 0 ? Theme.six : Theme.field)
            context.fill(Path(ellipseIn: CGRect(x: hand.x - 5.5, y: hand.y - 5.5, width: 11, height: 11)), with: .color(Theme.marigold))
        }
        basketball(CGPoint(x: mix(60, 104, away), y: time < tap ? mix(60, 16, up) : mix(16, 58, away * away)), turn: time * 3, radius: 8.5)
        flash(CGPoint(x: 56, y: 22), from: tap)
    }
    /// In off nothing: the net flicks up and the backboard lights.
    func hoop(_ label: String) {
        turf(Self.wood)
        let drop = 0.85, rim = CGPoint(x: 78, y: 36), x = run(0, drop), through = run(drop, drop + 0.5)
        context.fill(Path(roundedRect: CGRect(x: 103, y: 22, width: 4, height: 48), cornerRadius: 2), with: .color(white.opacity(0.5)))
        let board = Path(roundedRect: CGRect(x: 96, y: 6, width: 5, height: 36), cornerRadius: 2)
        context.fill(board, with: .color(time > drop ? Theme.pink : white))
        if time > drop { context.stroke(board, with: .color(Theme.pink.opacity(0.5 * (1 - run(drop, drop + 1)))), lineWidth: 5) }
        func at(_ x: Double) -> CGPoint { CGPoint(x: mix(6, rim.x, x), y: mix(62, rim.y, x) - sin(x * .pi * 0.94) * 40) }
        for step in 1...6 where x > 0 && x < 1 { let dot = at(max(0, x - Double(step) * 0.06)), size = 2.8 - Double(step) * 0.3; context.fill(Path(ellipseIn: CGRect(x: dot.x - size, y: dot.y - size, width: size * 2, height: size * 2)), with: .color(Theme.hoop.opacity(0.45 - Double(step) * 0.06))) }
        line([CGPoint(x: rim.x - 13, y: rim.y), CGPoint(x: 96, y: rim.y)], Color(hex: "F2692B"), width: 3)
        basketball(x < 1 ? at(x) : CGPoint(x: rim.x - through * 2, y: mix(rim.y, 61, through * through) - abs(wobble(drop + 0.5, speed: 9)) * 10), turn: time * 4, radius: 8)
        // The net hangs in front of the ball.
        let flick = time < drop ? 0 : wobble(drop + 0.12, speed: 16) * 5, swell = sin(run(drop, drop + 0.4) * .pi) * 3
        for index in 0...4 {
            let top = rim.x - 12 + Double(index) * 6, low = rim.x - 7 + Double(index) * 3.5 + flick
            line([CGPoint(x: top, y: rim.y + 1), CGPoint(x: (top + low) / 2 + (Double(index) - 2) * swell * 0.5, y: rim.y + 9), CGPoint(x: low, y: rim.y + 18 - abs(flick) * 0.8)], .white.opacity(0.75), width: 1.1)
        }
        for row in 1...2 { let y = rim.y + Double(row) * 6, half = 11 - Double(row) * 1.8 + swell * 0.5; line([CGPoint(x: rim.x - half + flick * 0.3, y: y), CGPoint(x: rim.x + half + flick * 0.3, y: y)], .white.opacity(0.55), width: 1) }
        if !label.isEmpty { words(label, at: CGPoint(x: 34, y: 28), size: 34, colour: .white, scale: max(0.01, easeOut(run(drop, drop + 0.3)) + wobble(drop + 0.2, speed: 14) * 0.2)) }
    }
    /// Two columns of points, and the shorter one grows past the other.
    func leads(_ label: String) {
        turf(Self.wood)
        let grow = easeOut(run(0.35, 1)), bounce = wobble(1, speed: 14) * 3
        for (x, height, colour) in [(34.0, 38.0, Theme.six), (66, mix(30, 52, grow) + bounce, Theme.hoop)] {
            context.fill(Path(roundedRect: CGRect(x: x, y: ground - height, width: 22, height: height), cornerRadii: .init(topLeading: 5, topTrailing: 5)), with: .color(colour))
            for row in 1..<Int(height / 8) { context.fill(Path(CGRect(x: x + 4, y: ground - Double(row) * 8, width: 14, height: 1.2)), with: .color(.white.opacity(0.25))) }
        }
        basketball(CGPoint(x: 77, y: ground - mix(30, 52, grow) - bounce - 9 - sin(run(0.35, 1) * .pi) * 8), turn: grow * 5, radius: 7.5)
        if time > 0.8 { words(label, at: CGPoint(x: 103, y: 28), size: 17, colour: Theme.marigold, scale: max(0.01, easeOut(run(0.8, 1.1)))) }
        flash(CGPoint(x: 77, y: 12), from: 1)
    }
    /// The lit clock above the basket, with the seconds running out.
    func shotClock(_ label: String) {
        let pulse = 0.5 + 0.5 * cos(time * 7), box = CGRect(x: 18, y: 14, width: 84, height: 50)
        context.fill(Path(roundedRect: box.insetBy(dx: -4, dy: -4), cornerRadius: 12), with: .color(Theme.pink.opacity(0.15 + 0.3 * pulse)))
        context.fill(Path(roundedRect: box, cornerRadius: 9), with: .color(Color(hex: "160B22")))
        context.stroke(Path(roundedRect: box, cornerRadius: 9), with: .color(Theme.pink), lineWidth: 2.4)
        words(label, at: CGPoint(x: 60, y: 39), size: label.count > 4 ? 26 : 31, colour: Color(hex: "FF5A5A"), scale: 1 + 0.06 * exp(-time.truncatingRemainder(dividingBy: 1) * 8))
        for (index, side) in [(0, -1.0), (1, 1.0)] { context.fill(Path(ellipseIn: CGRect(x: 60 + side * 50 - 3, y: 36, width: 6, height: 6)), with: .color(Theme.marigold.opacity(index == 0 ? pulse : 1 - pulse))) }
    }

    func corner() {
        turf()
        var arc = Path(); arc.addArc(center: CGPoint(x: 30, y: ground), radius: 26, startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: false)
        context.stroke(arc, with: .color(.white.opacity(0.7)), lineWidth: 2)
        stick(foot: CGPoint(x: 30, y: ground), length: 58, degrees: wobble(0.1, speed: 12) * 5, width: 3, colour: white)
        // The flag ripples.
        let points = (0...10).map { Double($0) / 10 }
        func wave(_ x: Double) -> Double { sin(x * 5 - time * 9) * 3 * x }
        var flag = Path()
        flag.addLines(points.map { CGPoint(x: 31 + $0 * 30, y: 13 + $0 * 4 + wave($0)) } + points.reversed().map { CGPoint(x: 31 + $0 * 30, y: 33 - $0 * 4 + wave($0)) }); flag.closeSubpath()
        context.fill(flag, with: .color(Theme.pink))
        let x = easeOut(run(0.5, 1.3))
        football(CGPoint(x: mix(52, 118, x), y: mix(63, 14, x) - sin(x * .pi) * 10), turn: x * 8, radius: mix(6.5, 4.5, x))
    }
    func trophy() {
        turf()
        let up = easeOut(run(0.05, 0.6)), base = mix(96, 66, up), shine = wobble(0.6, speed: 10) * 4
        var cup = context
        cup.translateBy(x: 60, y: base); cup.rotate(by: .degrees(shine))
        cup.stroke(Path(ellipseIn: CGRect(x: -27, y: -46, width: 54, height: 22)), with: .color(Theme.marigold), lineWidth: 3.6)
        cup.fill(Path { path in
            path.move(to: CGPoint(x: -18, y: -50)); path.addLine(to: CGPoint(x: 18, y: -50)); path.addQuadCurve(to: CGPoint(x: 3, y: -16), control: CGPoint(x: 17, y: -20))
            path.addLine(to: CGPoint(x: 3, y: -6)); path.addLine(to: CGPoint(x: -3, y: -6)); path.addLine(to: CGPoint(x: -3, y: -16)); path.addQuadCurve(to: CGPoint(x: -18, y: -50), control: CGPoint(x: -17, y: -20))
        }, with: .color(Theme.marigold))
        cup.fill(Path(roundedRect: CGRect(x: -14, y: -7, width: 28, height: 10), cornerRadius: 2.5), with: .color(wood))
        cup.fill(Path(roundedRect: CGRect(x: -12, y: -45, width: 4, height: 18), cornerRadius: 2), with: .color(.white.opacity(0.6)))
        for index in 0..<6 { let a = Double(index) * 0.9 - 3.4; star(CGPoint(x: 60 + cos(a) * 46, y: 36 + sin(a) * 28), size: 5 * easeOut(run(0.5 + Double(index) * 0.1, 0.9 + Double(index) * 0.1)), turn: time) }
    }

    // MARK: Before and around play

    private func words(_ text: String, at: CGPoint, size: Double, colour: Color, scale: Double = 1) {
        var context = context
        context.translateBy(x: at.x, y: at.y); context.scaleBy(x: scale, y: scale)
        context.draw(Text(text).font(.system(size: size, weight: .heavy, design: .rounded)).foregroundStyle(colour), at: .zero)
    }
    private func line(_ points: [CGPoint], _ colour: Color, width: Double = 3) {
        var path = Path(); path.addLines(points)
        context.stroke(path, with: .color(colour), style: .init(lineWidth: width, lineCap: .round, lineJoin: .round))
    }
    private func ring(_ centre: CGPoint, _ radius: Double, from: Double = 0, to: Double = 1, _ colour: Color, width: Double) {
        guard to > from else { return }
        var path = Path(); path.addArc(center: centre, radius: radius, startAngle: .degrees(from * 360 - 90), endAngle: .degrees(to * 360 - 90), clockwise: false)
        context.stroke(path, with: .color(colour), style: .init(lineWidth: width, lineCap: .round))
    }
    private func tick(_ at: CGPoint, size: Double, _ colour: Color, grown: Double) {
        let points = [CGPoint(x: at.x - size, y: at.y), CGPoint(x: at.x - size * 0.25, y: at.y + size * 0.75), CGPoint(x: at.x + size, y: at.y - size * 0.75)]
        var path = Path(); path.addLines(points)
        context.stroke(path.trimmedPath(from: 0, to: grown), with: .color(colour), style: .init(lineWidth: size * 0.42, lineCap: .round, lineJoin: .round))
    }
    private func cross(_ at: CGPoint, size: Double, _ colour: Color, grown: Double) {
        let s = size * 0.75 * grown; guard s > 0 else { return }
        line([CGPoint(x: at.x - s, y: at.y - s), CGPoint(x: at.x + s, y: at.y + s)], colour, width: size * 0.42)
        line([CGPoint(x: at.x + s, y: at.y - s), CGPoint(x: at.x - s, y: at.y + s)], colour, width: size * 0.42)
    }

    /// Ten to one, with a ring that empties each second.
    func countdown() {
        let time = max(0, time), left = 10 - Int(time), part = time - Double(Int(time)), centre = CGPoint(x: 60, y: 40)
        let colour = left <= 3 ? Theme.pink : Theme.marigold
        ring(centre, 32, .white.opacity(0.14), width: 5)
        ring(centre, 32, from: part, to: 1, colour, width: 5)
        // Each number lands, then settles.
        words("\(left)", at: centre, size: 38, colour: .white, scale: 1 + 0.5 * exp(-part * 11))
        let wave = part * 1.6; if wave < 1 { context.stroke(Path(ellipseIn: CGRect(x: 60 - 32 - wave * 10, y: 40 - 32 - wave * 10, width: 64 + wave * 20, height: 64 + wave * 20)), with: .color(colour.opacity(0.5 * (1 - wave))), lineWidth: 2) }
    }
    func start(football isFootball: Bool) {
        turf()
        if isFootball {
            // Kick-off from the centre circle.
            context.stroke(Path(ellipseIn: CGRect(x: 26, y: 60, width: 68, height: 18)), with: .color(.white.opacity(0.35)), lineWidth: 1.6)
            let swing = run(0.05, 0.4), x = easeOut(run(0.35, 1.5))
            var boot = context
            boot.translateBy(x: mix(14, 38, easeOut(swing)), y: mix(50, 56, swing)); boot.rotate(by: .degrees(mix(34, -18, swing)))
            boot.fill(Path { path in
                path.move(to: CGPoint(x: -14, y: -16)); path.addLine(to: CGPoint(x: -2, y: -16)); path.addLine(to: CGPoint(x: 1, y: -3))
                path.addQuadCurve(to: CGPoint(x: 18, y: 7), control: CGPoint(x: 17, y: -1)); path.addLine(to: CGPoint(x: -14, y: 7)); path.closeSubpath()
            }, with: .color(white))
            football(CGPoint(x: mix(60, 98, x), y: mix(62, 26, x) - sin(x * .pi) * 8), turn: x * 10, radius: mix(8, 6.5, x))
            flash(CGPoint(x: 56, y: 62), from: 0.35)
        } else {
            // The first ball comes down the pitch and is pushed away.
            let hit = 0.6, x = run(0.05, hit), after = easeOut(run(hit, 1.7))
            stumps(98, hit: nil)
            bat(hand: CGPoint(x: 80, y: 34), degrees: mix(205, 168, easeOut(run(0.35, 0.8))), size: 0.72)
            ball(time < hit ? CGPoint(x: mix(4, 70, x), y: mix(24, 62, x * x)) : CGPoint(x: mix(70, 22, after), y: 63 - abs(sin(after * .pi * 2)) * (1 - after) * 10), radius: 5)
            flash(CGPoint(x: 70, y: 60), from: hit)
        }
    }
    func bell() {
        let swing = sin(time * 13) * 22 * exp(-max(0, time - 0.2) * 1.5) * run(0, 0.15)
        var bell = context
        bell.translateBy(x: 60, y: 12); bell.rotate(by: .degrees(swing))
        bell.fill(Path(ellipseIn: CGRect(x: -7 - swing * 0.22, y: 44, width: 14, height: 14)), with: .color(wood))
        bell.fill(Path { path in
            path.move(to: CGPoint(x: -25, y: 48)); path.addQuadCurve(to: CGPoint(x: -17, y: 20), control: CGPoint(x: -18, y: 40))
            path.addCurve(to: CGPoint(x: 17, y: 20), control1: CGPoint(x: -16, y: -3), control2: CGPoint(x: 16, y: -3))
            path.addQuadCurve(to: CGPoint(x: 25, y: 48), control: CGPoint(x: 18, y: 40)); path.closeSubpath()
        }, with: .color(Theme.marigold))
        bell.fill(Path(ellipseIn: CGRect(x: -4, y: -4, width: 8, height: 10)), with: .color(Theme.marigold))
        for side in [-1.0, 1] { for step in 0..<2 {
            let x = run(0.1 + Double(step) * 0.12, 0.5 + Double(step) * 0.12), fade = 1 - run(1.5, 2.3) * 0.6
            var arc = Path(); arc.addArc(center: CGPoint(x: 60, y: 38), radius: 34 + Double(step) * 9, startAngle: .degrees(side > 0 ? -26 : 154), endAngle: .degrees(side > 0 ? 26 : 206), clockwise: false)
            context.stroke(arc, with: .color(white.opacity(0.75 * x * fade)), style: .init(lineWidth: 3, lineCap: .round))
        } }
    }
    func toss() {
        turf()
        let x = run(0.05, 1.35), turns = time < 1.35 ? abs(cos(x * .pi * 6)) : 1
        let at = CGPoint(x: 60, y: mix(62, 40, x) - sin(x * .pi) * 34 + (time > 1.35 ? wobble(1.35) * 3 : 0)), radius = 17.0, height = max(2.5, radius * turns)
        context.fill(Path(ellipseIn: CGRect(x: at.x - radius, y: at.y - height + 2.5, width: radius * 2, height: height * 2)), with: .color(wood))
        context.fill(Path(ellipseIn: CGRect(x: at.x - radius, y: at.y - height, width: radius * 2, height: height * 2)), with: .color(Theme.marigold))
        if turns > 0.25 {
            context.stroke(Path(ellipseIn: CGRect(x: at.x - radius + 4, y: at.y - height + 4 * turns, width: radius * 2 - 8, height: height * 2 - 8 * turns)), with: .color(wood), lineWidth: 1.6)
            if time > 1.2 { star(at, size: 7 * easeOut(run(1.2, 1.5)), turn: -.pi / 2, colour: Theme.plum) }
        }
        flash(at, from: 1.35)
    }
    func whistle(times: Int) {
        let blow = (0..<times).map { run(0.15 + Double($0) * 0.45, 0.25 + Double($0) * 0.45) * (1 - run(0.4 + Double($0) * 0.45, 0.55 + Double($0) * 0.45)) }.max() ?? 0
        var body = context
        body.translateBy(x: 54 + sin(time * 70) * blow * 1.3, y: 44); body.rotate(by: .degrees(-14))
        body.fill(Path(roundedRect: CGRect(x: -2, y: -18, width: 44, height: 15), cornerRadius: 3), with: .color(Theme.sky))
        body.fill(Path(ellipseIn: CGRect(x: -26, y: -18, width: 40, height: 40)), with: .color(Theme.sky))
        body.fill(Path(ellipseIn: CGRect(x: -16, y: -8, width: 20, height: 20)), with: .color(Theme.plum))
        body.fill(Path(ellipseIn: CGRect(x: -10 + sin(time * 40) * 4 * blow, y: -2 + cos(time * 34) * 4 * blow, width: 8, height: 8)), with: .color(Theme.marigold))
        body.fill(Path(CGRect(x: 14, y: -18, width: 6, height: 6)), with: .color(Theme.plum))
        for index in 0..<3 { let a = (-125.0 + Double(index) * 35) * .pi / 180, near = 5.0, far = near + 11 * blow
            if blow > 0.05 { line([CGPoint(x: 66 + cos(a) * near, y: 19 + sin(a) * near), CGPoint(x: 66 + cos(a) * far, y: 19 + sin(a) * far)], white.opacity(blow)) } }
        // The cord.
        var cord = Path(); cord.move(to: CGPoint(x: 30, y: 52)); cord.addQuadCurve(to: CGPoint(x: 8, y: 70), control: CGPoint(x: 10 + wobble(0.15, speed: 8) * 6, y: 44))
        context.stroke(cord, with: .color(Theme.pink), style: .init(lineWidth: 3, lineCap: .round))
    }

    // MARK: Breaks

    func rain(falling: Bool) {
        turf()
        // Covers roll over the pitch.
        let over = easeOut(run(0.3, 1.2))
        context.fill(Path { path in path.move(to: CGPoint(x: 22, y: 70)); path.addQuadCurve(to: CGPoint(x: 22 + 76 * over, y: 70), control: CGPoint(x: 22 + 38 * over, y: 70 - 22 * over)); path.closeSubpath() }, with: .color(Theme.sky))
        let drift = sin(time * 1.4) * 2, grey = Color(hex: "B8B3C9")
        for (x, y, r) in [(44.0, 26.0, 12.0), (60, 19, 15), (77, 26, 12)] { context.fill(Path(ellipseIn: CGRect(x: x - r + drift, y: y - r, width: r * 2, height: r * 2)), with: .color(grey)) }
        context.fill(Path(roundedRect: CGRect(x: 33 + drift, y: 24, width: 55, height: 14), cornerRadius: 7), with: .color(grey))
        if falling {
            for index in 0..<12 {
                let a = Double((index * 37) % 23) / 23, fall = (time * 1.5 + a).truncatingRemainder(dividingBy: 1), x = 30 + Double(index) * 5.4 - fall * 5, y = 41 + fall * 25
                line([CGPoint(x: x, y: y), CGPoint(x: x - 1.2, y: y + 5)], Theme.sky.opacity(min(1, (1 - fall) * 2)), width: 2)
            }
        } else {
            for (x, w) in [(14.0, 18.0), (106, 18)] { let grow = easeOut(run(0.4, 1.4)); context.fill(Path(ellipseIn: CGRect(x: x - w * grow / 2, y: 66, width: w * grow, height: 6)), with: .color(Theme.sky.opacity(0.8))) }
        }
    }
    func dusk(stumpsDrawn: Bool) {
        // The sun goes down behind the ground and the moon comes out.
        let down = easeOut(run(0, 1.5)), sun = CGPoint(x: 34, y: mix(26, 88, down))
        var sky = context
        sky.clip(to: Path(CGRect(x: 0, y: 0, width: 120, height: 70)))
        sky.fill(Path(ellipseIn: CGRect(x: sun.x - 13, y: sun.y - 13, width: 26, height: 26)), with: .color(Theme.marigold))
        let up = easeOut(run(0.7, 1.7)), moon = CGPoint(x: 92, y: mix(58, 22, up))
        let disc = Path(ellipseIn: CGRect(x: moon.x - 12, y: moon.y - 12, width: 24, height: 24)), bite = Path(ellipseIn: CGRect(x: moon.x - 4, y: moon.y - 16, width: 22, height: 22))
        sky.fill(disc.subtracting(bite), with: .color(white.opacity(up)))
        for (index, at) in [CGPoint(x: 18, y: 20), CGPoint(x: 52, y: 12), CGPoint(x: 70, y: 30)].enumerated() { star(at, size: 3.4 * easeOut(run(1.1 + Double(index) * 0.15, 1.6 + Double(index) * 0.15)), turn: time * 0.6, colour: white) }
        turf()
        if stumpsDrawn {
            // The bails are lifted off.
            let lift = easeOut(run(0.5, 1.2))
            for index in [-1.0, 0, 1] { stick(foot: CGPoint(x: 56 + index * 8, y: ground), length: 34, degrees: 0, colour: white) }
            for side in [-1.0, 1] { stick(foot: CGPoint(x: 52 + side * 4, y: ground - 36 - lift * 10), length: 8, degrees: 90, width: 2.6, colour: Theme.marigold) }
        } else { stumps(56, hit: nil) }
    }
    func drinks() {
        // Two bottles tip together.
        turf()
        let tip = easeOut(run(0.1, 0.55)) * (1 - easeOut(run(1.1, 1.7))) * 16
        for (side, colour) in [(-1.0, Theme.sky), (1, Theme.marigold)] {
            var bottle = context
            bottle.translateBy(x: 60 + side * mix(22, 14, tip / 16), y: ground - 1); bottle.rotate(by: .degrees(-side * tip))
            let shape = Path(roundedRect: CGRect(x: -10, y: -42, width: 20, height: 42), cornerRadius: 6)
            bottle.fill(shape, with: .color(white.opacity(0.28)))
            var liquid = bottle; liquid.clip(to: shape)
            let level = mix(-36, -20, run(0.9, 2)) + wobble(0.55, speed: 14) * 2
            liquid.fill(Path(CGRect(x: -10, y: level, width: 20, height: 44)), with: .color(colour))
            bottle.fill(Path(roundedRect: CGRect(x: -6, y: -52, width: 12, height: 11), cornerRadius: 3), with: .color(colour))
        }
        flash(CGPoint(x: 60, y: 26), from: 0.5)
    }
    func cup() {
        turf()
        var cup = Path(); cup.move(to: CGPoint(x: 34, y: 38)); cup.addLine(to: CGPoint(x: 78, y: 38)); cup.addQuadCurve(to: CGPoint(x: 64, y: 66), control: CGPoint(x: 77, y: 64)); cup.addLine(to: CGPoint(x: 48, y: 66)); cup.addQuadCurve(to: CGPoint(x: 34, y: 38), control: CGPoint(x: 35, y: 64))
        context.stroke(Path(ellipseIn: CGRect(x: 70, y: 41, width: 18, height: 15)), with: .color(white), lineWidth: 3.6)
        context.fill(cup, with: .color(white))
        context.fill(Path(ellipseIn: CGRect(x: 34, y: 34, width: 44, height: 8)), with: .color(wood))
        context.fill(Path(roundedRect: CGRect(x: 28, y: 66, width: 56, height: 4), cornerRadius: 2), with: .color(white.opacity(0.8)))
        // Steam.
        for index in 0..<3 {
            let x = 46.0 + Double(index) * 10, rise = easeOut(run(0.1 + Double(index) * 0.15, 0.9 + Double(index) * 0.15))
            let points = stride(from: 0.0, through: rise, by: 0.1).map { CGPoint(x: x + sin($0 * 7 - time * 4 + Double(index)) * 2.6, y: 30 - $0 * 22) }
            if points.count > 1 { line(points, .white.opacity(0.55), width: 2.4) }
        }
    }
    /// Two sides changing over.
    func swap() {
        let x = easeOut(run(0.15, 1.1)), turn = x * .pi
        for (index, colour) in [Theme.sky, Theme.marigold].enumerated() {
            let a = turn + Double(index) * .pi, at = CGPoint(x: 60 + cos(a) * 25, y: 40 + sin(a) * 12)
            context.fill(shirt(at: at, size: 13), with: .color(colour))
        }
        // An arrow over the top and one underneath.
        let grown = easeOut(run(0.1, 0.9))
        for side in [-1.0, 1] {
            let points = stride(from: 0.0, through: grown, by: 0.05).map { x in CGPoint(x: 60 - side * mix(24, -24, x), y: 40 + side * (21 + sin(x * .pi) * 11)) }
            guard points.count > 2, let tip = points.last else { continue }
            line(points, white.opacity(0.7), width: 2.6)
            if grown > 0.9 { line([CGPoint(x: tip.x - side * 7, y: tip.y + side * 1), tip, CGPoint(x: tip.x - side * 1, y: tip.y + side * 7.5)], white.opacity(0.7), width: 2.6) }
        }
    }
    private func shirt(at: CGPoint, size: Double) -> Path {
        Path { path in
            path.addLines([(-0.45, -0.9), (-1.15, -0.45), (-0.85, 0.05), (-0.62, -0.1), (-0.62, 1), (0.62, 1), (0.62, -0.1), (0.85, 0.05), (1.15, -0.45), (0.45, -0.9)].map { CGPoint(x: at.x + $0.0 * size, y: at.y + $0.1 * size) })
            path.addQuadCurve(to: CGPoint(x: at.x - 0.45 * size, y: at.y - 0.9 * size), control: CGPoint(x: at.x, y: at.y - 0.45 * size)); path.closeSubpath()
        }
    }
    /// A clock whose hand sweeps on, with the time being added.
    func clock(sweep: Double, label: String) {
        let centre = CGPoint(x: 60, y: 40), x = easeOut(run(0.15, 1.3))
        context.fill(Path(ellipseIn: CGRect(x: 29, y: 9, width: 62, height: 62)), with: .color(white))
        for hour in 0..<12 where label.isEmpty { let a = Double(hour) * .pi / 6; line([CGPoint(x: 60 + cos(a) * 24, y: 40 + sin(a) * 24), CGPoint(x: 60 + cos(a) * 26, y: 40 + sin(a) * 26)], Theme.plum.opacity(0.5), width: 2) }
        ring(centre, 33, to: sweep * x, Theme.pink, width: 5)
        if label.isEmpty {
            let a = x * 2 * .pi - .pi / 2
            line([centre, CGPoint(x: 60 + cos(a) * 20, y: 40 + sin(a) * 20)], Theme.plum, width: 3.4); line([centre, CGPoint(x: 60, y: 27)], Theme.plum, width: 4)
            context.fill(Path(ellipseIn: CGRect(x: 57, y: 37, width: 6, height: 6)), with: .color(Theme.pink))
        } else { words(label, at: centre, size: label.count > 2 ? 24 : 30, colour: Theme.plum, scale: 0.4 + 0.6 * easeOut(run(0.1, 0.5)) + wobble(0.5) * 0.12) }
    }

    // MARK: More cricket

    func fiveWickets() {
        turf()
        // The ball held up, and one light for each wicket.
        let up = easeOut(run(0.05, 0.6)), hand = CGPoint(x: 60, y: mix(74, 42, up))
        stick(foot: CGPoint(x: 60, y: 72), length: max(0, 72 - hand.y), degrees: 0, width: 10, colour: white)
        context.fill(Path(roundedRect: CGRect(x: hand.x - 9, y: hand.y - 6, width: 18, height: 12), cornerRadius: 5), with: .color(wood))
        ball(CGPoint(x: hand.x, y: hand.y - 13), radius: 10)
        for index in 0..<5 {
            let a = (-162 + Double(index) * 36) * .pi / 180, grown = easeOut(run(0.6 + Double(index) * 0.16, 0.85 + Double(index) * 0.16))
            star(CGPoint(x: 60 + cos(a) * 42, y: 48 + sin(a) * 36), size: 7 * grown, turn: -.pi / 2)
        }
        turf()
    }
    func partnership(_ figure: String) {
        turf()
        // Two bats meet.
        let meet = easeOut(run(0.1, 0.5)), bounce = wobble(0.5) * 6
        for side in [-1.0, 1] { bat(hand: CGPoint(x: 60 + side * mix(44, 25, meet), y: 64), degrees: -side * (mix(5, 34, meet) - bounce), size: 0.86) }
        flash(CGPoint(x: 60, y: 24), from: 0.46)
        let grown = easeOut(run(0.6, 1)); if grown > 0 { words(figure, at: CGPoint(x: 60, y: 60), size: 16, colour: .white, scale: grown) }
    }
    func scoreboard(_ figure: String) {
        stick(foot: CGPoint(x: 36, y: 74), length: 24, degrees: 0, width: 5, colour: wood); stick(foot: CGPoint(x: 84, y: 74), length: 24, degrees: 0, width: 5, colour: wood)
        context.fill(Path(roundedRect: CGRect(x: 14, y: 10, width: 92, height: 46), cornerRadius: 6), with: .color(Theme.field))
        let digits = Array(figure), width = 25.0
        for (index, digit) in digits.enumerated() {
            let x = 60 + (Double(index) - Double(digits.count - 1) / 2) * (width + 2), plate = CGRect(x: x - width / 2, y: 16, width: width, height: 34)
            context.fill(Path(roundedRect: plate, cornerRadius: 4), with: .color(Theme.plum))
            // Digits roll round and stop one after another.
            let stop = 0.7 + Double(digits.count - 1 - index) * 0.25, landed = easeOut(run(0, stop)), target = Double(digit.wholeNumberValue ?? 0), value = target - (1 - landed) * 12
            var slot = context; slot.clip(to: Path(roundedRect: plate, cornerRadius: 4))
            let base = floor(value), part = value - base
            for step in 0...1 {
                let shown = (Int(base) + step) % 10
                slot.draw(Text("\(shown < 0 ? shown + 10 : shown)").font(.system(size: 28, weight: .heavy, design: .rounded)).foregroundStyle(Theme.marigold), at: CGPoint(x: x, y: 33 + (Double(step) - part) * 34))
            }
        }
        turf()
    }
    /// A replay screen, then the verdict.
    func review(won: Bool) {
        stick(foot: CGPoint(x: 60, y: 76), length: 14, degrees: 0, width: 7, colour: white.opacity(0.6))
        context.fill(Path(roundedRect: CGRect(x: 10, y: 6, width: 100, height: 58), cornerRadius: 7), with: .color(white))
        let screen = Path(roundedRect: CGRect(x: 14, y: 10, width: 92, height: 50), cornerRadius: 4)
        context.fill(screen, with: .color(Theme.plum))
        var inside = context; inside.clip(to: screen)
        // Scanning while they look.
        let look = 1 - run(1.0, 1.15)
        if look > 0 {
            let y = 35 + sin(time * 6) * 20
            inside.fill(Path(CGRect(x: 14, y: y - 1, width: 92, height: 2)), with: .color(Theme.sky.opacity(look)))
            for step in 0..<9 { let x = Double(step) / 8; guard run(0, 0.9) > x else { continue }
                inside.fill(Path(ellipseIn: CGRect(x: 22 + x * 72, y: 18 + pow(x, 1.6) * 26, width: 5, height: 5)), with: .color(Theme.pink.opacity(look * (0.35 + x * 0.65)))) }
        }
        let grown = easeOut(run(1.1, 1.45)), colour = won ? Color(hex: "4FCB94") : Theme.pink
        inside.fill(Path(CGRect(x: 14, y: 10, width: 92, height: 50)), with: .color(colour.opacity(0.22 * grown)))
        if grown > 0 { won ? tick(CGPoint(x: 60, y: 35), size: 17, colour, grown: grown) : cross(CGPoint(x: 60, y: 35), size: 19, colour, grown: grown) }
    }

    // MARK: More football

    /// The referee's card goes up.
    func card(_ colour: Color, red: Bool) {
        let up = easeOut(run(0.1, 0.5)), settle = wobble(0.5) * 7, y = mix(62, 0, up)
        if red {
            // Light spreads behind a red one.
            for ray in 0..<10 { let a = Double(ray) * .pi / 5 + time * 0.4, far = 48 * easeOut(run(0.45, 0.9)); if far > 30 { line([CGPoint(x: 62 + cos(a) * 30, y: 34 + sin(a) * 30), CGPoint(x: 62 + cos(a) * far, y: 34 + sin(a) * far)], colour.opacity(0.5), width: 3) } }
        }
        var hand = context
        hand.translateBy(x: 60, y: 58 + y); hand.rotate(by: .degrees(10 + settle))
        // A sleeve, then the card held between thumb and fingers.
        hand.fill(Path(roundedRect: CGRect(x: -13, y: 14, width: 26, height: 40), cornerRadius: 5), with: .color(Color(hex: "4A3A63")))
        hand.fill(Path(roundedRect: CGRect(x: -11, y: 0, width: 22, height: 18), cornerRadius: 7), with: .color(wood))
        hand.fill(Path(roundedRect: CGRect(x: -18, y: -52, width: 36, height: 52), cornerRadius: 4), with: .color(colour))
        hand.fill(Path(roundedRect: CGRect(x: -13, y: -47, width: 5, height: 24), cornerRadius: 2.5), with: .color(.white.opacity(0.35)))
        // Four fingers in front.
        for finger in 0..<4 { hand.fill(Path(roundedRect: CGRect(x: -11 + Double(finger) * 5.6, y: -9, width: 5, height: 15), cornerRadius: 2.5), with: .color(wood)) }
    }
    func substitution() {
        turf()
        // One shirt goes down the tunnel as the other comes up.
        let x = easeOut(run(0.15, 0.95)), off = CGPoint(x: 38, y: mix(34, 40, x)), on = CGPoint(x: 82, y: mix(46, 32, x))
        let green = Color(hex: "4FCB94")
        context.fill(shirt(at: off, size: 17), with: .color(white.opacity(mix(1, 0.35, x)))); context.fill(shirt(at: on, size: 17), with: .color(white.opacity(mix(0.35, 1, x))))
        func arrow(_ centre: CGPoint, up: Bool, _ colour: Color, grown: Double) {
            let d = up ? -1.0 : 1, s = 8 * grown; guard s > 0 else { return }
            line([CGPoint(x: centre.x, y: centre.y - d * s), CGPoint(x: centre.x, y: centre.y + d * s)], colour, width: 4)
            line([CGPoint(x: centre.x - s * 0.7, y: centre.y + d * s * 0.3), CGPoint(x: centre.x, y: centre.y + d * s), CGPoint(x: centre.x + s * 0.7, y: centre.y + d * s * 0.3)], colour, width: 4)
        }
        let bob = sin(max(0, time - 0.9) * 6) * 1.6 * (1 - run(1.8, 2.4))
        arrow(CGPoint(x: off.x, y: off.y + 2 + bob), up: false, Theme.pink, grown: easeOut(run(0.4, 0.8))); arrow(CGPoint(x: on.x, y: on.y + 2 - bob), up: true, green, grown: easeOut(run(0.4, 0.8)))
    }
    func injury() {
        // A medical bag, and a heartbeat.
        turf()
        let drop = easeOut(run(0, 0.35)), y = mix(-30, 0, drop) + (time > 0.35 ? -abs(wobble(0.35)) * 4 : 0)
        context.stroke(Path(roundedRect: CGRect(x: 47, y: 20 + y, width: 26, height: 16), cornerRadius: 6), with: .color(white.opacity(0.8)), lineWidth: 4)
        context.fill(Path(roundedRect: CGRect(x: 30, y: 28 + y, width: 60, height: 42), cornerRadius: 8), with: .color(white))
        let beat = 1 + 0.13 * max(0, sin(max(0, time - 0.5) * 7)) * (1 - run(2, 2.4))
        for (w, h) in [(24.0, 8.5), (8.5, 24.0)] { context.fill(Path(roundedRect: CGRect(x: 60 - w * beat / 2, y: 49 + y - h * beat / 2, width: w * beat, height: h * beat), cornerRadius: 2), with: .color(Theme.pink)) }
    }
    func penaltySpot() {
        turf()
        // An arm points to the spot.
        context.stroke(Path { $0.addLines([CGPoint(x: 66, y: 70), CGPoint(x: 66, y: 24), CGPoint(x: 114, y: 24), CGPoint(x: 114, y: 70)]) }, with: .color(.white.opacity(0.4)), style: .init(lineWidth: 2.6, lineJoin: .round))
        let point = easeOut(run(0.1, 0.55))
        stick(foot: CGPoint(x: 10, y: 30), length: 34, degrees: mix(30, 118, point) + wobble(0.55) * 5, width: 10, colour: Color(hex: "4A3A63"))
        let a = (mix(30, 118, point) + wobble(0.55) * 5) * .pi / 180, hand = CGPoint(x: 10 + sin(a) * 36, y: 30 - cos(a) * 36)
        context.fill(Path(ellipseIn: CGRect(x: hand.x - 6, y: hand.y - 6, width: 12, height: 12)), with: .color(wood))
        football(CGPoint(x: 78, y: 62), turn: 0.3, radius: 8)
        for step in 0..<2 { let x = run(0.6 + Double(step) * 0.3, 1.4 + Double(step) * 0.3); if x > 0, x < 1 { context.stroke(Path(ellipseIn: CGRect(x: 78 - 8 - x * 16, y: 62 - 8 - x * 16, width: 16 + x * 32, height: 16 + x * 32)), with: .color(Theme.marigold.opacity(1 - x)), lineWidth: 2.6) } }
    }
    func missed(saved: Bool) {
        turf()
        let left = 40.0, right = 114.0, top = 22.0, hit = 0.6
        var mesh = Path()
        for x in stride(from: left, through: right, by: 7.4) { mesh.addLines([CGPoint(x: x, y: top), CGPoint(x: x, y: ground)]) }
        for y in stride(from: top, through: ground, by: 7.4) { mesh.addLines([CGPoint(x: left, y: y), CGPoint(x: right, y: y)]) }
        context.stroke(mesh, with: .color(.white.opacity(0.3)), lineWidth: 0.8)
        context.stroke(Path { $0.addLines([CGPoint(x: left, y: ground), CGPoint(x: left, y: top), CGPoint(x: right, y: top), CGPoint(x: right, y: ground)]) }, with: .color(.white), style: .init(lineWidth: 3.4, lineCap: .round, lineJoin: .round))
        let dive = easeOut(run(0.25, 0.7)), aim = saved ? CGPoint(x: 92, y: 44) : CGPoint(x: 100, y: 4)
        var body = context
        body.translateBy(x: mix(76, saved ? 78 : 62, dive), y: mix(54, saved ? 48 : 60, dive)); body.rotate(by: .degrees((saved ? 64 : -76) * dive))
        body.fill(Path(roundedRect: CGRect(x: -5, y: -10, width: 10, height: 26), cornerRadius: 5), with: .color(Theme.marigold))
        body.fill(Path(ellipseIn: CGRect(x: -4.5, y: -20, width: 9, height: 9)), with: .color(white))
        for side in [-1.0, 1] { body.fill(Path(roundedRect: CGRect(x: side * 6 - 2, y: -24, width: 4, height: 18), cornerRadius: 2), with: .color(Theme.marigold)) }
        let x = run(0.05, hit)
        if time < hit { football(CGPoint(x: mix(8, aim.x, x), y: mix(64, aim.y, x)), turn: x * 9, radius: mix(8.5, 6, x)) }
        else if saved { football(thrown(aim, speed: 62, angle: 130, since: hit, floor: 63), turn: 9 + time * 4) }
        else { let on = run(hit, hit + 0.35); if on < 1 { football(CGPoint(x: mix(100, 116, on), y: mix(4, -12, on)), turn: 9 + time * 4, radius: mix(6, 4.5, on)) } }
        if saved { flash(aim, from: hit) } else { cross(CGPoint(x: 77, y: 44), size: 15, Theme.pink, grown: easeOut(run(0.95, 1.25))) }
    }
    /// A row of lights for each side, home above away.
    func kicks(home: [Bool], away: [Bool]) {
        let newest = home.count > away.count ? 0 : 1, total = max(5, home.count, away.count), gap = min(18.0, 96 / Double(total))
        for (row, kicks) in [home, away].enumerated() {
            for index in 0..<total {
                let at = CGPoint(x: 60 + (Double(index) - Double(total - 1) / 2) * gap, y: row == 0 ? 24 : 56), taken = index < kicks.count
                let isNew = taken && index == kicks.count - 1 && row == newest, grown = isNew ? easeOut(run(0.45, 0.8)) : 1
                let radius = gap * 0.4, hole = Path(ellipseIn: CGRect(x: at.x - radius, y: at.y - radius, width: radius * 2, height: radius * 2))
                // Before the first kick, the lights come on in turn.
                let wait = home.isEmpty && away.isEmpty ? run(0.1 + Double(index * 2 + row) * 0.1, 0.4 + Double(index * 2 + row) * 0.1) : 1
                context.stroke(hole, with: .color(white.opacity(0.35 + 0.35 * wait * (taken ? 0 : 1))), lineWidth: 2)
                guard taken, grown > 0 else { continue }
                let colour = kicks[index] ? Color(hex: "4FCB94") : Theme.pink, size = radius * grown * (1 + (isNew ? wobble(0.8) * 0.25 : 0))
                context.fill(Path(ellipseIn: CGRect(x: at.x - size, y: at.y - size, width: size * 2, height: size * 2)), with: .color(colour))
                if kicks[index] { tick(at, size: radius * 0.55, .white, grown: grown) } else { cross(at, size: radius * 0.6, .white, grown: grown) }
                if isNew { flash(at, from: 0.45, colour: colour) }
            }
        }
    }

    // MARK: Formula 1

    /// A racing car from the side, facing right. `at` is the middle of its floor.
    private func racer(_ at: CGPoint, _ colour: Color, size: Double = 1, nose: Double = 0) {
        var context = context
        context.translateBy(x: at.x, y: at.y); context.rotate(by: .degrees(nose)); context.scaleBy(x: size, y: size)
        // Rear wing, body, front wing.
        context.fill(Path(roundedRect: CGRect(x: -27, y: -18, width: 10, height: 3), cornerRadius: 1), with: .color(colour))
        context.fill(Path(CGRect(x: -23, y: -16, width: 2.4, height: 9)), with: .color(colour))
        context.fill(Path { path in
            path.move(to: CGPoint(x: -24, y: -3)); path.addLine(to: CGPoint(x: -22, y: -9)); path.addQuadCurve(to: CGPoint(x: -6, y: -17), control: CGPoint(x: -12, y: -11))
            path.addLine(to: CGPoint(x: -2, y: -17)); path.addLine(to: CGPoint(x: 1, y: -10)); path.addLine(to: CGPoint(x: 10, y: -9.5)); path.addQuadCurve(to: CGPoint(x: 29, y: -3), control: CGPoint(x: 22, y: -8))
            path.closeSubpath()
        }, with: .color(colour))
        context.fill(Path(roundedRect: CGRect(x: 22, y: -3.6, width: 10, height: 2.6), cornerRadius: 1.2), with: .color(white))
        // The driver's helmet under the halo.
        context.fill(Path(ellipseIn: CGRect(x: 0.5, y: -15.5, width: 6.4, height: 6.4)), with: .color(white))
        var halo = Path(); halo.move(to: CGPoint(x: -1, y: -16)); halo.addQuadCurve(to: CGPoint(x: 10.5, y: -10), control: CGPoint(x: 8.5, y: -17))
        context.stroke(halo, with: .color(Theme.plum), style: .init(lineWidth: 1.6, lineCap: .round))
        for x in [-15.0, 17] {
            context.fill(Path(ellipseIn: CGRect(x: x - 6.2, y: -11.4, width: 12.4, height: 12.4)), with: .color(Color(white: 0.3)))
            context.stroke(Path(ellipseIn: CGRect(x: x - 5.4, y: -10.6, width: 10.8, height: 10.8)), with: .color(Theme.marigold.opacity(0.9)), lineWidth: 1)
            context.fill(Path(ellipseIn: CGRect(x: x - 1.8, y: -7, width: 3.6, height: 3.6)), with: .color(.white.opacity(0.75)))
        }
    }
    /// Streaks of air behind something fast.
    private func rush(behind x: Double, y: Double, strength: Double) {
        guard strength > 0 else { return }
        for row in 0..<3 {
            let end = x - 4 - Double(row % 2) * 5, long = (12 + Double(row) * 5) * strength
            line([CGPoint(x: max(2, end - long), y: y - Double(row) * 5.5), CGPoint(x: max(2, end), y: y - Double(row) * 5.5)], .white.opacity(0.55 * strength), width: 1.8)
        }
    }
    private func road() {
        turf(Color(white: 0.42))
        for index in 0..<7 { context.fill(Path(roundedRect: CGRect(x: 6 + Double(index) * 16, y: 76, width: 8, height: 2), cornerRadius: 1), with: .color(white.opacity(0.35))) }
    }
    /// Five lights come on one by one and go out together, or turn green for qualifying.
    func lights(green: Bool) {
        let out = 1.2, go = time >= out, on = Color(hex: "FF3B47"), clear = Color(hex: "4FCB94")
        context.fill(Path(roundedRect: CGRect(x: 10, y: 6, width: 100, height: 24), cornerRadius: 7), with: .color(Color(white: 0.2)))
        for index in 0..<5 {
            let lit = time >= 0.1 + Double(index) * 0.2, centre = CGPoint(x: 22 + Double(index) * 19, y: 18)
            let colour = go ? (green ? clear : Color(white: 0.34)) : lit ? on : Color(white: 0.34)
            if (lit && !go) || (go && green) { context.fill(Path(ellipseIn: CGRect(x: centre.x - 11, y: centre.y - 11, width: 22, height: 22)), with: .color(colour.opacity(0.28))) }
            context.fill(Path(ellipseIn: CGRect(x: centre.x - 7, y: centre.y - 7, width: 14, height: 14)), with: .color(colour))
        }
        road()
        // Away they go.
        let x = run(out, 1.9), at = mix(30, 78, easeOut(x))
        rush(behind: at - 28, y: 66, strength: go ? 1 - run(1.7, 2.4) * 0.5 : 0)
        racer(CGPoint(x: at, y: 70), Theme.pink, nose: go ? -5 * sin(min(1, x * 1.6) * .pi) : 0)
    }
    /// The formation lap: the field rolls away in a line.
    func setOff() {
        road()
        for index in 0..<3 { racer(CGPoint(x: mix(-24, 92, easeOut(run(Double(index) * 0.18, 1.5 + Double(index) * 0.18))) - Double(index) * 36, y: 70 - Double(index % 2) * 2), [Theme.pink, Theme.marigold, Color(hex: "B99BFF")][index], size: 0.8) }
    }
    /// The car behind pulls out and goes past.
    func overtake() {
        road()
        let x = run(0.25, 1.35), smooth = x * x * (3 - 2 * x)
        racer(CGPoint(x: mix(82, 33, smooth), y: 56), Color(hex: "8FBBFF"), size: 0.78)
        let at = mix(26, 84, smooth)
        rush(behind: at - 28, y: 68, strength: sin(x * .pi) * 0.9 + (time > 1.3 ? 0.35 : 0))
        racer(CGPoint(x: at, y: 72), Theme.marigold, size: 1.04)
        star(CGPoint(x: 84, y: 24), size: 8 * easeOut(run(1.3, 1.65)), turn: wobble(1.3, speed: 9) * 0.5)
    }
    /// The new place, carried up or down by an arrow.
    func place(_ figure: String, up: Bool) {
        let colour = up ? Color(hex: "4FCB94") : Theme.pink, way = up ? -1.0 : 1
        for step in 0..<3 {
            let x = run(0.05 + Double(step) * 0.16, 0.5 + Double(step) * 0.16), y = 42 + way * (Double(step) * 15 - 15) - way * (1 - easeOut(x)) * 14
            line([CGPoint(x: 17, y: y - way * 8), CGPoint(x: 30, y: y), CGPoint(x: 43, y: y - way * 8)].map { CGPoint(x: $0.x, y: $0.y + way * 4) }, colour.opacity(x * (0.45 + Double(step) * 0.27)), width: 6)
        }
        let x = run(0.4, 0.8)
        words("P\(figure)", at: CGPoint(x: 82, y: 42 + way * -14 * (1 - easeOut(x))), size: figure.count > 1 ? 28 : 36, colour: .white.opacity(x), scale: 1 + wobble(0.8) * 0.12)
    }
    /// A lap on the stopwatch, and nobody has been quicker.
    func stopwatch() {
        let centre = CGPoint(x: 60, y: 44), fast = Color(hex: "B99BFF"), done = 1.2, x = run(0.1, done)
        context.fill(Path(roundedRect: CGRect(x: 55, y: 4, width: 10, height: 10), cornerRadius: 2.5), with: .color(white))
        stick(foot: CGPoint(x: 82, y: 22), length: 8, degrees: 45, width: 5, colour: white)
        context.fill(Path(ellipseIn: CGRect(x: 28, y: 12, width: 64, height: 64)), with: .color(Color(white: 0.16)))
        ring(centre, 30, .white.opacity(0.2), width: 5.5)
        ring(centre, 30, to: x, fast, width: 5.5)
        if time < done { let a = x * 2 * .pi - .pi / 2; line([centre, CGPoint(x: 60 + cos(a) * 21, y: 44 + sin(a) * 21)], white, width: 3); context.fill(Path(ellipseIn: CGRect(x: 56.5, y: 40.5, width: 7, height: 7)), with: .color(white)) }
        else { words("P1", at: centre, size: 27, colour: .white, scale: easeOut(run(done, done + 0.25)) + wobble(done + 0.2) * 0.14) }
        let wave = run(done, done + 0.5); if wave > 0, wave < 1 { context.stroke(Path(ellipseIn: CGRect(x: 60 - 32 - wave * 8, y: 44 - 32 - wave * 8, width: 64 + wave * 16, height: 64 + wave * 16)), with: .color(fast.opacity(0.7 * (1 - wave))), lineWidth: 2.4) }
    }
    /// A car laps the circuit, around the number of laps left.
    func laps(_ figure: String) {
        let track = Path { path in
            path.move(to: CGPoint(x: 34, y: 70)); path.addLine(to: CGPoint(x: 88, y: 70)); path.addQuadCurve(to: CGPoint(x: 108, y: 48), control: CGPoint(x: 110, y: 70))
            path.addQuadCurve(to: CGPoint(x: 90, y: 24), control: CGPoint(x: 106, y: 28)); path.addQuadCurve(to: CGPoint(x: 62, y: 14), control: CGPoint(x: 76, y: 20))
            path.addQuadCurve(to: CGPoint(x: 18, y: 20), control: CGPoint(x: 34, y: 4)); path.addQuadCurve(to: CGPoint(x: 16, y: 56), control: CGPoint(x: 4, y: 36)); path.addQuadCurve(to: CGPoint(x: 34, y: 70), control: CGPoint(x: 22, y: 70))
        }
        let x = run(0.1, 1.9), done = x * x * (3 - 2 * x), blue = Color(hex: "8FBBFF")
        context.stroke(track, with: .color(.white.opacity(0.22)), style: .init(lineWidth: 7, lineJoin: .round))
        context.stroke(track.trimmedPath(from: 0, to: max(0.001, done)), with: .color(blue), style: .init(lineWidth: 7, lineCap: .round, lineJoin: .round))
        for row in 0..<2 { for column in 0..<3 { context.fill(Path(CGRect(x: 50 + Double(column) * 3, y: 64 + Double(row) * 6, width: 3, height: 6)), with: .color((row + column) % 2 == 0 ? .white : .black)) } }
        if let at = track.trimmedPath(from: 0, to: max(0.002, done)).currentPoint { context.fill(Path(ellipseIn: CGRect(x: at.x - 5.5, y: at.y - 5.5, width: 11, height: 11)), with: .color(Theme.pink)); context.stroke(Path(ellipseIn: CGRect(x: at.x - 5.5, y: at.y - 5.5, width: 11, height: 11)), with: .color(white), lineWidth: 2) }
        words(figure, at: CGPoint(x: 60, y: 42), size: 32, colour: .white, scale: easeOut(run(0.1, 0.4)) + wobble(0.35) * 0.15)
    }
    /// The chequered flag waves, then makes way for the podium.
    func podium() {
        let leave = run(1.0, 1.35)
        if leave < 1 {
            var flag = context
            flag.translateBy(x: 0, y: -90 * leave * leave); flag.opacity = 1 - leave
            func wave(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: 26 + x * 76, y: 8 + y * 46 + sin(x * 5 - time * 10) * 5 * x) }
            for column in 0..<8 { for row in 0..<5 {
                let x = Double(column) / 8, y = Double(row) / 5
                flag.fill(Path { $0.addLines([wave(x, y), wave(x + 0.126, y), wave(x + 0.126, y + 0.2), wave(x, y + 0.2)]); $0.closeSubpath() }, with: .color((column + row) % 2 == 0 ? white : Color(white: 0.2)))
            } }
            flag.fill(Path(roundedRect: CGRect(x: 22, y: 5, width: 4, height: 72), cornerRadius: 2), with: .color(wood))
        }
        for (index, step) in [(1, (x: 44.0, tall: 34.0, colour: Theme.marigold)), (2, (x: 12.0, tall: 24, colour: Color(hex: "C9CED8"))), (3, (x: 76.0, tall: 17, colour: Color(hex: "D08B5B")))] {
            let up = easeOut(run(1.05 + Double(3 - index) * 0.14, 1.45 + Double(3 - index) * 0.14)), top = 76 - step.tall * up
            guard up > 0 else { continue }
            context.fill(Path(roundedRect: CGRect(x: step.x, y: top, width: 32, height: step.tall * up), cornerRadii: .init(topLeading: 3, topTrailing: 3)), with: .color(step.colour))
            if up > 0.7 { words("\(index)", at: CGPoint(x: step.x + 16, y: top + 10), size: 14, colour: Theme.plum) }
        }
        star(CGPoint(x: 60, y: 25), size: 13 * easeOut(run(1.75, 2.05)), turn: wobble(1.9, speed: 9) * 0.5)
    }
}

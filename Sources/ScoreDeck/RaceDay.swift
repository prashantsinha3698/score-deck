import ScoreDeckCore
import ScoreDeckUI
import SwiftUI

/// The circuit from above. Five red lights come on, go out, and the cars race two laps. A click starts it again.
struct TrackView: View {
    let circuit: Circuit
    /// Team colours, leader first.
    let cars: [String]
    var height: CGFloat = 230
    @State private var started: Date?
    @State private var isOver = false
    @Environment(\.accessibilityReduceMotion) private var still
    private static let wait = 3.4, race = 19.0
    private let lap: [CGPoint], times: [Double]

    init(circuit: Circuit, cars: [String], height: CGFloat = 230) {
        self.circuit = circuit; self.cars = cars; self.height = height
        lap = circuit.lap(360); times = Circuit.times(lap)
    }
    var body: some View {
        Button { go() } label: {
            TimelineView(.animation(minimumInterval: 1 / 40, paused: started == nil || isOver)) { context in
                let time = started.map { isOver ? Self.wait + Self.race : context.date.timeIntervalSince($0) } ?? 0
                VStack(spacing: 14) {
                    Lights(lit: time < 2.7 ? min(5, Int(time / 0.5)) : time < Self.wait ? 5 : 0)
                    Canvas { canvas, size in draw(canvas, size, time: time - Self.wait) }
                }
            }
            .frame(height: height).contentShape(.rect)
        }
        .buttonStyle(.plain).pointerStyle(.link).help("Click to start again")
        .accessibilityLabel("Map of \(circuit.name)")
        .onAppear { if started == nil { go() } }
        .task(id: started) {
            guard started != nil, !isOver else { return }
            try? await Task.sleep(for: .seconds(Self.wait + Self.race))
            if !Task.isCancelled { isOver = true } // nothing moves any more, so nothing is drawn
        }
    }
    private func go() { guard !still else { return }; isOver = false; started = .now }

    /// How far round the cars are, in laps, as they pull away, race and slow down.
    private static func laps(_ time: Double) -> Double {
        let share = min(1, max(0, time / race)), ease = 0.08
        let gone = share < ease ? share * share / (2 * ease) : share > 1 - ease ? 1 - ease - (1 - share) * (1 - share) / (2 * ease) : share - ease / 2
        return 2 * gone / (1 - ease)
    }
    /// Where on the track a car is at that share of a lap's time.
    private func place(_ share: Double) -> Int {
        let wanted = share - share.rounded(.down)
        var low = 0, high = times.count - 1
        while low < high { let middle = (low + high) / 2; if times[middle] < wanted { low = middle + 1 } else { high = middle } }
        return low % lap.count
    }
    private func draw(_ canvas: GraphicsContext, _ size: CGSize, time: Double) {
        let box = CGRect(x: lap.map(\.x).min()!, y: lap.map(\.y).min()!, width: lap.map(\.x).max()! - lap.map(\.x).min()!, height: lap.map(\.y).max()! - lap.map(\.y).min()!)
        let scale = min((size.width - 28) / box.width, (size.height - 28) / box.height)
        func at(_ point: CGPoint) -> CGPoint { CGPoint(x: size.width / 2 + (point.x - box.midX) * scale, y: size.height / 2 + (point.y - box.midY) * scale) }
        var road = Path(); road.addLines(lap.map(at)); road.closeSubpath()
        canvas.stroke(road, with: .color(Theme.cream.opacity(0.9)), style: .init(lineWidth: 13, lineJoin: .round))
        canvas.stroke(road, with: .color(Theme.plum), style: .init(lineWidth: 10, lineJoin: .round))
        canvas.stroke(road, with: .color(Theme.cream.opacity(0.22)), style: .init(lineWidth: 1, lineCap: .round, dash: [3, 6]))
        let gone = Self.laps(time)
        for (index, colour) in cars.enumerated().reversed() {
            // They line up two by two, and the leader's pace tells a little on every lap.
            let share = 1 - Double(index) * 0.022 + gone * (1 - Double(index) * 0.012)
            let moving = time > 0 && time < Self.race
            if moving {
                for step in 1...7 {
                    let ghost = at(lap[place(share - Double(step) * 0.004)]), radius = 3.6 - Double(step) * 0.35
                    canvas.fill(Path(ellipseIn: CGRect(x: ghost.x - radius, y: ghost.y - radius, width: radius * 2, height: radius * 2)), with: .color(Color(hex: colour).opacity(0.55 - Double(step) * 0.07)))
                }
            }
            let point = at(lap[place(share)]), dot = CGRect(x: point.x - 5.5, y: point.y - 5.5, width: 11, height: 11)
            canvas.fill(Path(ellipseIn: dot), with: .color(Theme.cream)); canvas.fill(Path(ellipseIn: dot.insetBy(dx: 1.6, dy: 1.6)), with: .color(Color(hex: colour)))
        }
    }
}

/// The gantry over the grid. When all five go out, the race is on.
private struct Lights: View {
    let lit: Int
    var body: some View {
        HStack(spacing: 7) {
            ForEach(0..<5, id: \.self) { light in
                Circle().fill(light < lit ? Color(hex: "FF2D3F") : Color.white.opacity(0.1)).frame(width: 13, height: 13)
                    .shadow(color: light < lit ? Color(hex: "FF2D3F").opacity(0.9) : .clear, radius: 5)
            }
        }
        .padding(.horizontal, 11).padding(.vertical, 7).background(Color(hex: "120A1D"), in: .capsule).overlay { Capsule().strokeBorder(.white.opacity(0.14)) }
        .accessibilityHidden(true)
    }
}

/// The outline alone, small enough for a row of the calendar.
struct TrackOutline: View {
    let circuit: Circuit
    var body: some View {
        Canvas { canvas, size in
            let all = circuit.outline, xs = all.map(\.x), ys = all.map(\.y), width = xs.max()! - xs.min()!, height = ys.max()! - ys.min()!
            let scale = min((size.width - 4) / width, (size.height - 4) / height)
            var road = Path()
            road.addLines(all.map { CGPoint(x: size.width / 2 + ($0.x - xs.min()! - width / 2) * scale, y: size.height / 2 + ($0.y - ys.min()! - height / 2) * scale) }); road.closeSubpath()
            canvas.stroke(road, with: .color(Theme.sun), style: .init(lineWidth: 1.8, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}

/// The first three of a race on their steps, which rise in the order they are announced: third, second, winner.
struct Podium: View {
    @Environment(Store.self) private var store
    @Environment(\.accessibilityReduceMotion) private var still
    let race: F1RaceResult
    @State private var risen = 0
    @State private var party: Date?
    var body: some View {
        let rows = Array(race.rows.prefix(3))
        if rows.count == 3 {
            HStack(alignment: .bottom, spacing: 10) {
                step(rows[1], place: 2, height: 74, order: 2); step(rows[0], place: 1, height: 108, order: 3); step(rows[2], place: 3, height: 50, order: 1)
            }
            .frame(maxWidth: 560).frame(maxWidth: .infinity).frame(height: 240, alignment: .bottom)
            .overlay { if let party { Streamers(since: party, colours: rows.map { F1Team($0.team)?.colour ?? "FFB73B" } + ["FFB73B", "FFF6E3"]) } }
            .task {
                guard risen == 0 else { return }
                guard !still else { risen = 3; return }
                for order in 1...3 {
                    try? await Task.sleep(for: .seconds(order == 1 ? 0.25 : 0.45))
                    withAnimation(.spring(duration: 0.6, bounce: 0.35)) { risen = order }
                }
                party = .now
                try? await Task.sleep(for: .seconds(Streamers.length)); party = nil
            }
        }
    }
    private func step(_ row: F1RaceResult.Row, place: Int, height: CGFloat, order: Int) -> some View {
        let colour = Color(hex: F1Team(row.team)?.colour ?? "888888"), isUp = risen >= order
        return DriverButton(name: row.driver) {
            VStack(spacing: 6) {
                Portrait(url: store.driver(row.driver)?.photo, fallback: Portrait.initials(row.driver), colour: colour, size: place == 1 ? 68 : 56)
                    .overlay { Circle().strokeBorder(colour, lineWidth: 2.5) }
                    .overlay(alignment: .top) { if place == 1 { Image(systemName: "trophy.fill").font(.system(size: 17)).foregroundStyle(Theme.marigold).shadow(radius: 1).offset(y: -21) } }
                Text(row.driver.split(separator: " ").last.map(String.init) ?? row.driver).font(.callout.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                Text("\(place)").font(.system(size: place == 1 ? 40 : 30, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).frame(height: isUp ? height : 6)
                    .background(colour.gradient, in: .rect(topLeadingRadius: 10, topTrailingRadius: 10)).clipped()
            }
            .opacity(isUp ? 1 : 0)
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("\(row.driver), \(place == 1 ? "winner" : place == 2 ? "second" : "third")").accessibilityAddTraits(.isButton)
    }
}

private struct Streamers: View {
    static let length = 2.6
    let since: Date
    let colours: [String]
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 40)) { context in
            Canvas { canvas, size in
                let time = context.date.timeIntervalSince(since)
                for piece in 0..<70 {
                    // The same numbers each frame, spread by the golden ratio.
                    let a = (Double(piece) * 0.618).truncatingRemainder(dividingBy: 1), b = (Double(piece) * 0.414).truncatingRemainder(dividingBy: 1)
                    let x = size.width / 2 + (a - 0.5) * size.width * 0.95 * min(1, time * 1.4), y = size.height * 0.28 - (70 + b * 110) * time + 190 * time * time
                    var paper = canvas
                    paper.translateBy(x: x, y: y); paper.rotate(by: .radians(time * (3 + a * 7) + b * 6)); paper.opacity = min(1, max(0, (Self.length - time) * 1.6))
                    paper.fill(Path(CGRect(x: -3.5, y: -2.2, width: 7, height: 4.4)), with: .color(Color(hex: colours[piece % colours.count])))
                }
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// The championship as a race: every car drives as far as its points have taken it.
struct TitleRace: View {
    @Environment(Store.self) private var store
    let rows: [F1Standing]
    let isTeams: Bool
    @State private var away = false
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        let most = rows.compactMap { Double($0.points) }.max() ?? 0
        if most > 0 {
            Card {
                VStack(spacing: 9) {
                    ForEach(Array(rows.prefix(isTeams ? 11 : 10).enumerated()), id: \.element.id) { index, row in
                        let team = isTeams ? row.name : row.detail, colour = Color(hex: F1Team(team)?.colour ?? "888888"), isMine = store.data.isMine(racing: team)
                        HStack(spacing: 10) {
                            Text(isTeams ? row.name : row.name.split(separator: " ").last.map(String.init) ?? row.name).fontWeight(isMine ? .bold : nil).lineLimit(1).frame(width: 104, alignment: .trailing)
                            GeometryReader { space in
                                let length = max(0, space.size.width - 40) * (Double(row.points) ?? 0) / most * (away || still ? 1 : 0)
                                ZStack(alignment: .leading) {
                                    Capsule().fill(.quaternary.opacity(0.5)).frame(height: 4)
                                    Capsule().fill(LinearGradient(colors: [colour.opacity(0.15), colour], startPoint: .leading, endPoint: .trailing)).frame(width: length + 8, height: 4)
                                    RaceCar(colour: colour).frame(width: 40, height: 14).offset(x: length, y: -2)
                                }
                                .frame(maxHeight: .infinity)
                                .animation(still ? nil : .timingCurve(0.3, 0, 0.15, 1, duration: 1.7).delay(Double(index) * 0.06), value: away)
                            }
                            .frame(height: 20)
                            Text(row.points).fontWeight(.semibold).monospacedDigit().frame(width: 38, alignment: .trailing)
                        }
                        .background { if isMine { RoundedRectangle(cornerRadius: 8).fill(colour.opacity(0.2)).padding(.horizontal, -8).padding(.vertical, -3) } }
                        .accessibilityElement(children: .ignore).accessibilityLabel("\(row.name), \(row.points) points")
                    }
                }
                .font(.callout)
            }
            .onAppear { away = true }
        }
    }
}

/// A Formula 1 car from the side, heading right.
struct RaceCar: View {
    let colour: Color
    var body: some View {
        Canvas { canvas, size in
            canvas.scaleBy(x: size.width / 80, y: size.height / 28)
            var body = Path()
            body.move(to: CGPoint(x: 5, y: 20)); body.addLine(to: CGPoint(x: 9, y: 11)); body.addQuadCurve(to: CGPoint(x: 32, y: 5), control: CGPoint(x: 22, y: 8)); body.addLine(to: CGPoint(x: 37, y: 11)); body.addLine(to: CGPoint(x: 49, y: 11))
            body.addQuadCurve(to: CGPoint(x: 77, y: 20), control: CGPoint(x: 66, y: 12)); body.addLine(to: CGPoint(x: 77, y: 22)); body.addLine(to: CGPoint(x: 5, y: 22)); body.closeSubpath()
            canvas.fill(body, with: .color(colour))
            canvas.fill(Path(roundedRect: CGRect(x: 1, y: 2, width: 10, height: 4), cornerRadius: 1), with: .color(colour)); canvas.fill(Path(CGRect(x: 5, y: 5, width: 3, height: 9)), with: .color(colour)) // rear wing
            canvas.fill(Path(roundedRect: CGRect(x: 70, y: 22, width: 10, height: 3), cornerRadius: 1), with: .color(colour)) // front wing
            canvas.fill(Path(ellipseIn: CGRect(x: 37, y: 4.5, width: 8, height: 8)), with: .color(Theme.marigold)) // helmet
            for x in [18.0, 62] {
                canvas.fill(Path(ellipseIn: CGRect(x: x - 7.5, y: 12.5, width: 15, height: 15)), with: .color(Color(hex: "1A1324")))
                canvas.stroke(Path(ellipseIn: CGRect(x: x - 7, y: 13, width: 14, height: 14)), with: .color(.white.opacity(0.35)), lineWidth: 1); canvas.fill(Path(ellipseIn: CGRect(x: x - 2.5, y: 17.5, width: 5, height: 5)), with: .color(.white.opacity(0.75)))
            }
        }
        .accessibilityHidden(true)
    }
}

struct WeekendView: View {
    @Environment(Store.self) private var store
    let weekend: F1Weekend
    var body: some View {
        let circuit = Circuit.named(weekend.circuit)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                TeamBadge(badge: Flags.url(weekend.country).map(Badge.flag) ?? .none, short: weekend.country, size: 46)
                VStack(alignment: .leading, spacing: 2) {
                    Text(weekend.name).font(.title2.weight(.semibold))
                    Text([circuit?.name ?? weekend.circuit, weekend.country].filter { !$0.isEmpty }.joined(separator: ", ")).foregroundStyle(.secondary)
                }
                Spacer()
                if let next = weekend.sessions.first(where: { $0.start > store.now }) {
                    VStack(alignment: .trailing, spacing: circuit == nil ? 2 : 5) {
                        if circuit == nil { Text(When.until(next.start, now: store.now)).font(.title2.weight(.semibold)).monospacedDigit() } else { Countdown(to: next.start) }
                        Text("to \(next.name)").foregroundStyle(.secondary)
                    }
                }
            }
            if let circuit {
                TrackView(circuit: circuit, cars: grid, height: 290).id(circuit)
                    .padding(16).background(LinearGradient(colors: [Color(hex: "2B4A3A"), Color(hex: "1C3329")], startPoint: .top, endPoint: .bottom), in: .rect(cornerRadius: 14))
                    .overlay(alignment: .bottomLeading) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("\((Double(circuit.length) / 1000).formatted(.number.precision(.fractionLength(1)))) km a lap").fontWeight(.semibold)
                            Text("First Grand Prix in \(String(circuit.firstRace))").opacity(0.75)
                        }
                        .font(.caption).foregroundStyle(Theme.cream).padding(14)
                    }
            } else { Divider() }
            SessionList(weekend: weekend)
        }
    }
    /// One car for each of the six drivers who lead the championship.
    private var grid: [String] {
        let colours = (store.data.f1Season?.value.drivers.rows ?? []).prefix(6).map { F1Team($0.detail)?.colour ?? "888888" }
        return colours.isEmpty ? ["F47600", "D40E1F", "00A894", "2B4C9B", "1868DB", "4C74D9"] : colours
    }
}

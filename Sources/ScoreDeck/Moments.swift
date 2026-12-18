import ScoreDeckCore
import ScoreDeckUI
import SwiftUI

extension Moment {
    var hasConfetti: Bool { [.six, .hundred, .goal, .bigScorer, .win].contains(kind) }
}

struct MomentBanner: View {
    let moment: Moment
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var arrived = false
    var body: some View {
        HStack(spacing: 10) {
            if moment.kind == .goal { Image(systemName: "soccerball").font(.title).symbolEffect(.bounce, value: arrived) }
            else if moment.sport != .cricket { Official(moment.sport, height: 44) }
            else { Umpire(signal: arrived ? Signal(moment.kind) : .ready, trigger: arrived ? 1 : 0, height: 44).padding(.top, 6).background(Theme.pink.gradient, in: .rect(cornerRadius: 12)).clipShape(.rect(cornerRadius: 12)) }
            VStack(alignment: .leading, spacing: 0) {
                Text(moment.title).font(.system(.headline, design: .rounded).weight(.bold))
                Text(moment.detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .glassOrMaterial(in: .capsule)
        .background { if moment.hasConfetti && !still { Confetti().frame(width: 460, height: 320).allowsHitTesting(false) } }
        .onAppear { arrived = true }
        .accessibilityElement(children: .combine)
    }
}

/// One short burst, drawn once and gone.
struct Confetti: View {
    @State private var start = Date.now
    private static let colours: [Color] = [Theme.pink, Theme.marigold, Theme.six, Theme.cream, Theme.field, Theme.sky]
    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let time = timeline.date.timeIntervalSince(start)
                guard time < 2 else { return }
                for index in 0..<46 {
                    // Fixed pseudo-random spread, so a piece keeps its path from frame to frame.
                    let a = Double((index * 73) % 97) / 97, b = Double((index * 41) % 89) / 89
                    let angle = a * 2 * .pi, speed = 90 + b * 170
                    let x = size.width / 2 + cos(angle) * speed * time * 0.9
                    let y = size.height / 2 + sin(angle) * speed * time * 0.7 + 130 * time * time
                    var piece = context
                    piece.opacity = max(0, 1 - time / 1.8)
                    piece.translateBy(x: x, y: y)
                    piece.rotate(by: .radians(angle + time * (4 + b * 6)))
                    piece.fill(Path(roundedRect: CGRect(x: -3.5, y: -2, width: 7, height: 4), cornerRadius: 1), with: .color(Self.colours[index % Self.colours.count]))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

extension View {
    /// Shows this match's latest moment over the corner of the view.
    func celebrates(_ match: String, _ store: Store) -> some View {
        overlay(alignment: .top) {
            if let moment = store.moment, moment.match == match {
                MomentBanner(moment: moment).padding(10).id(moment.id).transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.45, bounce: 0.35), value: store.moment)
    }
}

extension View {
    /// Glass on macOS 26 and later, where it exists. Sequoia gets the frosted material it has.
    @ViewBuilder func glassOrMaterial(in shape: some Shape) -> some View {
        if #available(macOS 26, *) { glassEffect(.regular, in: shape) } else { background(.regularMaterial, in: shape) }
    }
}

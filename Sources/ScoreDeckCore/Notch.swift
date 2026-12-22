import CoreGraphics
import Foundation

/// Moments waiting for their turn at the notch.
public struct MomentQueue: Sendable {
    private var waiting: [(moment: Moment, since: Date)] = []
    private var seen: Set<String> = []
    public init() {}
    public var isEmpty: Bool { waiting.isEmpty }

    public mutating func add(_ moments: [Moment], at now: Date) {
        for moment in moments where moment.corrects { if let place = waiting.firstIndex(where: { $0.moment.key == moment.key }) { waiting[place].moment = moment } }
        for moment in moments where !moment.corrects && seen.insert(moment.key).inserted { waiting.append((moment, now)) }
    }
    /// The next one to show, or nil when there is none or another island is open.
    public mutating func next(_ now: Date, blocked: Bool) -> Moment? {
        // A countdown nobody saw must not silence the feed's own news of the start.
        for (moment, _) in waiting where moment.until.map({ $0 <= now }) == true { seen.remove(moment.key) }
        waiting.removeAll { now.timeIntervalSince($0.since) > $0.moment.kind.patience || $0.moment.until.map { $0 <= now } == true }
        return blocked || waiting.isEmpty ? nil : waiting.removeFirst().moment
    }
}

/// How a moment grows out of the top of a screen, and whether another app's island is open there. Measured from the top left.
public struct NotchPlace: Equatable, Sendable {
    /// Height of the camera housing or island, which the moment surrounds and its contents stay below.
    public var top: CGFloat
    /// Width of what it grows from.
    public var width: CGFloat
    public var isBusy: Bool
    init(top: CGFloat, width: CGFloat, isBusy: Bool) { self.top = top; self.width = width; self.isBusy = isBusy }

    /// - Parameters:
    ///   - notch: the camera housing, or the menu bar's height and no width on a screen without one.
    ///   - islands: the other app's visible windows.
    public init(screen: CGRect, notch: CGSize, islands: [CGRect]) {
        // An island touches the top of the screen, or floats just under it, and covers the middle.
        let island = islands.filter { $0.minY - screen.minY < 16 && $0.minY >= screen.minY && $0.minX < screen.midX && $0.maxX > screen.midX }.max { $0.height < $1.height }
        let bottom = max(notch.height, (island?.maxY ?? screen.minY) - screen.minY)
        // Closed, it is as tall as the notch. Notices only make it wider.
        // With neither there is nothing to clear, so the contents start at the top edge.
        self.init(top: notch.width == 0 && island == nil ? 0 : bottom, width: max(notch.width, island?.width ?? 0), isBusy: bottom > notch.height + 12)
    }
}

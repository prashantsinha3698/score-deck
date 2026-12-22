import AppKit
import ScoreDeckCore
import ScoreDeckUI
import SwiftUI

/// Which moments appear at the notch.
enum NotchChoice: String, CaseIterable, Identifiable {
    case starts, breaks, injuries, wins
    case wickets, sixes, fours, milestones, partnerships, reviews, noBalls
    case goals, penalties, cards, substitutions, corners, extraTime
    case quarters, leadChanges, closeFinishes, overtimes, bigScorers
    case sessionStarts, leaders, yourDriver, pole, lastLaps, podium, titleRace
    var id: Self { self }
    static let groups: [(name: String, choices: [NotchChoice])] = [
        ("Any match", [.starts, .breaks, .injuries, .wins]),
        ("Cricket", [.wickets, .sixes, .fours, .milestones, .partnerships, .reviews, .noBalls]),
        ("Football", [.goals, .penalties, .cards, .substitutions, .corners, .extraTime]),
        ("Basketball", [.leadChanges, .closeFinishes, .overtimes, .quarters, .bigScorers]),
        ("Formula 1", [.sessionStarts, .leaders, .yourDriver, .pole, .lastLaps, .podium, .titleRace]),
    ]
    /// Nil for reminders and countdowns, which have their own settings.
    init?(_ kind: Moment.Kind) {
        switch kind {
        case .reminder, .countdown: return nil
        case .toss, .start, .resume: self = .starts
        case .pause: self = .breaks
        case .injury: self = .injuries
        case .win, .finish: self = .wins
        case .wicket: self = .wickets
        case .six: self = .sixes
        case .four: self = .fours
        case .fifty, .hundred, .fiveWickets: self = .milestones
        case .partnership, .teamTotal: self = .partnerships
        case .review: self = .reviews
        case .noBall: self = .noBalls
        case .goal, .penalty, .noGoal: self = .goals
        case .penaltyGiven, .penaltyMissed, .shootOut, .kick: self = .penalties
        case .yellow, .red: self = .cards
        case .substitution: self = .substitutions
        case .corner: self = .corners
        case .addedTime, .extraTime: self = .extraTime
        case .quarter: self = .quarters
        case .leadChange: self = .leadChanges
        case .closeFinish: self = .closeFinishes
        case .overtime: self = .overtimes
        case .bigScorer: self = .bigScorers
        case .lightsOut: self = .sessionStarts
        case .newLeader: self = .leaders
        case .position: self = .yourDriver
        case .pole: self = .pole
        case .lastLaps: self = .lastLaps
        case .chequered: self = .podium
        case .titleRace: self = .titleRace
        }
    }
    var name: String {
        switch self {
        case .starts: "Toss, start and restart"
        case .breaks: "Rain, breaks and delays"
        case .injuries: "Injuries"
        case .wins: "Wins and final results"
        case .wickets: "Wickets"
        case .sixes: "Sixes"
        case .fours: "Fours"
        case .milestones: "Fifties, hundreds and five-wicket hauls"
        case .partnerships: "Partnerships and team hundreds"
        case .reviews: "Umpire reviews"
        case .noBalls: "No-balls"
        case .goals: "Goals and goals ruled out"
        case .penalties: "Penalties given, missed and shoot-outs"
        case .cards: "Yellow and red cards"
        case .substitutions: "Substitutions"
        case .corners: "Corners"
        case .extraTime: "Added time and extra time"
        case .quarters: "End of each quarter"
        case .leadChanges: "Lead changes in the last five minutes"
        case .closeFinishes: "Three points or less with a minute to go"
        case .overtimes: "Overtime"
        case .bigScorers: "A player reaching 40, 50 or 60 points"
        case .sessionStarts: "Start of races and qualifying"
        case .leaders: "A new race leader"
        case .yourDriver: "Your driver gaining or losing places"
        case .pole: "Pole position"
        case .lastLaps: "Last five laps"
        case .podium: "Winner and podium"
        case .titleRace: "A new championship leader"
        }
    }
}

/// Grows moments out of the notch, one at a time.
/// Vorssaint may have its own island there, so this spreads out from behind it and waits while it is open.
@MainActor
final class NotchStage {
    /// Called with the match when someone clicks a moment.
    var onOpen: (Moment) -> Void = { _ in }
    private var queue = MomentQueue()
    private var current: NotchAppearance?
    private var player: Task<Void, Never>?
    private lazy var panel = NotchPanel()

    func play(_ moments: [Moment]) {
        if let current, let better = moments.last(where: { $0.corrects && $0.key == current.moment.key }) { current.moment = better }
        queue.add(moments, at: .now)
        guard player == nil, !queue.isEmpty else { return }
        player = Task { [weak self] in
            while let self, !self.queue.isEmpty {
                let place = Self.place()
                if let moment = self.queue.next(.now, blocked: place?.1.isBusy ?? true), let (screen, spot) = place { await self.show(moment, on: screen, at: spot) }
                else { try? await Task.sleep(for: .milliseconds(250)) }
            }
            self?.player = nil
        }
    }

    /// Shows samples one after another, each added as the last one leaves so none grows old in the queue.
    func preview(_ moments: [Moment]) {
        Task {
            for moment in moments {
                var moment = moment
                if moment.kind == .countdown { moment.until = .now + 10 }
                play([moment])
                try? await Task.sleep(for: .seconds(Self.length(moment) + 0.6))
            }
        }
    }
    private static func length(_ moment: Moment) -> TimeInterval {
        if let until = moment.until { return max(0, until.timeIntervalSinceNow) + 4 }
        // Time to read each line.
        return max(moment.kind.isBrief ? 4.2 : 5.8, Double(moment.lines.count) * 2.4)
    }

    private func show(_ moment: Moment, on screen: NSScreen, at place: NotchPlace) async {
        let stage = NotchAppearance(moment: moment, growsFrom: CGSize(width: place.width, height: place.top))
        let size = NotchCard.canvas
        panel.setFrame(NSRect(x: screen.frame.midX - size.width / 2, y: screen.frame.maxY - size.height, width: size.width, height: size.height), display: false)
        panel.contentView = ClickableHost(rootView: NotchCard(stage: stage) { [weak self] in stage.isShown = false; self?.onOpen(moment) })
        panel.orderFrontRegardless()
        stage.isShown = true
        current = stage
        var end = Date.now.addingTimeInterval(Self.length(moment)), playing = moment.id
        while Date.now < end, stage.isShown {
            try? await Task.sleep(for: .milliseconds(100))
            // Put right while it was open, so it plays again.
            if stage.moment.id != playing { playing = stage.moment.id; end = Date.now.addingTimeInterval(Self.length(stage.moment)) }
            // The other island opens on hover, so get out of its way at once.
            guard let (_, now) = Self.place(), !now.isBusy else { stage.isShown = false; break }
            // It may also widen for a notice. Make room on both sides.
            if now.width != stage.growsFrom.width { stage.growsFrom.width = now.width }
        }
        stage.isShown = false
        current = nil
        try? await Task.sleep(for: .milliseconds(450))
        panel.orderOut(nil)
        panel.contentView = nil // stops its animations
    }

    /// The screen with the notch if there is one, and where to hang on it.
    private static func place() -> (NSScreen, NotchPlace)? {
        guard let first = NSScreen.screens.first else { return nil }
        let screen = NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.main ?? first
        // Window lists measure down from the top of the first screen.
        let bounds = CGRect(x: screen.frame.minX, y: first.frame.maxY - screen.frame.maxY, width: screen.frame.width, height: screen.frame.height)
        let notch: CGSize = if screen.safeAreaInsets.top > 0, let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
            CGSize(width: screen.frame.width - left.width - right.width, height: screen.safeAreaInsets.top)
        } else { CGSize(width: 0, height: screen.frame.maxY - screen.visibleFrame.maxY) }
        return (screen, NotchPlace(screen: bounds, notch: notch, islands: islands()))
    }
    private static let islandApp: String = {
        #if DEBUG
        // Lets a stand-in play the other island, to test giving way to it.
        if let standIn = ProcessInfo.processInfo.environment["NOTCH_ISLAND_APP"] { return standIn }
        #endif
        return "com.vorssaint.utils"
    }()
    /// Sizes of Vorssaint's windows over the menu bar. macOS shares these without any permission.
    private static func islands() -> [CGRect] {
        let owners = Set(NSRunningApplication.runningApplications(withBundleIdentifier: islandApp).map(\.processIdentifier))
        guard !owners.isEmpty, let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[CFString: Any]] else { return [] }
        return windows.compactMap { window in
            guard let owner = window[kCGWindowOwnerPID] as? pid_t, owners.contains(owner), window[kCGWindowLayer] as? Int ?? 0 >= NSWindow.Level.statusBar.rawValue,
                  window[kCGWindowAlpha] as? Double ?? 0 > 0, let bounds = window[kCGWindowBounds] as? NSDictionary else { return nil }
            return CGRect(dictionaryRepresentation: bounds)
        }
    }
}

private final class NotchPanel: NSPanel {
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        // One below Vorssaint's island, so that always stays on top.
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
    }
    override var canBecomeKey: Bool { false }
    /// macOS would otherwise move it down below the menu bar.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}
private final class ClickableHost: NSHostingView<NotchCard> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor @Observable
final class NotchAppearance {
    var moment: Moment
    /// The notch, or the island around it.
    var growsFrom: CGSize
    var isShown = false
    init(moment: Moment, growsFrom: CGSize) { self.moment = moment; self.growsFrom = growsFrom }
}

/// The notch, stretched: a drawing on the left of the camera, what happened on the right, and one line below it.
///
///     drawing  |  camera  |  headline
///              who, how, the score
struct NotchCard: View {
    /// How far each part has opened, from 0 to 1.
    struct Opening { var wings = 0.0, drop = 0.0 }
    let stage: NotchAppearance
    /// Set to draw one frame for checking.
    var frozen: Double?
    var open: () -> Void = {}
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var start = Date.now
    @State private var opening: Opening
    @State private var glow = 0.0
    @State private var page = 0
    @State private var hasStarted = false

    /// Room for the card and its confetti.
    static let canvas = CGSize(width: 680, height: 290)
    /// Every moment has the same size, so the notch always opens the same way.
    static let width = 392.0
    /// How far it reaches below the camera.
    static let drop = 22.0
    private static let wing = CGSize(width: 57, height: 39)

    init(stage: NotchAppearance, frozen: Double? = nil, opening: Opening = .init(), open: @escaping () -> Void = {}) {
        self.stage = stage; self.frozen = frozen; self.open = open
        _opening = State(initialValue: opening)
        _glow = State(initialValue: frozen == nil ? 0 : opening.drop)
    }

    private var moment: Moment { stage.moment }
    private var hasNotch: Bool { stage.growsFrom.height > 0 }
    /// Wider only when the other island is too wide to leave room beside it.
    private var width: Double { max(Self.width, stage.growsFrom.width + 139) }
    private var height: Double { max(54, stage.growsFrom.height + Self.drop) }

    var body: some View {
        let shown = stage.isShown
        let closed = CGSize(width: max(40, stage.growsFrom.width - 16), height: max(0, stage.growsFrom.height - 4))
        let now = CGSize(width: closed.width + (width - closed.width) * opening.wings, height: closed.height + (height - closed.height) * opening.drop)
        let shape = NotchShape(corner: 10 + 10 * opening.drop, flare: 7 * min(1, opening.wings))
        ZStack(alignment: .top) {
            if shown, moment.cheers, !still, frozen == nil { Confetti().frame(width: Self.canvas.width, height: Self.canvas.height).offset(y: -30).allowsHitTesting(false) }
            Button(action: open) {
                ZStack(alignment: .top) {
                    shape.fill(.black)
                    content
                    // A light runs along the edge as it opens.
                    Capsule().fill(LinearGradient(colors: [.clear, colour, .clear], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(0, (width - 60) * opening.wings), height: 1.5).frame(maxHeight: .infinity, alignment: .bottom).opacity(glow)
                }
                .frame(width: max(0, now.width), height: max(0, now.height), alignment: .top)
                .clipShape(shape).contentShape(.rect)
            }
            .buttonStyle(.plain).disabled(!shown)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel([moment.title, moment.detail, moment.score].filter { !$0.isEmpty }.joined(separator: ", "))
            .accessibilityHint(moment.sport == .formula1 ? "Opens Formula 1" : "Opens the match").accessibilityAddTraits(.isButton)
        }
        .frame(width: Self.canvas.width, height: Self.canvas.height, alignment: .top)
        .onChange(of: shown, initial: true) { _, shown in if frozen == nil { move(shown) } }
        .onChange(of: moment.id) { start = .now; page = 0 }
        .animation(.spring(duration: 0.4, bounce: 0.15), value: stage.growsFrom.width)
        .environment(\.colorScheme, .dark)
    }

    /// The wings spread from behind the camera, then the edge drops to make room for the line. Closing runs the other way.
    private func move(_ shown: Bool) {
        let to = shown ? 1.0 : 0
        if still { withAnimation(.easeInOut(duration: 0.2)) { opening = Opening(wings: to, drop: to) }; return }
        withAnimation(shown ? .spring(duration: 0.5, bounce: 0.3) : .smooth(duration: 0.3).delay(0.1)) { opening.wings = to }
        withAnimation(shown ? .spring(duration: 0.45, bounce: 0.35).delay(0.14) : .smooth(duration: 0.2)) { opening.drop = to }
        guard shown else { return }
        withAnimation(.easeOut(duration: 0.3).delay(0.1)) { glow = 0.9 }
        withAnimation(.easeIn(duration: 0.9).delay(0.7)) { glow = 0 }
    }

    private var content: some View {
        // A countdown turns into the start of the match.
        let started = moment.kind == .countdown && (hasStarted || (frozen ?? 0) >= 10)
        // Centred in the space the camera or island leaves, and never against the edge.
        let side = (width + 14 - max(185, stage.growsFrom.width)) / 4
        let inwards = (width / 2 - side) * (1 - opening.wings) * 0.6, shown = min(1, max(0, opening.wings * 1.6 - 0.6))
        return ZStack {
            scene.frame(width: Self.wing.width, height: Self.wing.height)
                .scaleEffect(0.5 + 0.5 * opening.wings).opacity(shown).position(x: side + inwards, y: height / 2)
            Text(started ? moment.begins : moment.headline)
                .font(.system(size: 13, weight: .heavy, design: .rounded)).foregroundStyle(colour).multilineTextAlignment(.center).lineSpacing(-2).lineLimit(2).minimumScaleFactor(0.65).contentTransition(.opacity)
                .frame(width: Self.wing.width, height: Self.wing.height)
                .scaleEffect(0.5 + 0.5 * opening.wings).opacity(shown).position(x: width - side - inwards, y: height / 2)
            line.frame(width: width - 2 * side - Self.wing.width - 8, height: hasNotch ? Self.drop : 40).clipped()
                .opacity(min(1, max(0, opening.drop * 2 - 1))).position(x: width / 2, y: hasNotch ? height - Self.drop / 2 - 1.5 : height / 2)
        }
        .frame(width: width, height: height)
        .task {
            guard moment.kind == .countdown, let until = moment.until else { return }
            try? await Task.sleep(for: .seconds(max(0, until.timeIntervalSinceNow)))
            withAnimation(.easeOut(duration: 0.2)) { hasStarted = true }
        }
        .task {
            // Each line rolls up in its turn. A countdown has time to go round again.
            let count = moment.lines.count
            guard frozen == nil, hasNotch, count > 1 else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2.5))
                if moment.kind != .countdown, page == count - 1 { return }
                withAnimation(still ? .easeInOut(duration: 0.2) : .smooth(duration: 0.4)) { page += 1 }
            }
        }
    }
    @ViewBuilder private var line: some View {
        let lines = moment.lines
        if hasNotch {
            ZStack { if !lines.isEmpty { text(lines[page % lines.count], strong: page % lines.count == 0).id(page).transition(still ? .opacity : .push(from: .bottom)) } }
        } else {
            // No camera to go round, so there is room for two.
            VStack(spacing: 2) { ForEach(Array(lines.prefix(2).enumerated()), id: \.offset) { text($1, strong: $0 == 0) } }
        }
    }
    private func text(_ line: String, strong: Bool) -> some View {
        Text(line).font(.system(size: 11.5, weight: .semibold).monospacedDigit()).foregroundStyle(.white.opacity(strong ? 1 : 0.78)).lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    @ViewBuilder private var scene: some View {
        if let frozen { MomentScene(moment, time: frozen) }
        // A countdown follows the clock, so it is right even when it appears late. It is information, so it counts with Reduce Motion too.
        else if let until = moment.until { TimelineView(.animation) { MomentScene(moment, time: 10 + $0.date.timeIntervalSince(until)) } }
        else if still { MomentScene(moment, time: MomentScene.end) }
        // Starts once the card has opened.
        else { TimelineView(.animation) { MomentScene(moment, time: $0.date.timeIntervalSince(start) - 0.25) } }
    }
    private var colour: Color {
        switch moment.kind {
        case .wicket, .noBall, .red, .injury, .noGoal, .closeFinish: Theme.pink
        case .four, .corner, .fifty, .hundred, .win, .fiveWickets, .yellow, .countdown, .reminder, .toss, .teamTotal, .partnership, .addedTime, .extraTime, .penaltyGiven, .newLeader, .chequered, .titleRace, .overtime, .bigScorer: Theme.marigold
        case .six, .shootOut, .pole: Color(hex: "B99BFF")
        case .leadChange: Color(hex: "FF8650")
        case .goal, .penalty, .start, .resume, .substitution, .lightsOut: Color(hex: "4FCB94")
        case .pause, .finish, .lastLaps, .quarter: Color(hex: "8FBBFF")
        case .review, .kick, .position: moment.succeeded == true ? Color(hex: "4FCB94") : Theme.pink
        // Saved or missed, it is good news for someone.
        case .penaltyMissed: Theme.marigold
        }
    }
}

/// A notch: it curves out into the top edge of the screen, and its lower corners are round.
struct NotchShape: Shape {
    var corner: Double
    var flare: Double
    var animatableData: AnimatablePair<Double, Double> { get { .init(corner, flare) } set { corner = newValue.first; flare = newValue.second } }
    func path(in rect: CGRect) -> Path {
        let flare = min(flare, rect.width / 4, rect.height / 2), corner = min(corner, rect.height - flare, rect.width / 2 - flare)
        guard rect.height > 1, corner > 0 else { return Path() }
        let left = rect.minX + flare, right = rect.maxX - flare
        return Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addQuadCurve(to: CGPoint(x: left, y: rect.minY + flare), control: CGPoint(x: left, y: rect.minY))
            path.addArc(tangent1End: CGPoint(x: left, y: rect.maxY), tangent2End: CGPoint(x: right, y: rect.maxY), radius: corner)
            path.addArc(tangent1End: CGPoint(x: right, y: rect.maxY), tangent2End: CGPoint(x: right, y: rect.minY), radius: corner)
            path.addLine(to: CGPoint(x: right, y: rect.minY + flare))
            path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY), control: CGPoint(x: right, y: rect.minY))
            path.closeSubpath()
        }
    }
}

extension Moment {
    /// One of everything, for trying out the notch from Settings.
    static func samples(for match: String = "sample") -> [(name: String, moment: Moment)] {
        func make(_ name: String, _ kind: Kind, _ title: String, _ detail: String, _ score: String = "", football: Bool = false, f1: Bool = false, nba: Bool = false, cheers: Bool = false, change: (inout Moment) -> Void = { _ in }) -> (name: String, moment: Moment) {
            var moment = Moment(match: match, kind: kind, title: title, detail: detail, score: score, cheers: cheers)
            moment.sport = football ? .football : nba ? .basketball : f1 ? .formula1 : .cricket
            change(&moment)
            return (name, moment)
        }
        let game = "India v Sri Lanka", madrid = "Real Madrid 2–1 Osasuna"
        let wickets: [(String, Dismissal, String, String)] = [("Bowled", .bowled, "Pathum Nissanka is out for 42 off 51", "b Siraj"), ("Caught", .caught, "Kusal Mendis is out for 18 off 22", "c Gill b Bumrah"), ("LBW", .lbw, "Charith Asalanka is out for 30 off 41", "lbw b Jadeja"),
                                                      ("Run out", .runOut, "Dunith Wellalage is out for 9 off 12", "run out (Jadeja)"), ("Stumped", .stumped, "Dasun Shanaka is out for 24 off 30", "st †Rahul b Jadeja"),
                                                      ("Hit wicket", .hitWicket, "Dushmantha Chameera is out for a duck", "hit wicket b Siraj"), ("Out another way", .other, "Asitha Fernando is out for 3 off 5", "obstructing the field")]
        let pauses: [(String, Pause, String, String)] = [("Rain", .rain, "India 149/5", "29 overs"), ("Wet ground", .wetGround, "India 149/5", "29 overs"), ("Bad light", .badLight, "India 260/3", "71.3 overs"), ("Delay", .delay, "India 0/0", ""),
                                                 ("Drinks", .drinks, "India 112/0", "16 overs"), ("Lunch or tea", .lunch, "India 109/1", "29 overs"), ("Innings break", .innings, "India 397/8", "50 overs"), ("Stumps", .stumps, "India 312/4", "90 overs")]
        let before = [
            make("Reminder", .reminder, "Starts in 15 min", game, "3rd ODI · 2:00 PM"),
            make("Countdown, cricket", .countdown, "Get ready!", game, "3rd ODI · 2:00 PM"),
            make("Countdown, football", .countdown, "Get ready!", "Real Madrid v Osasuna", "La Liga · 1:30 AM", football: true),
            make("Toss", .toss, "The toss", "Sri Lanka won the toss and chose to field", game),
            make("Start, cricket", .start, "The chase begins", "Sri Lanka need 398 to win", game),
            make("Start, football", .start, "Kick-off!", "Real Madrid v Osasuna", football: true),
        ]
        let cricket = wickets.map { how in make(how.0, .wicket, "Wicket!", how.2, "\(how.3) · Sri Lanka 112/4", cheers: true) { $0.dismissal = how.1 } } + [
            make("Six", .six, "Six!", "Kohli hits a six off Hasaranga", "India 245/3", cheers: true),
            make("Four", .four, "Four!", "Kohli hits a four off Hasaranga", "India 249/3"),
            make("Fifty", .fifty, "Fifty!", "Shubman Gill is on 51 off 48 balls", "India 160/1"),
            make("Hundred", .hundred, "100 up!", "Virat Kohli is on 101 off 88 balls", "India 251/3", cheers: true),
            make("Five wickets", .fiveWickets, "Five wickets!", "Kuldeep Yadav has 5 for 42", "Sri Lanka 198/9", cheers: true) { $0.figure = "5" },
            make("Partnership", .partnership, "100 partnership", "Rohit Sharma 61, Shubman Gill 40", "89 balls · India 100/0") { $0.figure = "100" },
            make("Team hundred", .teamTotal, "300 up!", "India reach 300 in 37.4 overs") { $0.figure = "300" },
            make("Review won", .review, "Review successful", "India reviewed against P Rathnayake", "Over 13.6 · Sri Lanka 93/4") { $0.succeeded = true },
            make("Review lost", .review, "Review unsuccessful", "Sri Lanka reviewed against RG Sharma", "Over 33.4 · India 262/2") { $0.succeeded = false },
            make("No-ball", .noBall, "No-ball!", "Madushanka bowls a no-ball, plus 4 runs", "India 256/3"),
        ]
        let football = [
            make("Goal", .goal, "Goal!", "Jude Bellingham scores for Real Madrid", "34' · \(madrid)", football: true, cheers: true),
            make("Goal ruled out", .noGoal, "No goal!", "Osasuna's goal does not count", madrid, football: true),
            make("Penalty given", .penaltyGiven, "Penalty!", "Awarded to Real Madrid", "Given away by Clément Lenglet · 68'", football: true),
            make("Penalty scored", .penalty, "Penalty scored!", "Kylian Mbappé scores for Real Madrid", "61' · \(madrid)", football: true, cheers: true),
            make("Penalty saved", .penaltyMissed, "Penalty saved!", "Ante Budimir's penalty is saved", "Osasuna · 70'", football: true) { $0.succeeded = true },
            make("Penalty missed", .penaltyMissed, "Penalty missed!", "Vinícius Júnior misses the penalty", "Real Madrid · 70'", football: true) { $0.succeeded = false },
            make("Yellow card", .yellow, "Yellow card", "Aurélien Tchouaméni (14) is booked", "Real Madrid · 39'", football: true),
            make("Red card", .red, "Red card!", "Antonio Rüdiger (22) is sent off", "Second booking · Real Madrid · 90+4'", football: true),
            make("Substitution", .substitution, "Substitution", "On: Brahim Díaz (21)", "Off: Kylian Mbappé (10) · Real Madrid 78'", football: true),
            make("Injury", .injury, "Injury", "Ferland Mendy is hurt", "Real Madrid · 82'", football: true),
            make("Corner", .corner, "Corner", "Real Madrid win a corner", madrid, football: true),
            make("Half-time", .pause, "Half-time", madrid, football: true) { $0.pause = .halfTime },
            make("Added time", .addedTime, "Added time", "4 minutes to play", madrid, football: true) { $0.figure = "+4" },
            make("Extra time", .extraTime, "Extra time", "Real Madrid 1–1 Osasuna", "Two halves of 15 minutes", football: true) { $0.figure = "+30" },
            make("Shoot-out", .shootOut, "Penalty shoot-out", "Real Madrid 1–1 Osasuna", "Five kicks each, then sudden death", football: true),
            make("Shoot-out kick", .kick, "Scored!", "Antonio Rüdiger, Real Madrid", "Penalties: Osasuna 2–4 Real Madrid", football: true) { $0.succeeded = true; $0.kicks = ([true, false, true, false], [true, true, true, false, true]) },
            make("Full time", .finish, "Full time", madrid, football: true),
        ]
        let close = "Celtics 108–107 Lakers"
        let basketball = [
            make("Tip-off", .start, "Tip-off!", "Celtics v Lakers", "NBA", nba: true),
            make("End of quarter", .quarter, "End of 1st quarter", "Celtics 31–28 Lakers", nba: true) { $0.figure = "Q1" },
            make("Lead change", .leadChange, "Lead change!", "Celtics lead by 1", "Q4 2:14 · \(close)", nba: true, cheers: true) { $0.figure = "+1" },
            make("Close finish", .closeFinish, "Close finish!", close, "24.6 sec left", nba: true) { $0.figure = "24.6" },
            make("Overtime", .overtime, "Overtime!", "Celtics 110–110 Lakers", "Five more minutes", nba: true) { $0.figure = "+5" },
            make("50 points", .bigScorer, "50 points!", "Jayson Tatum has 51 for Celtics", "Celtics 118–112 Lakers", nba: true, cheers: true) { $0.figure = "50" },
            make("Final score", .finish, "Final score", "Celtics 121–118 Lakers", "After overtime", nba: true),
        ]
        let race = "Abu Dhabi Grand Prix"
        let formula1 = [
            make("Countdown, race", .countdown, "Get ready!", race, "Race · 6:30 PM", f1: true) { $0.begins = "Formation\nlap!" },
            make("Race start", .lightsOut, "Lights out!", "The race has started", race, f1: true),
            make("Qualifying start", .lightsOut, "Green light!", "Qualifying has started", race, f1: true) { $0.succeeded = true },
            make("New leader", .newLeader, "New leader!", "Norris takes the lead", "Verstappen is second · Lap 12", f1: true),
            make("Driver moves up", .position, "Up to 3rd", "Hamilton moves up to third", "Lap 24 · Norris leads", f1: true) { $0.succeeded = true; $0.figure = "3" },
            make("Driver drops", .position, "Down to 11th", "Hamilton drops to 11th", "Lap 25 · Norris leads", f1: true) { $0.succeeded = false; $0.figure = "11" },
            make("Pole position", .pole, "Pole!", "Norris takes pole position", "Verstappen 2nd · Piastri 3rd", f1: true),
            make("Last laps", .lastLaps, "5 laps to go", "Norris leads, Verstappen is second", race, f1: true) { $0.figure = "5" },
            make("Race winner", .chequered, "Winner!", "Verstappen wins the \(race)", "Piastri 2nd · Antonelli 3rd", f1: true, cheers: true),
            make("Title race", .titleRace, "Title race", "Norris leads the championship", "12 points ahead of Verstappen", f1: true),
        ]
        return before + cricket + pauses.map { why in make(why.0, .pause, why.1.title, why.2, why.3) { $0.pause = why.1 } } + football
            + [make("Win", .win, "India win!", "India won by 6 wickets with 47 balls left", cheers: true)] + basketball + formula1
    }
}

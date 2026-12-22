import Foundation

/// Something worth showing for a few seconds, on the match and at the notch.
public struct Moment: Identifiable, Equatable, Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        // Before and around play
        case reminder, countdown, toss, start, pause, resume, finish, win
        // Cricket
        case four, six, noBall, wicket, fifty, hundred, fiveWickets, partnership, teamTotal, review
        // Football
        case goal, noGoal, penalty, penaltyGiven, penaltyMissed, corner, yellow, red, substitution, addedTime, extraTime, shootOut, kick
        // Both
        case injury
        // Basketball
        case quarter, leadChange, closeFinish, overtime, bigScorer
        // Formula 1
        case lightsOut, newLeader, position, pole, lastLaps, chequered, titleRace
        /// Frequent events stay for a shorter time.
        public var isBrief: Bool { [.four, .noBall, .corner, .partnership, .teamTotal, .position].contains(self) }
        /// How long one may wait for its turn. An old moment is worse than a missed one, but a goal is worth a longer wait.
        public var patience: TimeInterval {
            switch self {
            case .goal, .noGoal, .wicket, .red, .penalty, .penaltyGiven, .penaltyMissed, .kick, .shootOut, .win, .finish, .pause, .start, .hundred, .injury, .lightsOut, .pole, .chequered, .closeFinish, .overtime, .bigScorer: 30
            case .reminder, .titleRace: 120
            default: 12
            }
        }
    }
    /// Why play has stopped.
    public enum Pause: String, CaseIterable, Sendable {
        case rain, wetGround, badLight, delay, drinks, lunch, tea, dinner, innings, stumps, halfTime
        /// Reads the feed's own words: "Rain", "Wet Ground", "Innings Break", "Bad Light".
        public init?(_ text: String) {
            let text = text.lowercased()
            func has(_ words: String...) -> Bool { words.contains(where: text.contains) }
            if has("rain") { self = .rain } else if has("wet ", "outfield") { self = .wetGround } else if has("light") { self = .badLight }
            else if has("drinks") { self = .drinks } else if has("lunch") { self = .lunch } else if has("dinner") { self = .dinner }
            else if text.trimmingCharacters(in: .whitespaces) == "tea" || has("tea break") { self = .tea }
            else if has("innings break", "interval") { self = .innings } else if has("stumps") { self = .stumps } else if has("halftime", "half time", "half-time") { self = .halfTime }
            else if has("delay", "suspend", "stopped", "reduced", "interrupt") { self = .delay } else { return nil }
        }
        public var title: String {
            switch self {
            case .rain: "Rain stops play"
            case .wetGround: "Wet ground"
            case .badLight: "Bad light stops play"
            case .delay: "Play held up"
            case .drinks: "Drinks break"
            case .lunch: "Lunch"
            case .tea: "Tea"
            case .dinner: "Dinner"
            case .innings: "Innings break"
            case .stumps: "Stumps"
            case .halfTime: "Half-time"
            }
        }
    }
    public enum Dismissal: String, CaseIterable, Sendable {
        case bowled, caught, lbw, runOut, stumped, hitWicket, other
        /// Reads a scorecard's "c Rathnayake b Chameera".
        public init(_ text: String) {
            let text = text.lowercased()
            self = text.hasPrefix("b ") ? .bowled : text.hasPrefix("c ") ? .caught : text.hasPrefix("lbw") ? .lbw : text.hasPrefix("run out") ? .runOut : text.hasPrefix("st ") ? .stumped : text.hasPrefix("hit wicket") ? .hitWicket : .other
        }
    }
    public let id = UUID()
    public var match: String
    public var kind: Kind
    public var title: String
    public var detail: String
    /// The score after it, such as "India 361/5".
    public var score = ""
    public var dismissal: Dismissal?
    public var pause: Pause?
    /// A review won or lost, or a penalty scored or not.
    public var succeeded: Bool?
    /// A short number for the drawing, such as "300" or "+4".
    public var figure = ""
    /// A shoot-out so far: true for each penalty scored.
    public var kicks: (home: [Bool], away: [Bool]) = ([], [])
    /// When a countdown reaches zero.
    public var until: Date?
    public var sport = Sport.cricket
    public var isFootball: Bool { sport == .football }
    /// What a countdown turns into at zero, on two lines.
    public var begins = "Match\nbegins!"
    /// Good for a team the user follows, or a big hit in a match without one.
    public var cheers = false
    /// Puts right one already announced, such as a catch first given as bowled. It has the same key.
    public var corrects = false
    /// Names the event itself, so a feed that repeats it does not show it twice.
    public var key: String
    public init(match: String, kind: Kind, title: String, detail: String, score: String = "", dismissal: Dismissal? = nil, cheers: Bool = false, key: String = UUID().uuidString) {
        self.match = match; self.kind = kind; self.title = title; self.detail = detail
        self.score = score; self.dismissal = dismissal; self.cheers = cheers; self.key = key
    }

    public static func == (a: Moment, b: Moment) -> Bool { a.id == b.id }

    /// The one to show where there is room for only one. The rest are for the notch alone.
    public static func main(_ moments: [Moment]) -> Moment? {
        let order: [Kind] = [.win, .hundred, .fifty, .bigScorer, .overtime, .goal, .penalty, .leadChange, .wicket, .six, .four]
        return order.lazy.compactMap { kind in moments.last { $0.kind == kind } }.first
    }

    /// Everything that happened between two readings of a scorecard, in order.
    public static func all(_ old: CricketCard, _ new: CricketCard, match: String, mine: Mine) -> [Moment] {
        // One followed team has friends and rivals. With two, neither gets the confetti.
        let followed = new.teams.filter(mine.has), hasSide = followed.count == 1
        var moments = before(old, new, match: match)
        for now in new.innings {
            guard let before = old.innings.first(where: { $0.number == now.number }) else { continue }
            let ours = followed.isEmpty || (hasSide && mine.has(now.team)), theirs = hasSide && !ours, score = "\(now.team) \(now.runs)/\(now.wickets)"
            // The feed sends a wicket's ball and its scorecard line up to several seconds apart, in either order.
            // The line says who and how, so that is the one to wait for.
            // Until it does it can be empty or still read "not out", though the figures beside it already count the wicket.
            func isGone(_ batter: CricketCard.Batter) -> Bool { batter.out && !["", "out", "not out"].contains(batter.dismissal) && !batter.dismissal.hasPrefix("retired") }
            func place(_ batter: CricketCard.Batter) -> Int { now.falls.firstIndex { $0.name == batter.player.name } ?? .max }
            func was(_ batter: CricketCard.Batter) -> CricketCard.Batter? { before.batters.first { $0.id == batter.id && isGone($0) } }
            let gone = now.batters.filter { batter in isGone(batter) && was(batter).map { Dismissal($0.dismissal) != Dismissal(batter.dismissal) } != false }
            // Ball numbers start with the innings.
            let last = old.balls.last?.id ?? .max
            for ball in new.balls where ball.id / 10_000_000 == now.number {
                // A ball can also be corrected a moment later, such as one run becoming a no-ball.
                let was = old.balls.first { $0.id == ball.id }
                guard was == nil ? ball.id > last : was?.kind != ball.kind || was?.label != ball.label else { continue }
                // The feed writes "Hasaranga to Kohli", which reads as if the bowler hit it, so name whoever did it first.
                let people = ball.text.components(separatedBy: ",")[0].components(separatedBy: " to "), bowler = people[0]
                func shot(_ runs: String) -> String { people.count > 1 ? "\(people.dropFirst().joined(separator: " to ")) hits a \(runs) off \(bowler)" : "\(now.team) hit a \(runs)" }
                func hit(_ kind: Kind, _ title: String, _ detail: String, cheers: Bool = false) { moments.append(Moment(match: match, kind: kind, title: title, detail: detail, score: score, cheers: cheers, key: "\(match)-\(kind.rawValue)-\(ball.id)")) }
                if ball.kind == .six { hit(.six, "Six!", shot("six"), cheers: ours) }
                else if ball.kind == .four { hit(.four, "Four!", shot("four")) }
                else if ball.label == "4LB" { hit(.four, "Four leg byes", people.count > 1 ? "The ball reaches the rope off \(people[1])'s pads" : "\(now.team) get four leg byes") }
                else if ball.label == "4B" { hit(.four, "Four byes", "Nobody touches it, and \(now.team) get four") }
                else if ball.label.hasPrefix("NB") {
                    let extra = Int(ball.label.dropFirst(3)) ?? 0
                    hit(.noBall, "No-ball!", "\(bowler.isEmpty ? "The bowler" : bowler) bowls a no-ball" + (extra == 0 ? "" : ", plus \(extra) \(extra == 1 ? "run" : "runs")"))
                }
            }
            for batter in gone.sorted(by: { place($0) < place($1) }) {
                var moment = Moment(match: match, kind: .wicket, title: "Wicket!", detail: "\(batter.player.name) is out for \(batter.runs == 0 ? "a duck" : "\(batter.runs) off \(batter.balls)")", score: "\(batter.dismissal) · \(score)",
                                    dismissal: Dismissal(batter.dismissal), cheers: theirs, key: "\(match)-\(now.number)-\(batter.id)-out")
                moment.corrects = was(batter) != nil
                moments.append(moment)
            }
            for bowler in now.bowlers where bowler.wickets >= 5 && (before.bowlers.first { $0.id == bowler.id }?.wickets ?? 0) < 5 {
                var moment = Moment(match: match, kind: .fiveWickets, title: "Five wickets!", detail: "\(bowler.player.name) has \(bowler.wickets) for \(bowler.runs)", score: score, cheers: theirs, key: "\(match)-\(now.number)-\(bowler.id)-five")
                moment.figure = "5"
                moments.append(moment)
            }
            for batter in now.batters {
                let previous = before.batters.first { $0.id == batter.id }?.runs ?? 0, mark = batter.runs / 50 * 50
                guard mark > previous / 50 * 50 else { continue }
                moments.append(Moment(match: match, kind: mark == 50 ? .fifty : .hundred, title: mark == 50 ? "Fifty!" : "\(mark) up!", detail: "\(batter.player.name) is on \(batter.runs) off \(batter.balls) balls",
                                      score: score, cheers: ours && mark >= 100, key: "\(match)-\(now.number)-\(batter.id)-\(mark)"))
            }
        }
        moments += notes(old, new, match: match)
        if old.state == .playing, new.state == .over {
            if hasSide, let winner = new.winner ?? new.teams.first(where: { new.summary.hasPrefix("\($0) won ") }), mine.has(winner) {
                moments.append(Moment(match: match, kind: .win, title: "\(winner) win!", detail: new.summary, cheers: true, key: "\(match)-end"))
            } else {
                let end = "\(new.phase) \(new.summary)".lowercased()
                let title = end.contains("abandon") ? "Match abandoned" : end.contains("no result") ? "No result" : end.contains("drawn") ? "Match drawn" : end.contains("tied") ? "Match tied" : "Match over"
                moments.append(Moment(match: match, kind: .finish, title: title, detail: new.summary, key: "\(match)-end"))
            }
        }
        return moments
    }

    /// The toss, the first ball of each innings, and play stopping or starting again.
    private static func before(_ old: CricketCard, _ new: CricketCard, match: String) -> [Moment] {
        var moments: [Moment] = []
        let sides = new.teams.joined(separator: " v ")
        if !old.summary.contains("won the toss"), new.summary.contains("won the toss"), new.innings.allSatisfy({ $0.overs == 0 }) {
            moments.append(Moment(match: match, kind: .toss, title: "The toss", detail: new.summary, score: sides, key: "\(match)-toss"))
        }
        if new.state == .playing, new.phase != old.phase, old.state == .playing {
            if let pause = Pause(new.phase) {
                let current = new.innings.last
                moments.append(stop(pause, match: match, score: current.map { "\($0.team) \($0.runs)/\($0.wickets)" } ?? sides, overs: current.map { Innings.text(overs: $0.overs) }, key: current.map { "\($0.runs)/\($0.wickets)" } ?? "0"))
            } else if new.phase == "Live", let was = Pause(old.phase), was != .innings {
                moments.append(Moment(match: match, kind: .resume, title: "Play resumes", detail: new.innings.last.map { "\($0.team) \($0.runs)/\($0.wickets)" } ?? sides, score: sides))
            }
        }
        if let first = new.balls.last, first.id / 10_000_000 > (old.balls.last?.id ?? 0) / 10_000_000, let innings = new.innings.first(where: { $0.number == first.id / 10_000_000 }), innings.overs < 2 {
            if innings.number == 1 { moments.append(Moment(match: match, kind: .start, title: "Play begins!", detail: sides, score: "\(innings.team) to bat", key: "\(match)-start")) }
            else { moments.append(Moment(match: match, kind: .start, title: innings.target > 0 ? "The chase begins" : "New innings", detail: innings.target > 0 ? "\(innings.team) need \(innings.target) to win" : "\(innings.team) to bat", score: sides, key: "\(match)-start-\(innings.number)")) }
        }
        return moments
    }
    private static func stop(_ pause: Pause, match: String, score: String, overs: String?, key: String) -> Moment {
        var moment = Moment(match: match, kind: .pause, title: pause.title, detail: score, score: overs.map { "\($0) overs" } ?? "", key: "\(match)-\(pause.rawValue)-\(key)")
        moment.pause = pause
        return moment
    }

    /// The scorer's notes say who reviewed, who retired hurt and why play stopped.
    private static func notes(_ old: CricketCard, _ new: CricketCard, match: String) -> [Moment] {
        guard let before = old.notes, let after = new.notes, new.state != .over else { return [] }
        let known = Set(before.map(\.id)), score = new.innings.last { $0.overs > 0 }.map { "\($0.team) \($0.runs)/\($0.wickets)" } ?? ""
        return after.filter { !known.contains($0.id) }.compactMap { note in
            let text = note.text, key = "\(match)-note-\(note.id)"
            if let found = text.wholeMatch(of: /Over ([\d.]+): Review by (.+?) \((Batting|Bowling)\).*Batter - (.+?) \((.+)\)/) {
                let (_, over, side, role, batter, outcome) = found.output, won = outcome.hasPrefix("Upheld")
                var moment = Moment(match: match, kind: .review, title: won ? "Review successful" : outcome.localizedCaseInsensitiveContains("umpires call") || outcome.localizedCaseInsensitiveContains("umpire's call") ? "Umpire's call" : "Review unsuccessful",
                                    detail: role == "Batting" ? "\(batter) reviewed for \(side)" : "\(side) reviewed against \(batter)", score: "Over \(over) · \(score)", key: key)
                moment.succeeded = won
                return moment
            }
            if let found = text.prefixMatch(of: /\d+\w+ Wicket: (\d+) runs in (\d+) balls \((.+), Ex \d+\)/) {
                var moment = Moment(match: match, kind: .partnership, title: "\(found.output.1) partnership", detail: String(found.output.3), score: "\(found.output.2) balls · \(score)", key: key)
                moment.figure = String(found.output.1)
                return moment
            }
            if let found = text.prefixMatch(of: /(.+?): (\d+) runs in ([\d.]+) overs/), let runs = Int(found.output.2) {
                guard runs % 100 == 0, new.teams.contains(String(found.output.1)) else { return nil }
                var moment = Moment(match: match, kind: .teamTotal, title: "\(runs) up!", detail: "\(found.output.1) reach \(runs) in \(ESPNProvider.overs(String(found.output.3))) overs", key: key)
                moment.figure = String(runs)
                return moment
            }
            if let found = text.prefixMatch(of: /(.+?) retired (hurt|ill)/) {
                return Moment(match: match, kind: .injury, title: "Retired \(found.output.2)", detail: "\(found.output.1) leaves the field", score: score, key: key)
            }
            // "Drinks: India - 112/0 in 16.0 overs (RG Sharma 69, Shubman Gill 42)"
            if let found = text.prefixMatch(of: /([A-Za-z ]+?)\s*:\s*(.+?)\s*-\s*(\d+\/\d+)(?: in ([\d.]+) overs)?/), let pause = Pause(String(found.output.1)) {
                return stop(pause, match: match, score: "\(found.output.2) \(found.output.3)", overs: found.output.4.map { ESPNProvider.overs(String($0)) }, key: String(found.output.3))
            }
            // "Toss delayed due to wet outfield", "Match reduced to 45 overs per side"
            if text.count < 90, text.localizedCaseInsensitiveContains("delayed") || text.localizedCaseInsensitiveContains("reduced"), let pause = Pause(text) {
                var moment = stop(pause, match: match, score: text, overs: nil, key: note.id)
                moment.title = text.localizedCaseInsensitiveContains("reduced") ? "Match shortened" : "Start delayed"
                return moment
            }
            return nil
        }
    }

    public static func all(_ old: FootballCard, _ new: FootballCard, match: String, mine: Mine) -> [Moment] {
        let hasSide = mine.has(new.home) != mine.has(new.away)
        let score = "\(new.home.name) \(new.home.score ?? 0)–\(new.away.score ?? 0) \(new.away.name)"
        var moments: [Moment] = []
        func add(_ kind: Kind, _ title: String, _ detail: String, _ note: String = "", cheers: Bool = false, key: String, change: (inout Moment) -> Void = { _ in }) {
            var moment = Moment(match: match, kind: kind, title: title, detail: detail, score: note, cheers: cheers, key: "\(match)-\(key)")
            moment.sport = .football
            change(&moment)
            moments.append(moment)
        }
        func team(_ isHome: Bool?) -> String { isHome.map { $0 ? new.home.name : new.away.name } ?? "" }
        func line(_ parts: String...) -> String { parts.filter { !$0.isEmpty }.joined(separator: " · ") }

        for (before, now, isHome) in [(old.home, new.home, true), (old.away, new.away, false)] {
            let ours = hasSide && mine.has(now)
            /// "Brahim Díaz (21)"
            func named(_ player: String) -> String { now.players.first { $0.name == player && !$0.number.isEmpty }.map { "\(player) (\($0.number))" } ?? player }
            if let was = before.score, let goals = now.score, goals > was {
                // The side an own goal is listed under varies, so accept either.
                let scored = new.events.filter { $0.isGoal && !old.events.contains($0) && ($0.kind == "own_goal" || $0.isHome == isHome) }.suffix(goals - was)
                for number in (was + 1)...goals {
                    let index = scored.startIndex + number - was - 1, event = scored.indices.contains(index) ? scored[index] : nil
                    add(event?.kind == "penalty" ? .penalty : .goal, event?.kind == "penalty" ? "Penalty scored!" : event?.kind == "own_goal" ? "Own goal!" : "Goal!",
                        event.map { $0.kind == "own_goal" ? "\($0.player) scores an own goal" : "\($0.player) scores for \(now.name)" } ?? "\(now.name) score", line(event?.clock ?? "", score), cheers: ours, key: "goal-\(now.id)-\(number)-\(event?.player ?? "")-\(event?.clock ?? "")")
                }
            } else if let was = before.score, let goals = now.score, goals < was, new.state == .playing {
                // Usually a video review, but the feed does not say so.
                add(.noGoal, "No goal!", "\(now.name)'s goal does not count", score, key: "nogoal-\(now.id)-\(goals)-\(new.clock)")
            }
            if let was = before.figures["wonCorners"].flatMap(Int.init), let corners = now.figures["wonCorners"].flatMap(Int.init), corners > was {
                add(.corner, "Corner", "\(now.name) win a corner", score, key: "corner-\(now.id)-\(corners)")
            }
            // The minute of a booking can be corrected later, so go by the player.
            let fresh = new.events.filter { event in event.isHome == isHome && !event.player.isEmpty && !old.events.contains { $0.kind == event.kind && $0.player == event.player && $0.isHome == isHome } }
            for event in fresh where event.kind == "yellow_card" { add(.yellow, "Yellow card", "\(named(event.player)) is booked", line(now.name, event.clock), key: "yellow-\(now.id)-\(event.player)") }
            for event in fresh where event.isRed {
                let second = event.kind == "second_yellow" || new.events.contains { $0.kind == "yellow_card" && $0.player == event.player && $0.isHome == isHome }
                add(.red, "Red card!", "\(named(event.player)) is sent off", line(second ? "Second booking" : "", now.name, event.clock), key: "red-\(now.id)-\(event.player)")
            }
            // Changes made together share one card.
            let changes = fresh.filter { $0.kind == "substitution" }
            if let first = changes.first {
                let off = changes.compactMap(\.other)
                add(.substitution, changes.count == 1 ? "Substitution" : "\(changes.count) substitutions", "On: " + changes.map { changes.count == 1 ? named($0.player) : $0.player }.joined(separator: ", "),
                    line(off.isEmpty ? "" : "Off: " + off.map { off.count == 1 ? named($0) : $0 }.joined(separator: ", ") + (first.injured == true && changes.count == 1 ? ", injured" : ""), changes.count == 1 ? "\(now.name) \(first.clock)" : first.clock),
                    key: "sub-\(now.id)-\(changes.map(\.player).joined(separator: ","))")
            }
        }

        if let before = old.notices {
            let known = Set(before.map(\.id))
            for notice in new.notices ?? [] where !known.contains(notice.id) {
                let side = team(notice.isHome), key = "\(notice.kind.rawValue)-\(notice.id)"
                switch notice.kind {
                case .kickOff: add(.start, "Kick-off!", "\(new.home.name) v \(new.away.name)", key: "start")
                case .halfTime: add(.pause, "Half-time", score, key: key) { $0.pause = .halfTime }
                case .secondHalf: add(.resume, "Second half", score, key: key)
                case .extraTime: add(.extraTime, "Extra time", score, "Two halves of 15 minutes", key: key) { $0.figure = "+30" }
                case .extraHalfTime: add(.pause, "Half-time in extra time", score, key: key) { $0.pause = .halfTime }
                case .extraSecondHalf: add(.resume, "Last 15 minutes", score, "Second half of extra time", key: key)
                case .shootOut: add(.shootOut, "Penalty shoot-out", score, "Five kicks each, then sudden death", key: key)
                case .injury: add(.injury, "Injury", notice.about.isEmpty ? "Play has stopped" : "\(notice.about) is hurt", line(side, notice.clock), key: key)
                case .drinks: add(.pause, "Drinks break", score, notice.clock, key: key) { $0.pause = .drinks }
                case .delay: add(.pause, "Play has stopped", score, notice.clock, key: key) { $0.pause = .delay }
                case .penaltyGiven: add(.penaltyGiven, "Penalty!", side.isEmpty ? "Given away by \(notice.about)" : "Awarded to \(side)", line(side.isEmpty ? "" : "Given away by \(notice.about)", notice.clock), key: key)
                case .penaltyMissed, .penaltySaved: add(.penaltyMissed, notice.kind == .penaltySaved ? "Penalty saved!" : "Penalty missed!", notice.about.isEmpty ? score : notice.kind == .penaltySaved ? "\(notice.about)'s penalty is saved" : "\(notice.about) misses the penalty", line(side, notice.clock), key: key) { $0.succeeded = notice.kind == .penaltySaved }
                case .addedTime: add(.addedTime, "Added time", "\(notice.about) \(notice.about == "1" ? "minute" : "minutes") to play", score, key: "added-\(notice.clock.prefix { $0.isNumber })") { $0.figure = "+\(notice.about)" }
                }
            }
        }
        // Smaller competitions send no announcement, but the clock shows it.
        if new.state == .playing, new.clock.contains("+"), !old.clock.contains("+"), !new.isHalfTime {
            let minute = String(new.clock.prefix { $0.isNumber })
            add(.addedTime, "Added time", "Past \(minute) minutes", score, key: "added-\(minute)") { $0.figure = "+" }
        }

        if let was = old.kicks, let kicks = new.kicks, kicks.count > was.count {
            for (index, kick) in kicks.enumerated() where !was.contains(where: { $0.isHome == kick.isHome && $0.number == kick.number }) {
                let sofar = kicks[...index], home = sofar.filter(\.isHome).map(\.scored), away = sofar.filter { !$0.isHome }.map(\.scored)
                add(.kick, kick.scored ? "Scored!" : "Not scored!", "\(kick.player), \(team(kick.isHome))", "Penalties: \(new.home.name) \(home.count { $0 })–\(away.count { $0 }) \(new.away.name)", key: "kick-\(kick.isHome)-\(kick.number)") {
                    $0.succeeded = kick.scored; $0.kicks = (home, away)
                }
            }
        }

        if old.state == .playing, new.state == .over {
            if let home = new.home.score, let away = new.away.score {
                let kicks = new.shootOutScore, ahead = kicks.map { $0.home - $0.away } ?? (home - away)
                let (winner, loser) = ahead > 0 ? (new.home, new.away) : (new.away, new.home)
                let penalties = kicks.map { "\(max($0.home, $0.away))–\(min($0.home, $0.away)) on penalties" }
                if hasSide, ahead != 0, mine.has(winner) {
                    add(.win, "\(winner.name) win!", "\(winner.score ?? 0)–\(loser.score ?? 0) against \(loser.name)", penalties ?? "", cheers: true, key: "end")
                } else { add(.finish, "Full time", score, penalties.map { "\(winner.name) win \($0)" } ?? "", key: "end") }
            }
        }
        return moments
    }
}

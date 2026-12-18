import Foundation

/// A coming match, for reminders, the countdown and the calendar.
public struct Fixture: Identifiable, Hashable, Sendable {
    public var id: String
    /// "India v Sri Lanka"
    public var title: String
    /// "3rd ODI", "La Liga"
    public var event: String
    public var place: String
    public var start: Date
    public var end: Date
    public var isAllDay = false
    public var sport = Sport.cricket
    /// How the feed will name the start, so a countdown and the feed do not both announce it.
    var startKey: String { begins == Self.formation ? "\(id)-formation" : "\(id)-start" }
    /// What a countdown to it turns into at zero.
    var begins = "Match\nbegins!"
    private static let formation = "Formation\nlap!"

    public init?(_ item: BoardItem) {
        switch item {
        case .cricket(let match):
            guard !match.ended, match.teams.count == 2 else { return nil }
            id = match.id; title = match.teams.map(\.name).joined(separator: " v "); event = match.title; place = match.venue; start = match.start
            // A Test fills its days, so it goes in the calendar without hours.
            isAllDay = match.format == .test
            end = match.start.addingTimeInterval(isAllDay ? 4 * 86400 : match.format.playLength)
        case .football(let score):
            let match = score.match
            guard match.phase == .scheduled, match.timeConfirmed else { return nil }
            id = match.id; title = "\(match.home.name) v \(match.away.name)"; event = match.competition; place = ""; start = match.kickoff; end = match.kickoff.addingTimeInterval(2 * 3600); sport = .football
        case .game(let score):
            let game = score.game
            guard game.phase == .scheduled, game.timeConfirmed else { return nil }
            id = game.id; title = "\(game.home.nick) v \(game.away.nick)"; event = Catalogue.entry(game.league)?.name ?? ""; place = game.venue; start = game.start; end = game.start.addingTimeInterval(2.5 * 3600); sport = .basketball; begins = "Tip\noff!"
        case .session(let session):
            id = session.match; sport = .formula1; begins = session.hasLaps ? Self.formation : "Under\nway!"; title = session.meetingName; event = session.name; place = session.circuit; start = session.start; end = session.end
        }
    }
}

extension Board {
    /// The coming matches with a known start time, from everything followed with reminders on.
    public var fixtures: [Fixture] {
        let cricket = cricketMatches.filter { data.covering($0).contains(where: \.follow.reminders) }.map(BoardItem.cricket)
        let football = data.allFootball.filter { $0.match.kickoff > now && data.covering($0.match).contains(where: \.follow.reminders) }.map { BoardItem.football(score($0.match, fetched: $0.fetched)) }
        let games = allGames.filter { $0.game.start > now && data.covering($0.game).contains(where: \.follow.reminders) }.map(BoardItem.game)
        return (cricket + football + games).compactMap(Fixture.init).filter { $0.start > now }.sorted { $0.start < $1.start }
    }

    /// Everything to remind about: matches, and the Formula 1 sessions that count.
    public var events: [Fixture] {
        guard data.following.contains(where: { $0.entry.sport == .formula1 && $0.follow.reminders }) else { return fixtures }
        let sessions = (data.f1Sessions?.value ?? []).filter { $0.counts && $0.start > now }.compactMap { Fixture(.session($0)) }
        return (fixtures + sessions).sorted { $0.start < $1.start }
    }

    /// The feed says this match will not start on time, or that it already has.
    func startIsOff(_ id: String) -> Bool {
        if let card = data.cricketCards?[id]?.value {
            return card.state != .before || Moment.Pause(card.phase) != nil || card.phase.localizedCaseInsensitiveContains("postponed") || (card.notes ?? []).contains { $0.text.localizedCaseInsensitiveContains("delayed") }
        }
        if let card = data.footballCards?[id]?.value { return card.state != .before || ["postponed", "delay", "abandoned"].contains(where: card.phase.lowercased().contains) }
        if let game = data.game(id)?.value { return game.phase != .scheduled }
        if let card = data.f1Live?.value, card.session.match == id { return card.state != .before }
        return false
    }
    /// A reminder for every event that starts within `lead`.
    public func reminders(lead: TimeInterval) -> [Moment] {
        events.filter { $0.start.timeIntervalSince(now) <= lead && $0.start.timeIntervalSince(now) > 45 && !startIsOff($0.id) }.map { fixture in
            let minutes = Int((fixture.start.timeIntervalSince(now) / 60).rounded())
            var moment = Moment(match: fixture.id, kind: .reminder, title: minutes >= 60 && minutes % 60 == 0 ? "Starts in \(minutes / 60) hr" : "Starts in \(max(1, minutes)) min", detail: fixture.title, score: "\(fixture.event) · \(When.time(fixture.start))",
                                key: "\(fixture.id)-reminder-\(Int(fixture.start.timeIntervalSince1970))")
            moment.sport = fixture.sport
            return moment
        }
    }
    /// Ten seconds to go, for events starting within `soon`.
    public func countdowns(soon: TimeInterval) -> [Moment] {
        events.filter { $0.start.timeIntervalSince(now) <= soon && !startIsOff($0.id) }.map { fixture in
            // Shares its key with the feed's own news of the start, so that is not announced twice.
            var moment = Moment(match: fixture.id, kind: .countdown, title: "Get ready!", detail: fixture.title, score: "\(fixture.event) · \(When.time(fixture.start))", key: fixture.startKey)
            moment.until = fixture.start
            moment.begins = fixture.begins
            moment.sport = fixture.sport
            return moment
        }
    }
}

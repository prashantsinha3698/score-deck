import Foundation
import ScoreDeckCore

/// The store's view of the board, kept current by its clock.
extension Store {
    private var board: Board { Board(data, now: now) }
    var cricketMatches: [CricketMatch] { board.cricketMatches }
    var cricketOn: [CricketMatch] { board.cricketOn }
    func isLive(_ match: CricketMatch) -> Bool { board.isLive(match) }
    func isDelayed(_ match: CricketMatch) -> Bool { board.isDelayed(match) }
    func footballScore(_ id: String) -> FootballScore? { board.footballScore(id) }
    var footballOn: [FootballScore] { board.footballOn }
    var footballNext: [FootballScore] { board.footballNext }
    var footballResults: [FootballScore] { board.footballResults }
    var otherFootball: [FootballScore] { board.otherFootball }
    var weekends: [F1Weekend] { board.weekends }
    var nextWeekend: F1Weekend? { board.nextWeekend }
    var onNow: [BoardItem] { board.onNow }
    func matches(of entry: CatalogueEntry) -> [BoardItem] { board.matches(of: entry) }
    func isOn(_ item: BoardItem) -> Bool { board.isOn(item) }
    func isNext(_ item: BoardItem) -> Bool { board.isNext(item) }
    func isLive(_ item: BoardItem) -> Bool { switch item { case .cricket(let match): isLive(match); case .football(let score): score.isLive; case .session: false } }
    func upcoming(_ limit: Int) -> [BoardItem] { board.upcoming(limit) }
    func results(_ limit: Int) -> [BoardItem] { board.results(limit) }

    var menuBarText: String? {
        func text(_ match: CricketMatch) -> String? {
            guard isLive(match) || isDelayed(match), let batting = match.batting else { return nil }
            return "\(match.teams[batting.teamIndex].short) \(batting.score) (\(batting.oversText))\(isLive(match) ? "" : " delayed")"
        }
        func text(_ score: FootballScore) -> String? {
            guard score.isLive, let home = score.home, let away = score.away else { return nil }
            return "\(score.match.home.short) \(home)–\(away) \(score.match.away.short)"
        }
        if let moment { return "\(moment.title) \(moment.isFootball ? footballOn.first { $0.id == moment.match }.flatMap(text) ?? "" : cricketOn.first { $0.id == moment.match }.flatMap(text) ?? "")".trimmingCharacters(in: .whitespaces) }
        return onNow.lazy.compactMap { item in switch item { case .cricket(let match): text(match); case .football(let score): text(score); case .session: nil } }.first
    }
}

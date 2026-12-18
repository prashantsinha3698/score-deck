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
    func gameScore(_ id: String) -> GameScore? { board.gameScore(id) }
    var games: [GameScore] { board.games }
    var allGames: [GameScore] { board.allGames }
    var gamesOn: [GameScore] { board.gamesOn }
    var weekends: [F1Weekend] { board.weekends }
    var nextWeekend: F1Weekend? { board.nextWeekend }
    var onNow: [BoardItem] { board.onNow }
    func matches(of entry: CatalogueEntry) -> [BoardItem] { board.matches(of: entry) }
    func isOn(_ item: BoardItem) -> Bool { board.isOn(item) }
    func isNext(_ item: BoardItem) -> Bool { board.isNext(item) }
    func isLive(_ item: BoardItem) -> Bool { switch item { case .cricket(let match): isLive(match); case .football(let score): score.isLive; case .game(let score): score.isLive; case .session: false } }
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
        func text(_ score: GameScore) -> String? {
            guard score.isLive, let home = score.game.home.score, let away = score.game.away.score else { return nil }
            return "\(score.game.home.short) \(home)–\(away) \(score.game.away.short)"
        }
        func words(_ item: BoardItem) -> String? { switch item { case .cricket(let match): text(match); case .football(let score): text(score); case .game(let score): text(score); case .session: nil } }
        if let moment { return "\(moment.title) \(onNow.first { $0.id == moment.match }.flatMap(words) ?? "")".trimmingCharacters(in: .whitespaces) }
        return onNow.lazy.compactMap(words).first
    }
}

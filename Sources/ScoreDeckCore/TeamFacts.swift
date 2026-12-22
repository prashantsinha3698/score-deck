import Foundation

/// What the My team widget says about a team beside its matches.
public struct TeamFacts: Sendable {
    public struct Place: Hashable, Sendable, Identifiable { public var name: String, place: Int; public var id: String { name } }
    public let entry: CatalogueEntry
    /// Its next few matches, or Formula 1 sessions without the winter tests.
    public let next: [BoardItem]
    /// The last five results, oldest first.
    public let form: [Outcome]
    public let stars: [Honours.Stars]
    /// Where it stands: "Test 4", "La Liga 2".
    public let places: [Place]
    public let tournament: Tournament?

    /// The team with this id, or the first one followed. Nil when it is no longer followed.
    public init?(_ data: AppData, id: String?, now: Date) {
        let followed = data.following.map(\.entry)
        guard let entry = id == nil ? followed.first(where: { $0.kind == .team }) ?? followed.first : followed.first(where: { $0.id == id }) else { return nil }
        self.entry = entry
        let data = WidgetChoice(only: [entry.id]).applied(to: data.allowingForESPNSwitch)
        let board = Board(data, now: now), matches = board.matches(of: entry)
        next = Array(matches.filter(board.isNext).prefix(6))
        form = Array(matches.reversed().compactMap { $0.outcome(for: entry) }.prefix(5).reversed())
        stars = data.honours.stars(of: entry)
        tournament = Tournament.next(for: entry, now)
        if entry.isNation {
            places = data.ranks(of: entry).compactMap { rank in rank.row.map { Place(name: rank.kind.name, place: $0.place) } }
        } else if entry.isFootballNation {
            let group = data.group(of: entry, now)?.table
            places = group?.rows.first { data.isMine($0.team) }.map { [Place(name: group?.name ?? "", place: $0.position)] } ?? []
        } else if entry.kind == .team, let row = WidgetTable(data)?.rows.first(where: \.isMine) {
            let league = entry.league.flatMap(Catalogue.entry)
            // "Indian Premier League" would not fit.
            places = [Place(name: entry.sport == .formula1 ? "Teams" : entry.group ?? league.map { $0.name.count > 12 ? $0.short : $0.name } ?? "", place: row.position)]
        } else { places = [] }
    }
}

/// One thing to look forward to, and how long is left.
public struct CountdownBoard: Sendable {
    public enum Goal: String, Sendable { case match, tournament }
    public let now: Date
    public let item: BoardItem?
    public let tournament: Tournament?
    /// The followed country the tournament was chosen for.
    public let country: CatalogueEntry?

    public init(_ data: AppData, now: Date, goal: Goal = .match, only: String? = nil) {
        self.now = now
        let next = data.following.filter { only == nil || $0.id == only }.compactMap { following in Tournament.next(for: following.entry, now).map { (following.entry, $0) } }
            .filter { $0.1.start != nil }.min { $0.1.start! < $1.1.start! }
        let board = WidgetBoard(data, now: now, choice: WidgetChoice(only: only.map { [$0] }))
        // In Formula 1 the race is what people wait for, not practice or a winter test.
        let race = data.following.contains { $0.entry.sport == .formula1 && (only == nil ? $0.follow.overview : $0.id == only) } ? data.f1Sessions?.value.first { !$0.cancelled && !$0.isTesting && $0.hasLaps && $0.start > now } : nil
        let coming = board.next.filter { if case .session = $0 { false } else { true } } + (race.map { [.session($0)] } ?? [])
        let match = board.on.first ?? coming.min { $0.date < $1.date }
        // Clubs have no tournament to wait for, and a team between seasons has no match, so each stands in for the other.
        let wantsTournament = (goal == .tournament && next != nil) || match == nil
        tournament = wantsTournament ? next?.1 : nil
        country = wantsTournament ? next?.0 : nil
        item = wantsTournament && next != nil ? nil : match
    }
    /// Days alone matter for a tournament, because its first ball has no time yet.
    public var target: Date? { item?.date ?? tournament?.start }
    public var isOn: Bool { target.map { $0 <= now } ?? false }
    public var days: Int { tournament?.days(now) ?? target.map { max(0, Int($0.timeIntervalSince(now)) / 86400) } ?? 0 }
    public var hours: Int { target.map { max(0, Int($0.timeIntervalSince(now)) / 3600 % 24) } ?? 0 }

    /// Minutes left in the last hour, counted up so that it never says 0 before the start.
    public var minutes: Int { target.map { max(1, Int(($0.timeIntervalSince(now) / 60).rounded(.up))) } ?? 0 }

    /// Every full hour before the start, every ten minutes of the last hour, the start itself and midnight.
    public static func moments(_ board: CountdownBoard) -> [Date] {
        let now = board.now, day = now.addingTimeInterval(86400)
        var dates = [Calendar.ist.startOfDay(for: day)]
        if board.item != nil, let target = board.target, target > now {
            let first = target.timeIntervalSince(now).truncatingRemainder(dividingBy: 3600)
            // A second late, so that only whole hours are counted.
            dates += (0..<24).map { now.addingTimeInterval(first + Double($0) * 3600 + 1) } + (1...5).map { target.addingTimeInterval(Double($0) * -600) } + [target]
        }
        return [now] + Set(dates).filter { $0 > now && $0 <= day }.sorted()
    }
}

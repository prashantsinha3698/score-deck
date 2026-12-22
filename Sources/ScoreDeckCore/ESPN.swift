import Foundation

/// Reads the public feeds behind ESPN's own site. They are free and need no key, but they are undocumented and
/// ESPN's terms do not allow automated access, so the user can turn this source off.
public struct ESPNProvider: Sendable {
    let http: any HTTPFetching
    public init(http: any HTTPFetching) { self.http = http }
    static let site = "https://site.api.espn.com/apis/site/v2/sports/"

    public func summary(_ ref: ESPNRef) async throws -> JSON {
        try JSON(await http.get(URL(string: "\(Self.site)\(ref.sport.rawValue)/\(ref.league)/summary?event=\(ref.event)")!, headers: [:]))
    }
    public func find(_ match: CricketMatch) async throws -> ESPNRef {
        for day in Self.cricketDays(match.start) {
            let data = try await http.get(URL(string: "\(Self.site)cricket/scorepanel?dates=\(day)")!, headers: [:])
            if let ref = Self.find(match, in: try JSON(data)) { return ref }
        }
        throw FetchError.notFound
    }
    public func find(_ match: FootballMatch) async throws -> ESPNRef {
        let data = try await http.get(URL(string: "\(Self.site)soccer/all/scoreboard?limit=300&dates=\(Self.day(match.kickoff))")!, headers: [:])
        guard let ref = Self.find(match, in: try JSON(data)) else { throw FetchError.notFound }
        return ref
    }
    public func season(player: String) async throws -> FootballSeason {
        guard player.allSatisfy(\.isNumber), let url = URL(string: "https://site.web.api.espn.com/apis/common/v3/sports/soccer/athletes/\(player)/overview") else { throw FetchError.notFound }
        return Self.parseSeason(try JSON(await http.get(url, headers: [:])))
    }
    public func birthday(cricketer id: String) async throws -> DateComponents? {
        guard id.allSatisfy(\.isNumber), let url = URL(string: "https://site.web.api.espn.com/apis/common/v3/sports/cricket/athletes/\(id)") else { return nil }
        return Self.parseBirthday(try JSON(await http.get(url, headers: [:])))
    }
    /// Every squad member's birthday as "2003-03-23", by player. A club is listed only under its own league.
    public func birthdays(team id: String, in ref: ESPNRef) async throws -> [String: String] {
        let league = Catalogue.club(espn: id)?.league.flatMap { Publishers.espn[$0] } ?? ref.league
        guard league != "all", let url = URL(string: "\(Self.site)soccer/\(league)/teams/\(id)/roster") else { return [:] }
        return Self.parseBirthdays(try JSON(await http.get(url, headers: [:])))
    }
    static func parseBirthdays(_ root: JSON) -> [String: String] {
        Dictionary(root["athletes"].array.compactMap { row in row["id"].string.flatMap { id in row["dateOfBirth"].string.map { (id, String($0.prefix(10))) } } }, uniquingKeysWith: { $1 })
    }
    /// Written as day/month/year.
    static func parseBirthday(_ root: JSON) -> DateComponents? {
        let parts = (root["athlete"]["displayDOB"].string ?? "").split(separator: "/").compactMap { Int($0) }
        return parts.count == 3 ? DateComponents(year: parts[2], month: parts[1], day: parts[0]) : nil
    }
    /// ESPN groups cricket by the date at the ground. A late start in UTC may be the next morning in Australia, and an early one the evening before in the West Indies.
    static func cricketDays(_ start: Date) -> [String] {
        [start, start.addingTimeInterval(Calendar.utc.component(.hour, from: start) >= 12 ? 43200 : -43200)].map { day($0, in: "UTC") }
    }
    /// ESPN groups football by the date in New York.
    public static func day(_ date: Date, in zone: String = "America/New_York") -> String {
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(identifier: zone)!
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d%02d%02d", c.year!, c.month!, c.day!)
    }

    // MARK: Finding a match

    static func start(_ event: JSON) -> Date? {
        guard let text = event["date"].string else { return nil }
        return Dates.iso(text) ?? Dates.iso(text.replacing("Z", with: ":00Z")) // "2026-12-16T08:30Z"
    }
    /// A side plays one match at a time, so one exact team name near the same start time is enough.
    static func find(_ match: CricketMatch, in panel: JSON) -> ESPNRef? {
        // ESPN adds "(Men)" or "(NPL)" to some names. Men and women can play the same day, so "(Women)" counts.
        func plain(_ name: String) -> String { Catalogue.plain(name.replacing("(Women)", with: "Women").replacing(/\s*\(.*\)/, with: "")) }
        let names = Set(match.teams.map { plain($0.name) })
        for group in panel["scores"].array {
            guard let league = group["leagues"][0]["id"].string else { continue }
            for event in group["events"].array {
                guard let id = event["id"].string, let start = start(event), abs(start.timeIntervalSince(match.start)) < 3 * 3600 else { continue }
                let teams = event["competitions"][0]["competitors"].array.compactMap { $0["team"]["displayName"].string.map(plain) }
                if teams.contains(where: names.contains) { return ESPNRef(sport: .cricket, league: league, event: id) }
            }
        }
        return nil
    }
    static func find(_ match: FootballMatch, in board: JSON) -> ESPNRef? {
        let clubs = Set([match.home, match.away].compactMap { Catalogue.club($0)?.espn }), names = Set([match.home, match.away].map { Catalogue.plain($0.name) })
        for event in board["events"].array {
            guard let id = event["id"].string, let start = start(event), abs(start.timeIntervalSince(match.kickoff)) < 3 * 3600 else { continue }
            let teams = event["competitions"][0]["competitors"].array.map { $0["team"] }
            if teams.contains(where: { clubs.contains($0["id"].string ?? "") || names.contains(Catalogue.plain($0["displayName"].string ?? "")) }) { return ESPNRef(sport: .soccer, league: "all", event: id) }
        }
        return nil
    }

    // MARK: A club's cup ties

    public func cups(_ club: CatalogueEntry) async throws -> [FootballMatch] {
        guard let id = club.espn else { return [] }
        let path = "\(Self.site)soccer/all/teams/\(id)/schedule"
        // Without the question it lists what has been played.
        let played = try JSON(await http.get(URL(string: path)!, headers: [:])), coming = try JSON(await http.get(URL(string: path + "?fixture=true")!, headers: [:]))
        return Self.cups(played) + Self.cups(coming)
    }
    /// The competitions football-data.org covers. Those matches are listed already.
    private static let covered: Set = ["eng.1", "esp.1", "ger.1", "ita.1", "fra.1", "ned.1", "por.1", "eng.2", "bra.1", "uefa.champions"]
    private static let cupNames = ["esp.copa_del_rey": "Copa del Rey", "esp.super_cup": "Spanish Super Cup", "eng.fa": "FA Cup", "eng.league_cup": "League Cup", "eng.charity": "Community Shield", "ger.dfb_pokal": "DFB-Pokal", "ger.super_cup": "German Super Cup",
                                   "ita.coppa_italia": "Coppa Italia", "ita.super_cup": "Italian Super Cup", "fra.coupe_de_france": "Coupe de France", "fra.super_cup": "French Super Cup", "ned.cup": "KNVB Cup", "por.taca.portugal": "Taça de Portugal",
                                   "uefa.europa": "Europa League", "uefa.europa.conf": "Conference League", "uefa.super_cup": "UEFA Super Cup", "fifa.cwc": "Club World Cup", "club.friendly": "Friendly"]
    static func cups(_ schedule: JSON) -> [FootballMatch] {
        schedule["events"].array.compactMap { event in
            let slug = event["league"]["slug"].string ?? "", game = event["competitions"][0]
            guard !covered.contains(slug), let id = event["id"].string, let kickoff = start(event) else { return nil }
            func side(_ place: String) -> JSON { game["competitors"].array.first { $0["homeAway"].string == place } ?? .null }
            func team(_ side: JSON) -> FootballTeam? {
                let team = side["team"]
                return team["displayName"].string.map { FootballTeam(name: $0, short: team["abbreviation"].string ?? String($0.prefix(3)).uppercased(), image: team["logos"][0]["href"].string.flatMap(URL.init), key: team["id"].string.map { "espn-\($0)" }) }
            }
            guard let home = team(side("home")), let away = team(side("away")) else { return nil }
            let status = game["status"]["type"], isOver = status["state"].string == "post"
            let phase: FootballMatch.Phase = isOver ? (status["completed"].bool ? .finished : .postponed) : .scheduled
            func goals(_ side: JSON) -> Int? { phase == .finished ? side["score"]["value"].int ?? side["score"].int : nil }
            func pens(_ side: JSON) -> Int? { phase == .finished && status["name"].string == "STATUS_FINAL_PEN" ? side["score"]["shootoutScore"].int ?? side["shootoutScore"].int : nil }
            // "2026-27 Spanish Copa del Rey"
            let season = (event["season"]["displayName"].string ?? "").replacing(/^[\d\-\/ ]+/, with: "")
            return FootballMatch(id: "espn-\(id)", competition: cupNames[slug] ?? nationsCup(slug) ?? (season.isEmpty ? "Cup" : season), kickoff: kickoff, timeConfirmed: event["timeValid"].bool, phase: phase, home: home, away: away, homeScore: goals(side("home")), awayScore: goals(side("away")), source: .espn,
                                 cup: slug, homePens: pens(side("home")), awayPens: pens(side("away")))
        }
    }

    // MARK: A cricket league's table

    /// Empty when the season is over, because ESPN then takes the table away.
    public func table(_ league: CatalogueEntry) async throws -> [CricketRow] {
        guard let id = league.espn, let url = URL(string: "https://site.api.espn.com/apis/v2/sports/cricket/\(id)/standings") else { return [] }
        return Self.table(try JSON(await http.get(url, headers: [:])))
    }
    static func table(_ root: JSON) -> [CricketRow] {
        root["children"].array.flatMap { $0["standings"]["entries"].array }.compactMap { entry -> (Int, CricketRow)? in
            let team = entry["team"], stats = Dictionary(entry["stats"].array.compactMap { stat in stat["name"].string.map { ($0.lowercased(), stat["value"].int ?? 0) } }, uniquingKeysWith: { $1 })
            guard let name = team["displayName"].string else { return nil }
            var row = CricketRow(team: name, short: team["abbreviation"].string ?? String(name.prefix(3)).uppercased(), played: stats["matchesplayed"] ?? 0, won: stats["matcheswon"] ?? 0, lost: stats["matcheslost"] ?? 0, tied: stats["matchestied"] ?? 0, noResult: stats["noresult"] ?? 0)
            row.total = stats["matchpoints"]
            row.image = team["logos"][0]["href"].string.flatMap(URL.init)
            return (stats["rank"] ?? .max, row)
        }.sorted { ($0.0, $0.1.team) < ($1.0, $1.1.team) }.map(\.1)
    }

    // MARK: Cricket scorecard

    private static func figures(_ stats: JSON) -> [String: String] {
        var all: [String: String] = [:]
        for category in stats["categories"].array {
            for stat in category["stats"].array { if let name = stat["name"].string { all[name] = stat["displayValue"].string ?? "" } }
        }
        return all
    }
    /// The feed counts a finished over as "9.6"; cricket writes that as 10.
    static func overs(_ text: String) -> String { text.hasSuffix(".6") ? String((Int(text.dropLast(2)) ?? 0) + 1) : text.hasSuffix(".0") ? String(text.dropLast(2)) : text }

    /// The summary comes abbreviated: "Sri Lanka won toss & fielded", "India won by 6 wkts (47b rem)".
    static func plain(_ text: String) -> String {
        text.replacing("won toss & fielded", with: "won the toss and chose to field").replacing("won toss & batted", with: "won the toss and chose to bat")
            .replacing("wkts", with: "wickets").replacing(/\bwkt\b/, with: "wicket").replacing(/\((\d+)b rem\)/) { "with \($0.output.1) balls left" }
    }
    static func photo(_ player: JSON) -> URL? {
        guard let href = player["headshot"]["href"].string, !href.contains("default-player"), let path = URL(string: href)?.path(), path.hasPrefix("/i/headshots/") else { return nil }
        return URL(string: "https://a.espncdn.com/combiner/i?img=\(path)&w=240&h=240&scale=crop")
    }

    /// How a scorer writes the ball: 0, 1, 4, 6, W, WD, 2WD, NB, NB+4, 1B, 4LB.
    static func delivery(_ ball: JSON) -> (CricketCard.Ball.Kind, String) {
        let over = ball["over"], text = (ball["shortText"].string ?? "").lowercased()
        let total = ball["scoreValue"].int ?? 0
        func count(_ key: String, _ word: String) -> Int { max(over[key].int ?? 0, text.contains(word) ? 1 : 0) }
        let noBall = count("noBall", "no ball"), wide = count("wide", "wide"), legByes = count("legByes", "leg bye")
        if ball["dismissal"]["dismissal"].bool || text.hasSuffix(", out") { return (.wicket, total > 0 ? "W+\(total)" : "W") }
        if noBall > 0 { return (.extra, total > 1 ? "NB+\(total - 1)" : "NB") }
        if wide > 0 { return (.extra, max(total, wide) > 1 ? "\(max(total, wide))WD" : "WD") }
        if legByes > 0 { return (.extra, "\(max(total, legByes))LB") }
        if let byes = over["byes"].int, byes > 0 { return (.extra, "\(max(total, byes))B") }
        if text.contains("six") || total == 6 { return (.six, "6") }
        if text.contains("four") { return (.four, "4") }
        return total == 0 ? (.dot, "0") : (.runs, "\(total)")
    }

    static func agree(_ label: String, _ how: String) -> Bool {
        let kinds: [String: Moment.Dismissal] = ["bowled": .bowled, "b": .bowled, "c": .caught, "lbw": .lbw, "run out": .runOut, "st": .stumped, "hit wicket": .hitWicket], label = label.lowercased()
        if label == "not out" || how == "not out" { return label == how }
        return kinds[label].map { $0 == Moment.Dismissal(how) } ?? true
    }

    public static func cricket(_ root: JSON) throws -> CricketCard {
        let header = root["header"], game = header["competitions"][0]
        guard let event = header["id"].string, let state = game["status"]["type"]["state"].string.flatMap(MatchState.init) else { throw FetchError.badData }
        let sides = game["competitors"].array
        let teams = sides.compactMap { $0["team"]["displayName"].string }
        guard teams.count == 2 else { throw FetchError.badData }

        struct Line { var player: CricketCard.Player; var active: String; var period: Int; var order: Int; var stats: [String: String]; var how: String }
        var lines: [Line] = [], squad: [CricketCard.Player] = []
        for roster in root["rosters"].array {
            let team = roster["team"]["displayName"].string ?? ""
            for entry in roster["roster"].array {
                let person = entry["athlete"]
                guard let id = person["id"].string, let name = person["displayName"].string else { continue }
                let role = person["position"]["name"].string ?? ""
                let player = CricketCard.Player(id: id, name: name, photo: photo(person), role: role == "Unknown" ? "" : role,
                                                styles: person["style"].array.compactMap { $0["description"].string }, team: team, isCaptain: entry["captain"].bool)
                squad.append(player)
                let active = entry["active"].bool ? entry["activeName"].string ?? "" : ""
                for period in entry["linescores"].array {
                    for line in period["linescores"].array {
                        let details = line["statistics"]["batting"]["outDetails"]
                        var how = details["shortText"].string?.replacing("&dagger;", with: "†").replacing("&amp;", with: "&").trimmingCharacters(in: .whitespaces) ?? ""
                        // The label beside it says "c" or "bowled". While the two differ, the scorer is still filling it in.
                        if !how.isEmpty, let label = details["dismissalCard"].string, !Self.agree(label, how) { how = "" }
                        lines.append(Line(player: player, active: active, period: period["period"].int ?? 0, order: line["order"].int ?? 0, stats: figures(line["statistics"]), how: how))
                    }
                }
            }
        }
        func number(_ line: Line, _ key: String) -> Int { line.stats[key].flatMap(Int.init) ?? 0 }

        var innings: [CricketCard.Innings] = []
        for side in sides {
            guard let team = side["team"]["displayName"].string else { continue }
            for score in side["linescores"].array where score["isBatting"].bool {
                let period = score["period"].int ?? 0, totals = figures(score["statistics"])
                let current = state == .playing && score["isCurrent"].bool
                let batters = lines.filter { $0.player.team == team && $0.period == period && $0.stats["batted"] == "1" }
                    .sorted { (number($0, "battingPosition"), $0.order) < (number($1, "battingPosition"), $1.order) }
                    .map { line in
                        let out = number(line, "outs") > 0
                        let atCrease = current && !out && ["striker", "non-striker"].contains(line.active)
                        return CricketCard.Batter(player: line.player, runs: number(line, "runs"), balls: number(line, "ballsFaced"), fours: number(line, "fours"), sixes: number(line, "sixes"),
                                                  strikeRate: line.stats["strikeRate"] ?? "", out: out, dismissal: out ? (line.how.isEmpty ? "out" : line.how) : "not out", onStrike: atCrease && line.active == "striker", atCrease: atCrease)
                    }
                let bowlers = lines.filter { $0.player.team != team && $0.period == period && (number($0, "balls") > 0 || number($0, "conceded") > 0) }
                    .sorted { (number($0, "bowlingPosition"), $0.order) < (number($1, "bowlingPosition"), $1.order) }
                    .map { line in
                        CricketCard.Bowler(player: line.player, overs: overs(line.stats["overs"] ?? "0"), maidens: number(line, "maidens"), runs: number(line, "conceded"), wickets: number(line, "wickets"), economy: line.stats["economyRate"] ?? "", bowling: current && line.active == "current bowler")
                    }
                let falls = score["fow"].array.filter { $0["fowType"].string == "out" }.map {
                    CricketCard.Wicket(number: $0["wicketNumber"].int ?? 0, runs: $0["runs"].int ?? 0, over: overs($0["wicketOver"].string ?? ""), name: $0["athlete"]["displayName"].string ?? "")
                }
                var bowled = score["overs"].double ?? 0
                if let fixed = Double(overs(String(format: "%.1f", bowled))) { bowled = fixed }
                innings.append(.init(number: period, team: team, runs: score["runs"].int ?? 0, wickets: score["wickets"].int ?? 0, overs: bowled, target: score["target"].int ?? 0,
                                     extras: totals["extras"].flatMap(Int.init) ?? 0, runRate: totals["runRate"] ?? "", isCurrent: current, batters: batters, bowlers: bowlers, falls: falls))
            }
        }
        innings.sort { $0.number < $1.number }

        let balls = game["commentaries"].object.values.compactMap { ball -> CricketCard.Ball? in
            guard let id = ball["id"].int, let over = ball["over"]["number"].int else { return nil }
            let (kind, label) = delivery(ball)
            let period = ball["period"].int ?? 1
            return .init(id: period * 10_000_000 + id, over: period * 1000 + over, kind: kind, label: label, text: ball["shortText"].string ?? "")
        }.sorted { $0.id < $1.id }

        let notes = root["notes"].array.compactMap { note -> CricketCard.Note? in
            guard note["type"].string == "matchnote", let id = note["id"].string, let text = note["text"].string, !text.isEmpty else { return nil }
            return .init(id: id, text: text)
        }
        return CricketCard(event: event, state: state, phase: game["status"]["type"]["description"].string ?? "", summary: plain(game["status"]["longSummary"].string ?? game["status"]["summary"].string ?? ""),
                           teams: teams, innings: innings, balls: balls, squad: squad, notes: notes, winner: state == .over ? sides.first { $0["winner"].bool }?["team"]["displayName"].string : nil)
    }

    // MARK: Football detail

    public static func football(_ root: JSON) throws -> FootballCard {
        let header = root["header"], game = header["competitions"][0], status = game["status"]
        guard let event = header["id"].string, let state = status["type"]["state"].string.flatMap(MatchState.init) else { throw FetchError.badData }
        func side(_ place: String) throws -> FootballCard.Side {
            guard let team = game["competitors"].array.first(where: { $0["homeAway"].string == place }), let id = team["team"]["id"].string else { throw FetchError.badData }
            let roster = root["rosters"].array.first { $0["homeAway"].string == place } ?? .null
            let box = root["boxscore"]["teams"].array.first { $0["team"]["id"].string == id } ?? .null
            func table(_ list: JSON) -> [String: String] {
                Dictionary(list.array.compactMap { row in row["name"].string.flatMap { name in row["displayValue"].string.map { (name, $0) } } }, uniquingKeysWith: { $1 })
            }
            let players = roster["roster"].array.compactMap { row -> FootballCard.Player? in
                guard let id = row["athlete"]["id"].string, let name = row["athlete"]["displayName"].string else { return nil }
                return .init(id: id, name: name, photo: photo(row["athlete"]), number: row["jersey"].string ?? "", position: row["position"]["abbreviation"].string ?? "", starter: row["starter"].bool, cameOn: row["subbedIn"].bool, wentOff: row["subbedOut"].bool, figures: table(row["stats"]))
            }
            return .init(id: id, name: team["team"]["displayName"].string ?? "", colour: team["team"]["color"].string ?? box["team"]["color"].string ?? "", score: state == .before ? nil : team["score"].int,
                         formation: roster["formation"].string, players: players, figures: table(box["statistics"]))
        }
        let home = try side("home"), away = try side("away")
        let events = root["keyEvents"].array.compactMap { row -> FootballEvent? in
            // Kicks in a shoot-out are counted on their own.
            guard let type = row["type"]["type"].string, let team = row["team"]["id"].string, !row["shootout"].bool else { return nil }
            let kind: String
            if type.contains("own-goal") { kind = "own_goal" }
            else if type.contains("penalty"), type.contains("scored") { kind = "penalty" }
            else if type.hasPrefix("goal") { kind = "goal" }
            else if type.contains("red-card") { kind = "red_card" }
            else if type.contains("yellow-card") { kind = "yellow_card" }
            else if type == "substitution" { kind = "substitution" }
            else { return nil }
            let people = row["participants"].array.compactMap { $0["athlete"]["displayName"].string }
            let minutes = (row["clock"]["displayValue"].string ?? "").split(separator: "+").compactMap { Int($0.filter(\.isNumber)) }
            return FootballEvent(minute: minutes.first ?? 0, added: minutes.count > 1 ? minutes[1] : 0, kind: kind, player: people.first ?? "", isHome: team == home.id, other: people.count > 1 ? people[1] : nil,
                                 injured: kind == "substitution" && (row["text"].string ?? "").contains("injury") ? true : nil)
        }
        let kicks = root["shootout"].array.flatMap { team in
            team["shots"].array.enumerated().map { index, shot in (shot["id"].int ?? 0, FootballCard.Kick(player: shot["player"].string ?? "", isHome: team["id"].string == home.id, number: shot["shotNumber"].int ?? index + 1, scored: shot["didScore"].bool)) }
        }.sorted { ($0.1.number, $0.0) < ($1.1.number, $1.0) }.map(\.1)
        return FootballCard(event: event, state: state, phase: status["type"]["description"].string ?? "", clock: status["displayClock"].string ?? "", home: home, away: away, events: events,
                            notices: notices(root, home: home.id, away: away.id), kicks: kicks)
    }

    /// The breaks, stoppages and penalties among a match's events. Larger competitions also send a commentary, which adds penalties given and added time.
    private static func notices(_ root: JSON, home: String, away: String) -> [FootballCard.Notice] {
        let sides = root["header"]["competitions"][0]["competitors"].array
        func clock(_ row: JSON) -> String { (row["displayValue"].string ?? "").replacing("'+", with: "+") }
        let events = root["keyEvents"].array.compactMap { row -> FootballCard.Notice? in
            guard let id = row["id"].string, let type = row["type"]["type"].string, !row["shootout"].bool else { return nil }
            let text = row["text"].string ?? ""
            var about = row["participants"][0]["athlete"]["displayName"].string ?? ""
            let kind: FootballCard.Notice.Kind
            switch type {
            case "kickoff": kind = .kickOff
            case "halftime": kind = .halfTime
            case "start-2nd-half": kind = .secondHalf
            case "start-extra-time": kind = .extraTime
            case "halftime-extra-time": kind = .extraHalfTime
            case "start-2nd-half-extra-time": kind = .extraSecondHalf
            case "start-shootout": kind = .shootOut
            case "penalty---missed": kind = .penaltyMissed
            case "penalty---saved": kind = .penaltySaved
            case "start-delay":
                // "Delay in match because of an injury Costinha (Brighton and Hove Albion)." Some leagues send no reason.
                if let hurt = text.firstMatch(of: /injury (.+?)(?: \(|\.|$)/) { kind = .injury; about = String(hurt.output.1) }
                else { kind = text.contains("injury") ? .injury : text.contains("drinks") ? .drinks : .delay }
            default: return nil
            }
            let team = row["team"]["id"].string
            return .init(id: id, kind: kind, clock: clock(row["clock"]), about: about, isHome: team == home ? true : team == away ? false : nil)
        }
        let spoken = root["commentary"].array.compactMap { row -> FootballCard.Notice? in
            let text = row["text"].string ?? "", at = clock(row["time"])
            if let added = text.firstMatch(of: /announced (\d+) minutes? of added time/), added.output.1 != "0" { return .init(id: "\(at) \(text)", kind: .addedTime, clock: at, about: String(added.output.1), isHome: nil) }
            guard let given = text.firstMatch(of: /^Penalty conceded by (.+?) \(/) else { return nil }
            let side = sides.first { $0["team"]["displayName"].string == row["play"]["team"]["displayName"].string }
            return .init(id: "\(at) \(text)", kind: .penaltyGiven, clock: at, about: String(given.output.1), isHome: side.map { $0["homeAway"].string != "home" }) // for the other side
        }
        return events + spoken
    }

    static func parseSeason(_ root: JSON) -> FootballSeason {
        let names = root["statistics"]["names"].array.map { $0.string ?? "" }
        return FootballSeason(rows: root["statistics"]["splits"].array.map { split in
            let values = split["stats"].array
            func value(_ name: String) -> String { names.firstIndex(of: name).flatMap { values.indices.contains($0) ? values[$0].string : nil } ?? "–" }
            return .init(name: split["displayName"].string ?? "", starts: value("starts"), goals: value("totalGoals"), assists: value("goalAssists"), shots: value("totalShots"))
        })
    }
}

import Foundation
import Synchronization

/// A team, league or sport that can be followed, with the names and ids each service knows it by.
public struct CatalogueEntry: Identifiable, Hashable, Sendable {
    public enum Kind: Sendable { case team, league, sport }
    public var id: String
    public var sport: Sport
    public var kind: Kind
    public var name: String
    public var short: String
    /// "National team", "La Liga", "T20 league".
    public var about: String
    /// The league a club or franchise plays in, as an entry's id.
    public var league: String? = nil
    public var aliases: [String] = []

    /// What to search CricketData's series for. Entries that share it share the request.
    var search: String? = nil
    /// How CricketData's name for each season of a league begins, in plain text.
    var season: String? = nil
    /// football-data.org's code for a competition.
    public var code: String? = nil
    var footballData: Int? = nil
    /// ESPN's id for a club, or for a cricket league.
    var espn: String? = nil
    var pitch: String? = nil
    /// "Lakers"
    public var nick: String? = nil
    /// Half of the league: "Eastern".
    public var group: String? = nil
    /// TheSportsDB's picture.
    var badge: String? = nil

    /// football-data.org's number for a club.
    public var clubNumber: Int? { footballData }
    /// A national cricket team.
    public var isNation: Bool { sport == .cricket && kind == .team && league == nil }
    public var isWomen: Bool { name.localizedCaseInsensitiveContains("women") }
    /// A club's or league's badge. Nil for most national teams, which have a flag, and for the few with no picture anywhere.
    public var crest: URL? {
        if kind == .league { return Catalogue.picture(league: id) }
        if sport == .formula1 { return F1Team(self)?.picture }
        if let badge { return URL(string: "https://r2.thesportsdb.com/images/media/team/badge/\(badge).png/small") }
        if isFootballNation { return nil }
        return sport == .cricket ? Catalogue.picture(cricketer: name) : footballData.flatMap { URL(string: "https://crests.football-data.org/\($0).png") }
    }
    /// For narrow places, where two long names could be cut to the same words: "RCB Women".
    public var brief: String { isWomen && kind == .team && short.hasSuffix("W") ? "\(short.dropLast()) Women" : short }
    /// The order in a search: names that begin with the words first.
    func rank(_ words: String) -> Int? {
        let text = Catalogue.plain(words), names = ([name, short] + aliases).map(Catalogue.plain)
        if text.isEmpty { return 0 }
        if names.contains(text) { return 0 }
        if names.contains(where: { $0.hasPrefix(text) }) { return 1 }
        if names.contains(where: { $0.contains(" " + text) }) { return 2 }
        return Catalogue.plain(about).hasPrefix(text) ? 3 : nil
    }
}

public enum Catalogue {
    public static let all: [CatalogueEntry] = cricketTeams + cricketLeagues + franchises + footballLeagues + footballClubs + footballNations + [nba] + nbaTeams + [formula1] + racingTeams
    private static let byID = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { $1 })
    public static func entry(_ id: String) -> CatalogueEntry? { byID[id] }

    /// Every word typed must be part of a name. Leagues come before teams that match as well.
    public static func search(_ words: String, sport: Sport? = nil) -> [CatalogueEntry] {
        let found = all.enumerated().compactMap { index, entry in sport == nil || entry.sport == sport ? entry.rank(words).map { (entry, $0, index) } : nil }
        return found.sorted { ($0.1, $0.2) < ($1.1, $1.2) }.map(\.0)
    }

    /// Lower case, with no accents or punctuation: "Atlético-MG" becomes "atletico mg".
    static func plain(_ text: String) -> String {
        if let known = plainNames.withLock({ $0[text] }) { return known }
        let result = simplify(text)
        plainNames.withLock { if $0.count > 5000 { $0 = [:] }; $0[text] = result }
        return result
    }
    /// The same few hundred names are compared over and over.
    private static let plainNames = Mutex<[String: String]>([:])
    private static func simplify(_ text: String) -> String {
        text.replacing("'", with: "").replacing("’", with: "").replacing("ø", with: "o").folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .split { !$0.isLetter && !$0.isNumber }.joined(separator: " ")
    }

    public static let formula1 = CatalogueEntry(id: "f1", sport: .formula1, kind: .sport, name: "Formula 1", short: "F1", about: "Races, sprints and qualifying")

    // MARK: Cricket

    private static let cricketTeams: [CatalogueEntry] = {
        let nations = [("India", "IND"), ("Australia", "AUS"), ("England", "ENG"), ("New Zealand", "NZ"), ("Pakistan", "PAK"), ("South Africa", "SA"), ("Sri Lanka", "SL"), ("Bangladesh", "BAN"), ("West Indies", "WI"),
                       ("Afghanistan", "AFG"), ("Ireland", "IRE"), ("Zimbabwe", "ZIM"), ("Netherlands", "NED"), ("Scotland", "SCO"), ("Nepal", "NEP")]
        return nations.flatMap { name, short in
            let men = CatalogueEntry(id: "cricket/\(slug(name))", sport: .cricket, kind: .team, name: name, short: short, about: "National men's cricket team", search: name)
            let women = CatalogueEntry(id: "cricket/\(slug(name))-women", sport: .cricket, kind: .team, name: "\(name) Women", short: "\(short)W", about: "National women's cricket team", search: name)
            return name == "Afghanistan" ? [men] : [men, women]
        }
    }()
    private static func slug(_ name: String) -> String { plain(name).replacing(" ", with: "-") }

    /// Name | short name | CricketData search | how a season's name begins | ESPN | teams. The ESPN ids are its cricket series.
    private static let leagueList: [(id: String, name: String, short: String, search: String, season: String, espn: String, teams: String)] = [
        ("ipl", "Indian Premier League", "IPL", "Indian Premier League", "indian premier league", "8048",
         "Chennai Super Kings CSK, Delhi Capitals DC, Gujarat Titans GT, Kolkata Knight Riders KKR, Lucknow Super Giants LSG, Mumbai Indians MI, Punjab Kings PBKS, Rajasthan Royals RR, Royal Challengers Bengaluru RCB, Sunrisers Hyderabad SRH"),
        ("wpl", "Women's Premier League", "WPL", "Women's Premier League", "womens premier league", "21282",
         "Delhi Capitals Women DCW, Gujarat Giants Women GGW, Mumbai Indians Women MIW, Royal Challengers Bengaluru Women RCBW, UP Warriorz Women UPW"),
        ("bbl", "Big Bash League", "BBL", "Big Bash", "big bash league", "8044",
         "Adelaide Strikers ADS, Brisbane Heat BRH, Hobart Hurricanes HBH, Melbourne Renegades MLR, Melbourne Stars MLS, Perth Scorchers PRS, Sydney Sixers SYS, Sydney Thunder SYT"),
        ("wbbl", "Women's Big Bash League", "WBBL", "Big Bash", "womens big bash league", "21284",
         "Adelaide Strikers Women ASW, Brisbane Heat Women BHW, Hobart Hurricanes Women HHW, Melbourne Renegades Women MRW, Melbourne Stars Women MSW, Perth Scorchers Women PSW, Sydney Sixers Women SSW, Sydney Thunder Women STW"),
        ("psl", "Pakistan Super League", "PSL", "Pakistan Super League", "pakistan super league", "8679",
         "Hyderabad Kingsmen HK, Islamabad United ISU, Karachi Kings KRK, Lahore Qalandars LHQ, Multan Sultans MS, Peshawar Zalmi PSZ, Quetta Gladiators QTG, Rawalpindiz RWP"),
        ("sa20", "SA20", "SA20", "SA20", "sa20", "21275",
         "Durban's Super Giants DSG, Joburg Super Kings JSK, MI Cape Town MICT, Paarl Royals PR, Pretoria Capitals PC, Sunrisers Eastern Cape SEC"),
        ("hundred", "The Hundred (men)", "100", "Hundred", "the hundred mens competition", "19601",
         "Birmingham Phoenix BRM, London Spirit LDN, Manchester Super Giants MSG, MI London MIL, Southern Brave SOU, Sunrisers Leeds SL, Trent Rockets TRE, Welsh Fire WEF"),
        ("hundred-women", "The Hundred (women)", "100W", "Hundred", "the hundred womens competition", "21376",
         "Birmingham Phoenix Women BPW, London Spirit Women LSW, Manchester Super Giants Women MSGW, MI London Women MILW, Southern Brave Women SBW, Sunrisers Leeds Women SLW, Trent Rockets Women TRW, Welsh Fire Women WFW"),
        ("cpl", "Caribbean Premier League", "CPL", "Caribbean Premier League", "caribbean premier league", "8623",
         "Antigua and Barbuda Falcons ABF, Barbados Tridents BT, Guyana Amazon Warriors GAW, Jamaica Kingsmen JK, Saint Lucia Kings SLK, St Kitts and Nevis Patriots SNP, Trinbago Knight Riders TKR"),
        ("ilt20", "International League T20", "ILT20", "International League T20", "international league t20", "20921",
         "Abu Dhabi Knight Riders ABD, Desert Vipers DV, Dubai Capitals DC, Gulf Giants GG, MI Emirates MIE, Sharjah Warriorz SW"),
        ("mlc", "Major League Cricket", "MLC", "Major League Cricket", "major league cricket", "21266",
         "Los Angeles Knight Riders LAKR, MI New York MNY, San Francisco Unicorns SFU, Seattle Orcas SO, Texas Super Kings TSK, Washington Freedom WF"),
        ("bpl", "Bangladesh Premier League", "BPL", "Bangladesh Premier League", "bangladesh premier league", "8653",
         "Chattogram Royals CHR, Dhaka Capitals DKA, Noakhali Express NOE, Rajshahi Warriors RJW, Rangpur Riders RAR, Sylhet Titans SYL"),
    ]
    private static let cricketLeagues = leagueList.map { CatalogueEntry(id: "cricket/\($0.id)", sport: .cricket, kind: .league, name: $0.name, short: $0.short, about: "Cricket league", aliases: $0.id == "hundred" ? ["Hundred"] : [], search: $0.search, season: $0.season, espn: $0.espn) }
    private static let franchises = leagueList.flatMap { league in
        league.teams.split(separator: ", ").map { text in
            let words = text.split(separator: " "), name = words.dropLast().joined(separator: " ")
            return CatalogueEntry(id: "cricket/\(league.id)/\(slug(name))", sport: .cricket, kind: .team, name: name, short: String(words.last!), about: league.name, league: "cricket/\(league.id)", search: league.search)
        }
    }

    // MARK: Football

    /// The competitions football-data.org gives away. PitchAPI has live scores for all of them.
    private static let footballList: [(code: String, name: String, short: String, place: String, pitch: String)] = [
        ("PL", "Premier League", "PL", "England", "l_4WFCIZ"), ("PD", "La Liga", "LL", "Spain", "l_0ErfuF"), ("BL1", "Bundesliga", "BL", "Germany", "l_1Isor4"), ("SA", "Serie A", "SA", "Italy", "l_0ALvwF"), ("FL1", "Ligue 1", "L1", "France", "l_3FJFUl"),
        ("CL", "Champions League", "CL", "Europe", "l_0bfbkO"), ("DED", "Eredivisie", "ED", "Netherlands", "l_4H43wr"), ("PPL", "Primeira Liga", "LP", "Portugal", "l_4QexZg"), ("ELC", "Championship", "ELC", "England, second tier", "l_4DWyTT"), ("BSA", "Brasileirão", "BSA", "Brazil", "l_1D8Xrl"),
    ]
    private static let footballLeagues = footballList.map { CatalogueEntry(id: "football/\($0.code)", sport: .football, kind: .league, name: $0.name, short: $0.short, about: "Football league, \($0.place)", aliases: [$0.place], code: $0.code, pitch: $0.pitch) }

    static let footballClubs: [CatalogueEntry] = clubs.split(separator: "\n").map { line in
        let part = line.split(separator: "|", omittingEmptySubsequences: false).map(String.init), league = entryForCode(part[0])
        return CatalogueEntry(id: "football/\(part[1])", sport: .football, kind: .team, name: part[4], short: part[5], about: league?.name ?? "", league: league?.id,
                              aliases: part[6].split(separator: ", ").map(String.init), footballData: Int(part[1]), espn: part[2], pitch: part[3])
    }
    private static func entryForCode(_ code: String) -> CatalogueEntry? { footballLeagues.first { $0.code == code } }
    static func league(code: String?) -> CatalogueEntry? { code.flatMap(entryForCode) }

    private static let clubKeys = Dictionary((footballClubs + footballNations).flatMap { club in [club.footballData.map { ("fd-\($0)", club) }, club.espn.map { ("espn-\($0)", club) }].compactMap { $0 } }, uniquingKeysWith: { $1 })
    private static let clubNames = Dictionary(footballClubs.flatMap { club in ([club.name] + club.aliases).map { (plain($0), club) } }, uniquingKeysWith: { first, _ in first })
    /// A country goes by its own name only, because its other names are too short to be safe.
    private static let nationNames = Dictionary(footballNations.map { (plain($0.name), $0) }, uniquingKeysWith: { first, _ in first })
    static func club(espn id: String) -> CatalogueEntry? { clubKeys["espn-\(id)"] }
    /// The club or country this is, whichever service it came from.
    public static func club(_ team: FootballTeam) -> CatalogueEntry? { team.key.flatMap { clubKeys[$0] } ?? (team.key?.hasPrefix("db-") ?? true ? clubNames[plain(team.name)] ?? nationNames[plain(team.name)] : nil) }
}

import Foundation

/// A headline. ScoreDeck keeps no article text and no pictures: a click opens the publisher's own page.
public struct Story: Codable, Hashable, Sendable, Identifiable {
    public enum Source: String, Codable, Sendable { case guardian = "The Guardian", cricinfo = "ESPNcricinfo", espn = "ESPN" }
    public enum Kind: Int, Codable, Sendable { case news, transfer, rumour }
    public var title: String
    public var link: URL
    public var published: Date
    public var source: Source
    public var sport: Sport
    public var kind: Kind
    /// The catalogue ids of the teams and leagues it is about.
    public var about: [String]
    public var id: URL { link }
    public init(title: String, link: URL, published: Date, source: Source, sport: Sport, kind: Kind, about: [String]) {
        self.title = title; self.link = link; self.published = published; self.source = source; self.sport = sport; self.kind = kind; self.about = about
    }
}

/// One list of headlines from one publisher.
public struct NewsFeed: Hashable, Sendable {
    public var source: Story.Source
    public var sport: Sport
    public var path: String
    /// The entry that everything in the list is about.
    var owner: String? = nil

    public var id: String { "\(source.rawValue)/\(path)" }
    var url: URL {
        switch source {
        case .guardian: URL(string: "https://www.theguardian.com/\(path)/rss")!
        case .cricinfo: URL(string: "https://www.espncricinfo.com/rss/content/story/feeds/\(path).xml")!
        case .espn: URL(string: ESPNProvider.site + path)!
        }
    }

    /// The lists worth reading for what is followed, the most general last so that a busy publisher is asked for the useful ones first.
    public static func wanted(_ follows: [CatalogueEntry], espn: Bool) -> [NewsFeed] {
        var feeds: [NewsFeed] = []
        func add(_ source: Story.Source, _ sport: Sport, _ path: String?, owner: String? = nil) {
            guard let path, espn || source == .guardian, !feeds.contains(where: { $0.source == source && $0.path == path }) else { return }
            feeds.append(NewsFeed(source: source, sport: sport, path: path, owner: owner))
        }
        for entry in follows {
            switch entry.sport {
            case .cricket:
                // Men's and women's teams of a country share a list, and so do a league and its teams.
                let place = entry.isNation ? entry.id.replacing("-women", with: "") : entry.league ?? entry.id
                add(.guardian, .cricket, Publishers.guardian[place], owner: entry.isNation ? nil : place)
                add(.cricinfo, .cricket, Publishers.cricinfo[place], owner: entry.isNation ? place : nil)
            case .football:
                let league = entry.league ?? entry.id
                let own = Publishers.guardian[entry.id]
                if entry.isFootballNation {
                    add(.guardian, .football, own, owner: entry.id)
                    if let id = entry.espn { add(.espn, .football, "soccer/all/news?limit=30&team=\(id)") }
                    continue
                }
                add(.guardian, .football, own ?? Publishers.guardian[league], owner: own == nil ? league : entry.id)
                if let slug = Publishers.espn[league] {
                    if entry.kind == .team { if let id = entry.espn { add(.espn, .football, "soccer/\(slug)/news?limit=30&team=\(id)") } }
                    else { add(.espn, .football, "soccer/\(slug)/news?limit=30", owner: entry.id) }
                }
            case .basketball:
                let league = entry.league ?? entry.id
                let own = entry.kind == .team ? Publishers.guardian[entry.id] : nil
                add(.guardian, .basketball, own ?? Publishers.guardian[league], owner: own == nil ? league : entry.id)
                if entry.kind == .team {
                    if let id = entry.espn { add(.espn, .basketball, "\(league)/news?limit=30&team=\(id)", owner: entry.id) }
                } else { add(.espn, .basketball, "\(league)/news?limit=30", owner: league) }
            case .formula1:
                add(.guardian, .formula1, "sport/formulaone", owner: Catalogue.formula1.id)
                add(.espn, .formula1, "racing/f1/news?limit=30", owner: Catalogue.formula1.id)
            }
        }
        if follows.contains(where: { $0.sport == .football }) {
            add(.guardian, .football, "football/transfer-window")
            add(.guardian, .football, "football/series/rumourmill")
        }
        if follows.contains(where: { $0.sport == .cricket }) {
            add(.guardian, .cricket, "sport/cricket")
            add(.cricinfo, .cricket, "0")
        }
        return feeds
    }
}

/// What each publisher calls the things in the catalogue. Every Guardian name was checked by asking for its feed.
enum Publishers {
    static let guardian: [String: String] = [
        "cricket/australia": "sport/australia-cricket-team", "cricket/england": "sport/england-cricket-team", "cricket/south-africa": "sport/south-africa-cricket-team", "cricket/west-indies": "sport/west-indies-cricket-team",
        "cricket/new-zealand": "sport/new-zealand-cricket-team", "cricket/sri-lanka": "sport/sri-lanka-cricket-team", "cricket/bangladesh": "sport/bangladesh-cricket-team",
        "cricket/ipl": "sport/ipl", "cricket/bbl": "sport/big-bash-league", "cricket/wbbl": "sport/womens-big-bash-league", "cricket/hundred": "sport/the-hundred", "cricket/hundred-women": "sport/the-hundred",
        "football/PL": "football/premierleague", "football/PD": "football/laligafootball", "football/BL1": "football/bundesligafootball", "football/SA": "football/serieafootball", "football/FL1": "football/ligue1football",
        "football/CL": "football/championsleague", "football/ELC": "football/championship",
        "basketball/nba": "sport/nba",
    ].merging(nbaTags) { $1 }.merging(guardianClubs.map { ("football/\($0.key)", "football/\($0.value)") }) { $1 }.merging(guardianNations) { $1 }
    /// Two teams have no page of their own.
    private static let nbaTags = Dictionary(uniqueKeysWithValues: Catalogue.nbaTeams.filter { !["CHA", "NOP"].contains($0.short) }.map { ($0.id, "sport/\($0.short == "LAC" ? "los-angeles-clippers" : $0.id.split(separator: "/").last!)") })
    private static let guardianNations = Dictionary(uniqueKeysWithValues: (["algeria", "argentina", "australia", "austria", "belgium", "brazil", "cameroon", "colombia", "croatia", "denmark", "egypt", "england", "france", "germany", "ghana", "iran", "italy", "japan",
        "mexico", "morocco", "nigeria", "norway", "poland", "portugal", "scotland", "senegal", "serbia", "spain", "sweden", "switzerland", "ukraine", "uruguay", "wales"].map { ($0, $0) }
        + [("northern-ireland", "northernireland"), ("republic-of-ireland", "republicofireland"), ("turkiye", "turkey"), ("australia-women", "matildas"), ("england-women", "england-women"), ("spain-women", "spain-womens-football-team"), ("united-states-women", "usa-womens-football-team")])
        .map { ("football/nation/\($0.0)", "football/\($0.1)") })
    private static let guardianClubs: [Int: String] = [
        98: "acmilan", 678: "ajax", 263: "alaves", 532: "angers-sco", 57: "arsenal", 58: "aston-villa", 102: "atalanta", 77: "athleticbilbao", 78: "atleticomadrid", 16: "augsburg", 519: "auxerre", 682:
        "azalkmaar", 81: "barcelona", 3: "bayerleverkusen", 5: "bayernmunich", 1903: "benfica", 332: "birminghamcityfc", 59: "blackburn", 103: "bologna", 60: "boltonwanderers", 4: "borussiadortmund", 18:
        "borussiamoenchengladbach", 1044: "bournemouth", 402: "brentford", 512: "brest", 397: "brightonfootball", 387: "bristolcity", 328: "burnley", 104: "cagliari", 715: "cardiffcity", 558: "celtavigo",
        348: "charltonathletic", 61: "chelsea", 1: "cologne", 7397: "como", 1076: "coventry", 354: "crystalpalace", 560: "deportivo-la-coruna", 342: "derbycounty", 19: "eintrachtfrankfurt", 285: "elche-cf",
        80: "espanyol", 62: "everton", 675: "feyenoord", 99: "fiorentina", 17: "freiburg", 470: "frosinone", 63: "fulham", 107: "genoa", 82: "getafe", 7: "hamburg", 2: "hoffenheim", 322: "hullcity", 108:
        "internazionale", 349: "ipswichtown", 109: "juventus", 110: "lazio", 5890: "lecce", 341: "leedsunited", 533: "lehavre", 535: "lemans", 546: "lens", 88: "levante", 521: "lille", 1126: "lincoln", 64:
        "liverpool", 525: "lorient", 523: "lyon", 15: "mainz-05", 84: "malaga", 66: "manchester-united", 65: "manchestercity", 516: "marseille", 343: "middlesbrough", 384: "millwall", 548: "monaco", 5911:
        "monza", 113: "napoli", 67: "newcastleunited", 522: "nice", 68: "norwichcity", 351: "nottinghamforest", 79: "osasuna", 29: "paderborn", 1045: "parisfc", 524: "parisstgermain", 112: "parma", 503:
        "porto", 325: "portsmouth", 1081: "preston", 674: "psveindhoven", 69: "qpr", 5335: "racingsantander", 87: "rayo-vallecano", 90: "realbetis", 86: "realmadrid", 92: "realsociedad", 721:
        "red-bull-leipzig", 529: "rennes", 100: "roma", 471: "sassuolo", 6: "schalke", 559: "sevilla", 356: "sheffieldunited", 340: "southampton", 498: "sporting-lisbon", 70: "stokecity", 576: "strasbourg",
        10: "stuttgart", 71: "sunderland", 719: "sv-elversberg", 72: "swansea", 586: "torino", 73: "tottenham-hotspur", 511: "toulouse", 531: "troyes-ac", 115: "udinese", 28: "union-berlin", 95: "valencia",
        454: "venezia", 94: "villarreal", 346: "watford", 12: "werderbremen", 74: "westbrom", 563: "westhamunited", 76: "wolves", 404: "wrexham"
    ]
    /// ESPNcricinfo's number for each country. Leagues use the country they are played in.
    static let cricinfo = [
        "cricket/england": "1", "cricket/australia": "2", "cricket/south-africa": "3", "cricket/west-indies": "4", "cricket/new-zealand": "5", "cricket/india": "6", "cricket/pakistan": "7", "cricket/sri-lanka": "8", "cricket/zimbabwe": "9",
        "cricket/netherlands": "15", "cricket/bangladesh": "25", "cricket/ireland": "29", "cricket/scotland": "30", "cricket/nepal": "33", "cricket/afghanistan": "40",
        "cricket/ipl": "6", "cricket/wpl": "6", "cricket/bbl": "2", "cricket/wbbl": "2", "cricket/psl": "7", "cricket/sa20": "3", "cricket/hundred": "1", "cricket/hundred-women": "1", "cricket/cpl": "4", "cricket/bpl": "25",
    ]
    static let espn = ["football/PL": "eng.1", "football/PD": "esp.1", "football/BL1": "ger.1", "football/SA": "ita.1", "football/FL1": "fra.1", "football/CL": "uefa.champions", "football/DED": "ned.1", "football/PPL": "por.1", "football/ELC": "eng.2", "football/BSA": "bra.1"]
    /// The same the other way round, to read the Guardian's labels.
    static let guardianTags = Dictionary(grouping: guardian.keys.sorted()) { guardian[$0]! }
    /// Only these sites are opened, whatever a feed says.
    static func isTrusted(_ link: URL) -> Bool {
        guard link.scheme == "https", let host = link.host() else { return false }
        return ["theguardian.com", "espncricinfo.com", "cricinfo.com", "espn.com", "espn.in", "espn.co.uk"].contains { host == $0 || host.hasSuffix("." + $0) }
    }
}

public struct NewsProvider: Sendable {
    let http: any HTTPFetching
    public init(http: any HTTPFetching) { self.http = http }
    public static let kept = 40

    public func stories(_ feed: NewsFeed) async throws -> [Story] {
        let data = try await http.get(feed.url, headers: [:])
        return try feed.source == .espn ? Self.espn(JSON(data), feed) : Self.rss(data, feed)
    }

    static func rss(_ data: Data, _ feed: NewsFeed) throws -> [Story] {
        let reader = FeedReader(), parser = XMLParser(data: data)
        parser.delegate = reader
        guard parser.parse(), reader.isFeed else { throw FetchError.badData }
        let dates = DateFormatter()
        dates.locale = Locale(identifier: "en_US_POSIX"); dates.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        let found = reader.items.compactMap { item -> Story? in
            guard let published = dates.date(from: item.date) else { return nil }
            let tags = Set(item.tags.compactMap { URL(string: $0)?.path().drop { $0 == "/" } }.map(String.init))
            return story(item.title, item.link, published, feed, tags: tags, summary: item.summary)
        }
        return Array(found.prefix(feed.source == .cricinfo ? 100 : kept))
    }
    static func espn(_ root: JSON, _ feed: NewsFeed) throws -> [Story] {
        guard case .array(let articles) = root["articles"] else { throw FetchError.badData }
        return articles.compactMap { article in
            // Videos do not play everywhere, so only what can be read.
            guard article["type"].string != "Media", let title = article["headline"].string, let link = article["links"]["web"]["href"].string, let published = Dates.iso(article["published"].string) else { return nil }
            let categories = article["categories"].array
            var tags = Set(categories.compactMap { $0["type"].string == "team" ? $0["teamId"].string.map { "espn-\($0)" } : nil })
            // ESPN files longer features under transfers too, so the headline must agree.
            if title.contains(/\b(sign|signs|joins?|exit|moves?|deal|bids?|targets?|eye|contract|replace|leave|swap|fee)\b/.ignoresCase()), categories.contains(where: { $0["type"].string == "topic" && $0["description"].string?.localizedCaseInsensitiveContains("transfers") == true }) { tags.insert(transfers) }
            return story(title, link, published, feed, tags: tags, summary: "")
        }
    }

    private static let transfers = "football/transfer-window", rumours = "football/series/rumourmill"
    /// The summary helps to tell what a story is about and is not kept.
    private static func story(_ title: String, _ address: String, _ published: Date, _ feed: NewsFeed, tags: Set<String>, summary: String) -> Story? {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines).replacing(" -- ", with: " – ")
        guard !title.isEmpty, let link = URL(string: address.trimmingCharacters(in: .whitespacesAndNewlines).replacing(/^http:/, with: "https:")), Publishers.isTrusted(link) else { return nil }
        let about = switch feed.sport {
        // The Guardian labels its stories, and its summaries can hold a whole live blog.
        case .cricket: cricket(title, feed.source == .cricinfo ? summary : "", tags, owner: feed.owner)
        case .football: football(title, tags, owner: feed.owner)
        case .basketball: basketball(tags, owner: feed.owner)
        case .formula1: [Catalogue.formula1.id]
        }
        return Story(title: title, link: link, published: published, source: feed.source, sport: feed.sport, kind: kind(title, tags, feed), about: about)
    }

    static func kind(_ title: String, _ tags: Set<String>, _ feed: NewsFeed) -> Story.Kind {
        switch feed.sport {
        case .football:
            if feed.path == rumours || title.contains(/\b(rumou?rs?|gossip|linked with)\b/.ignoresCase()) { return .rumour }
            return feed.path == transfers || tags.contains(transfers) || title.contains(/\b(transfers?|signings?|on loan|loan (deal|move)|signs? for)\b/.ignoresCase()) ? .transfer : .news
        case .cricket: return title.contains(/\b(auction|auctioned|retentions?|trades?|traded|released by)\b/.ignoresCase()) ? .transfer : .news
        case .basketball: return title.contains(/\b(trades?|traded|signs?|signing|re-sign|waives?|waived|free agen(t|cy)|contract|extension|buyout)\b/.ignoresCase()) ? .transfer : .news
        case .formula1: return .news
        }
    }

    private static func football(_ title: String, _ tags: Set<String>, owner: String?) -> [String] {
        var found = Set(tags.flatMap { tag in Publishers.guardianTags[tag] ?? (tag.hasPrefix("espn-") ? Catalogue.club(espn: String(tag.dropFirst(5))).map { [$0.id] } ?? [] : []) })
        if let owner { found.insert(owner) }
        // A weekend round-up carries the name of every club that played. It is about the ones in its headline.
        let clubs = found.filter { Catalogue.entry($0)?.kind == .team }
        if clubs.count > 5 {
            let words = " \(Catalogue.plain(title)) "
            found.subtract(clubs.filter { id in
                guard let club = Catalogue.entry(id) else { return true }
                return !([club.name] + club.aliases).contains { $0.count > 3 && words.contains(" \(Catalogue.plain($0)) ") }
            })
        }
        return found.sorted()
    }

    private static func basketball(_ tags: Set<String>, owner: String?) -> [String] {
        var found = Set(tags.flatMap { tag in Publishers.guardianTags[tag] ?? (tag.hasPrefix("espn-") ? Catalogue.team(espn: String(tag.dropFirst(5)), league: Catalogue.nba.id).map { [$0.id] } ?? [] : []) })
        // ESPN tags every team a round-up mentions, and the Guardian every team a player has been at.
        if found.count > 5 { found = [] }
        found.insert(Catalogue.nba.id)
        if let owner { found.insert(owner) }
        return found.sorted()
    }

    /// ESPNcricinfo labels nothing, so cricket goes by the names in the headline and summary.
    private static func cricket(_ title: String, _ summary: String, _ tags: Set<String>, owner: String?) -> [String] {
        let text = "\(title) \(summary)", isWomens = text.contains(/\b(women|womens|she|her|WPL|WBBL)\b/.ignoresCase()) || tags.contains("sport/womenscricket")
        let titleWords = " \(Catalogue.plain(title)) ", words = " \(Catalogue.plain(text)) ", letters = Set(text.split { !$0.isLetter && !$0.isNumber }.map(String.init))
        var found = Set<String>()
        for entry in Catalogue.all where entry.sport == .cricket && !entry.isNation {
            guard entry.isWomen || ["cricket/wbbl", "cricket/hundred-women"].contains(entry.id) ? isWomens : !isWomens || entry.kind == .league else { continue }
            let isNamed = entry.kind == .league ? letters.contains(entry.short) && entry.short.count > 2 && Int(entry.short) == nil && entry.short != "100W"
                : letters.contains(entry.isWomen ? String(entry.short.dropLast()) : entry.short) && entry.short.count > (entry.isWomen ? 3 : 2)
            if isNamed || words.contains(" \(Catalogue.plain(entry.name.replacing(" Women", with: ""))) ") { found.insert(entry.id); if let league = entry.league { found.insert(league) } }
        }
        for tag in tags { for id in Publishers.guardianTags[tag] ?? [] where Catalogue.entry(id).map({ $0.sport == .cricket && !$0.isNation }) == true { found.insert(id) } }
        for entry in Catalogue.all where entry.isNation && entry.isWomen == isWomens {
            let name = Catalogue.plain(entry.name.replacing(" Women", with: "")), men = entry.id.replacing("-women", with: "")
            let isNamed = titleWords.contains(" \(name) ") || titleWords.contains(" \(name)s ") || Publishers.guardian[men].map(tags.contains) == true
            // A country's own list also has its league's news, which is not about the national team.
            if isNamed || owner == men && found.isEmpty { found.insert(entry.id) }
        }
        if let owner, Catalogue.entry(owner)?.isNation == false { found.insert(owner) }
        return found.sorted()
    }
}

/// Reads RSS, which is a list of items with a title, a link, a date and perhaps labels.
private final class FeedReader: NSObject, XMLParserDelegate {
    struct Item { var title = "", link = "", date = "", summary = "", tags: [String] = [] }
    var items: [Item] = [], isFeed = false
    private var item: Item?, text = ""
    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String]) {
        text = ""
        if name == "rss" { isFeed = true }
        if name == "item" { item = Item() }
        if name == "category", let label = attributes["domain"] { item?.tags.append(label) }
    }
    func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }
    func parser(_ parser: XMLParser, foundCDATA block: Data) { text += String(decoding: block, as: UTF8.self) }
    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        switch name {
        case "title": item?.title = words
        case "link": item?.link = words
        case "pubDate": item?.date = words
        case "description": item?.summary = words.replacing(/<[^>]+>/, with: " ")
        case "item": if let item { items.append(item) }; item = nil
        default: break
        }
    }
}

extension AppData {
    /// Headlines from the last 30 days, newest first. The same story from two lists is shown once.
    public func stories(_ now: Date) -> [Story] {
        var found: [String: Story] = [:]
        for story in (news ?? [:]).values.flatMap(\.value) where story.published > now.addingTimeInterval(-30 * 86400) && story.published < now.addingTimeInterval(3600) {
            let key = Catalogue.plain(story.title)
            if var known = found[key] {
                known.about = Set(known.about).union(story.about).sorted()
                if story.kind.rawValue > known.kind.rawValue { known.kind = story.kind }
                found[key] = known
            } else { found[key] = story }
        }
        // Who drives for whom changes, so this is worked out when reading.
        let racing = racingWords(now)
        if !racing.isEmpty {
            for (key, story) in found where story.sport == .formula1 {
                let headline = story.title.replacing(/['’]s\b/, with: "") // "Ferrari’s" is Ferrari
                let title = " \(Catalogue.plain(headline)) "
                found[key]!.about += racing.filter { $0.words.contains(where: title.contains) }.map(\.id)
            }
        }
        return found.values.sorted { ($0.published, $0.title) > ($1.published, $1.title) }
    }
    /// What the user follows that a story is about, in the user's order.
    public func followed(in story: Story) -> [CatalogueEntry] { following.map(\.entry).filter { story.about.contains($0.id) } }
    /// The one badge to show beside a story: a followed team, then what the headline names first, then a league.
    public func face(of story: Story) -> CatalogueEntry? {
        let mine = Set(follows.map(\.id)), words = " \(Catalogue.plain(story.title)) "
        func rank(_ entry: CatalogueEntry) -> (Int, Int) {
            let names = [entry.name.replacing(" Women", with: "")] + entry.aliases.filter { $0.count > 3 } + (entry.sport == .cricket ? [String(entry.brief.split(separator: " ")[0])] : [])
            let place = names.compactMap { words.range(of: " \(Catalogue.plain($0)) ")?.lowerBound.utf16Offset(in: words) }.min()
            if entry.kind == .team, mine.contains(entry.id) { return (place == nil ? 1 : 0, place ?? 0) }
            if let place { return (2, place) }
            return (entry.kind == .team ? 5 : mine.contains(entry.id) ? 3 : 4, 0)
        }
        return story.about.compactMap(Catalogue.entry).map { (entry: $0, rank: rank($0)) }.min { ($0.rank.0, $0.rank.1, $0.entry.id) < ($1.rank.0, $1.rank.1, $1.entry.id) }?.entry
    }
}

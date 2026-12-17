import Foundation
import Testing
@testable import ScoreDeckCore

private func xml(_ name: String) throws -> Data { try Data(contentsOf: #require(Bundle.module.url(forResource: name, withExtension: "xml", subdirectory: "Fixtures"))) }

@Suite struct NewsTests {
    let now = time("2026-12-17T18:00:00Z")
    let madrid = Catalogue.entry("football/86")!
    func wanted(_ ids: String..., espn: Bool = true) -> [NewsFeed] { NewsFeed.wanted(ids.compactMap(Catalogue.entry), espn: espn) }
    func rss(_ items: [(title: String, summary: String)], tags: [String] = [], _ feed: NewsFeed) throws -> [Story] {
        let body = items.map { "<item><title>\($0.title)</title><description>\($0.summary)</description><link>https://www.espncricinfo.com/a/\($0.title.count)</link><pubDate>Thu, 17 Dec 2026 08:22:44 GMT</pubDate>\(tags.map { "<category domain=\"https://www.theguardian.com/\($0)\">x</category>" }.joined())</item>" }.joined()
        return try NewsProvider.rss(Data("<rss version=\"2.0\"><channel>\(body)</channel></rss>".utf8), feed)
    }

    @Test func readsTheGuardian() throws {
        let feed = try #require(wanted("football/86").first)
        #expect(feed.url.absoluteString == "https://www.theguardian.com/football/realmadrid/rss")
        let stories = try NewsProvider.rss(xml("news_guardian_rm"), feed)
        #expect(stories.count == 3)
        let coach = try #require(stories.first { $0.title.hasPrefix("Old coach returns") })
        #expect(coach.source == .guardian && coach.kind == .news && coach.link.host() == "www.theguardian.com")
        #expect(coach.published > time("2026-12-09T00:00:00Z") && coach.published < time("2026-12-11T00:00:00Z"))
        #expect(Set(coach.about).isSuperset(of: ["football/86", "football/57", "football/CL"]))
        // A round-up of every match is about no club in particular.
        let roundUp = try #require(stories.first { $0.title.hasPrefix("European football") })
        #expect(!roundUp.about.contains("football/86") && roundUp.about.contains("football/5") && roundUp.about.contains("football/110") && roundUp.about.contains("football/SA"))
    }
    @Test func readsESPN() throws {
        let feed = try #require(wanted("football/86").first { $0.source == .espn })
        #expect(feed.url.absoluteString == "https://site.api.espn.com/apis/site/v2/sports/soccer/esp.1/news?limit=30&team=86")
        let stories = try NewsProvider.espn(JSON(fixture("news_espn_rm")), feed)
        #expect(stories.count == 8) // videos are left out
        let rumour = try #require(stories.first { $0.title.hasPrefix("Transfer rumors") })
        #expect(rumour.kind == .rumour && rumour.about == ["football/86"])
        #expect(stories.first { $0.title.hasPrefix("January transfers") }?.kind == .transfer)
        func filed(_ title: String) throws -> Story.Kind? {
            try NewsProvider.espn(JSON(Data(#"{"articles":[{"type":"Story","headline":"\#(title)","published":"2026-12-17T10:00:00Z","links":{"web":{"href":"https://www.espn.com/a"}},"categories":[{"type":"topic","description":"soccer transfers"}]}]}"#.utf8)), feed).first?.kind
        }
        #expect(try filed("Who could Bayern sign to replace their striker?") == .transfer && filed("What next for the Glazers?") == .news)
        #expect(stories.first { $0.title.hasPrefix("Winter kits") }?.about.contains("football/86") == false) // ESPN adds general stories to every club's list
    }
    @Test func readsESPNcricinfo() throws {
        let feed = try #require(wanted("cricket/india").first { $0.source == .cricinfo })
        #expect(feed.url.absoluteString == "https://www.espncricinfo.com/rss/content/story/feeds/6.xml")
        let stories = try NewsProvider.rss(xml("news_cricinfo_india"), feed)
        func about(_ start: String) -> [String] { stories.first { $0.title.hasPrefix(start) }?.about ?? ["missing"] }
        #expect(about("Keeper backs") == ["cricket/india"])
        #expect(about("Opener's 179") == ["cricket/india"])
        #expect(about("India ask South Africa") == ["cricket/india-women", "cricket/south-africa-women"])
        #expect(about("Uncapped spinner") == ["cricket/ipl", "cricket/ipl/sunrisers-hyderabad"])
        #expect(about("Three overseas") == ["cricket/ipl", "cricket/ipl/royal-challengers-bengaluru", "cricket/ipl/sunrisers-hyderabad"])
        #expect(stories.filter { $0.kind == .transfer }.count == 3)
        #expect(stories.allSatisfy { $0.source == .cricinfo })
    }
    @Test func womensCricketIsKeptApart() throws {
        let feed = try #require(wanted("cricket/wpl").first { $0.source == .cricinfo })
        let stories = try rss([("Captain stays as RCB captain", "WPL 2027 begins in January"), ("RCB name a new coach", "The IPL champions have moved quickly")], feed)
        #expect(stories.first?.about == ["cricket/wpl", "cricket/wpl/royal-challengers-bengaluru-women"])
        #expect(stories.last?.about == ["cricket/ipl", "cricket/ipl/royal-challengers-bengaluru"])
    }
    @Test func guardianCricketGoesByLabels() throws {
        let feed = NewsFeed(source: .guardian, sport: .cricket, path: "sport/cricket")
        let stories = try rss([("First Test, day one, as it happened", "He was the IPL's best bowler for Punjab Kings. Pakistan are next.")], tags: ["sport/england-cricket-team", "sport/south-africa-cricket-team"], feed)
        #expect(stories.first?.about == ["cricket/england", "cricket/south-africa"])
        #expect(try rss([("A win in Perth", "")], tags: ["sport/womens-big-bash-league", "sport/womenscricket"], feed).first?.about == ["cricket/wbbl"])
    }
    @Test func rumoursAreNamedAsRumours() {
        let feed = NewsFeed(source: .guardian, sport: .football, path: "football/premierleague"), mill = NewsFeed(source: .guardian, sport: .football, path: "football/series/rumourmill")
        #expect(NewsProvider.kind("Football transfer rumours: Striker to São Paulo?", [], feed) == .rumour)
        #expect(NewsProvider.kind("Is a winger off to Villa?", [], mill) == .rumour)
        #expect(NewsProvider.kind("Arsenal complete loan move for winger", [], feed) == .transfer)
        #expect(NewsProvider.kind("Five players who should move", ["football/transfer-window"], feed) == .transfer)
        #expect(NewsProvider.kind("Arsenal win again", [], feed) == .news)
    }
    @Test func opensOnlyThePublishersPages() throws {
        let feed = try #require(wanted("f1").first)
        func links(_ address: String) throws -> [URL] {
            try NewsProvider.rss(Data("<rss><channel><item><title>A</title><link>\(address)</link><pubDate>Thu, 17 Dec 2026 08:22:44 GMT</pubDate></item></channel></rss>".utf8), feed).map(\.link)
        }
        #expect(try links("http://www.espn.com/f1/story").first?.absoluteString == "https://www.espn.com/f1/story")
        for bad in ["https://example.com/a", "https://nottheguardian.com/a", "file:///etc/passwd", "javascript:alert(1)", ""] { #expect(try links(bad).isEmpty) }
        #expect(throws: FetchError.badData) { try NewsProvider.rss(Data("<!DOCTYPE html><html><p>Not found".utf8), feed) }
        #expect(throws: FetchError.badData) { try NewsProvider.espn(.object(["error": .string("x")]), feed) }
    }
    @Test func asksOnlyForWhatIsFollowed() {
        #expect(wanted().isEmpty)
        #expect(wanted("f1").map(\.source) == [.guardian, .espn])
        // The switch covers both of ESPN's sites.
        #expect(wanted("cricket/india", "football/86", "football/PL", "f1", espn: false).allSatisfy { $0.source == .guardian })
        // India and the IPL share a list.
        let cricket = wanted("cricket/india", "cricket/india-women", "cricket/ipl", "cricket/ipl/royal-challengers-bengaluru").map(\.id)
        #expect(Set(cricket).count == cricket.count && cricket.filter { $0 == "ESPNcricinfo/6" }.count == 1)
        // A club the Guardian has no page for uses its league's.
        #expect(wanted("football/17").contains { $0.path == "football/freiburg" })
        for entry in Catalogue.all { #expect(!wanted(entry.id).isEmpty, "\(entry.id)") }
        #expect(Publishers.guardian.keys.allSatisfy { Catalogue.entry($0) != nil } && Publishers.cricinfo.keys.allSatisfy { Catalogue.entry($0) != nil } && Publishers.espn.keys.allSatisfy { Catalogue.entry($0) != nil })
    }
    @Test func readEveryHalfHourWhileOpen() {
        var data = AppData()
        data.follows = [Follow(id: "f1")]
        func news() -> Int { RefreshRules.due(data, now: now, espn: true, news: true).count { if case .news = $0 { true } else { false } } }
        #expect(news() == 2)
        for feed in wanted("f1") { data.news = (data.news ?? [:]).merging([feed.id: Cached([], at: now.addingTimeInterval(-1700))]) { $1 } }
        #expect(news() == 0)
        data.news = data.news?.mapValues { Cached($0.value, at: now.addingTimeInterval(-1800)) }
        #expect(news() == 2)
        #expect(!RefreshRules.due(data, now: now, espn: true).contains { if case .news = $0 { true } else { false } }) // nobody is looking
        data.follows = [Follow(id: "cricket/india")]
        data.forgetUnfollowed()
        #expect(data.news?.isEmpty == true)
    }
    @Test func sameStoryOnceNewestFirst() {
        func story(_ title: String, _ path: String, hours: Double, about: [String], kind: Story.Kind = .news) -> Story {
            Story(title: title, link: URL(string: "https://www.theguardian.com/\(path)")!, published: now.addingTimeInterval(-hours * 3600), source: .guardian, sport: .football, kind: kind, about: about)
        }
        var data = AppData()
        data.follows = [Follow(id: "football/PL"), Follow(id: "football/86")]
        data.news = ["a": Cached([story("Old", "o", hours: 31 * 24, about: []), story("A striker stays", "m", hours: 5, about: ["football/86"])], at: now),
                     "b": Cached([story("New", "n", hours: 1, about: ["football/PL"]), story("A striker stays", "m", hours: 5, about: ["football/PD"], kind: .transfer)], at: now)]
        let stories = data.stories(now)
        #expect(stories.map(\.title) == ["New", "A striker stays"])
        #expect(stories.last?.about == ["football/86", "football/PD"] && stories.last?.kind == .transfer)
        #expect(stories.map { data.followed(in: $0).map(\.id) } == [["football/PL"], ["football/86"]])
        func face(_ title: String, _ about: [String]) -> String? { data.face(of: story(title, "x", hours: 1, about: about))?.id }
        #expect(face("Old coach returns to beat Arsenal", ["football/57", "football/86", "football/CL"]) == "football/86")
        #expect(face("Arsenal top the injury table", ["football/57", "football/73", "football/PL"]) == "football/57")
        #expect(face("Early goals are up", ["football/57", "football/PL"]) == "football/PL")
        #expect(face("Cunha: Man United can beat Arsenal", ["football/57", "football/66", "football/PL"]) == "football/66") // named first
        #expect(face("Manchester United, the Premier League's Christmas No 20", ["football/66", "football/PL"]) == "football/66")
        #expect(face("Greed is good? IPL and Pakistan stage a powerplay", ["cricket/ipl", "cricket/pakistan"]) == "cricket/ipl")
        #expect(face("Nothing known", []) == nil)
    }
}

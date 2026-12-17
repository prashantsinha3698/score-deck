import Foundation
import Testing
@testable import ScoreDeckCore

@Suite struct RefreshTests {
    let now = time("2026-12-16T11:00:00Z")

    func live(_ format: CricketFormat = .odi, start: String = "2026-12-16T08:30:00Z", status: String = "") -> CricketMatch {
        CricketMatch(id: "m", name: "India vs X, 2nd ODI", format: format, status: status, venue: "", start: time(start), teams: [.init(name: "India", short: "IND"), .init(name: "X", short: "X")], innings: [.init(teamIndex: 0, runs: 1, wickets: 0, overs: 1)], started: true, ended: false)
    }
    func data(_ match: CricketMatch, fetched: Date, used: Int = 20) -> AppData {
        var d = AppData()
        d.cricketSearches["India"] = Cached([CricketSeries(id: "s", name: "X tour of India", start: match.start.addingTimeInterval(-86400), end: now.addingTimeInterval(9 * 86400), matchCount: 3)], at: now)
        d.tournaments = Cached([], at: now)
        d.seriesMatches["s"] = Cached([match], at: now)
        d.matchDetails["m"] = Cached(match, at: fetched)
        d.quota = CricketQuota(used: used, limit: 100, at: now)
        return d
    }

    @Test func neverOverspendsWhilePlayLasts() throws {
        for used in [0, 20, 50, 80] {
            let match = live()
            let interval = try #require(RefreshRules.cricketInterval([match, match], quota: .init(used: used, limit: 100, at: now), now: now))
            let playLeft = match.format.playLength - now.timeIntervalSince(match.start)
            if interval < 3600 { #expect(2 * playLeft / interval <= Double(100 - used - RefreshRules.reserve) + 0.01) }
            #expect(interval >= 180)
        }
    }
    @Test func stopsAtReserveAndResumesNextDay() {
        let quota = CricketQuota(used: 90, limit: 100, at: now)
        #expect(RefreshRules.cricketInterval([live()], quota: quota, now: now) == nil)
        #expect(RefreshRules.cricketInterval([live()], quota: quota, now: now.addingTimeInterval(86400)) != nil)
        let jobs = RefreshRules.due(data(live(), fetched: .distantPast, used: 90), now: now)
        #expect(jobs.allSatisfy { $0.cricketCost == 0 })
    }
    @Test func pollsLiveMatchOnlyWhenDue() {
        #expect(RefreshRules.due(data(live(), fetched: now.addingTimeInterval(-3600)), now: now).contains(.cricketMatch("m")))
        #expect(!RefreshRules.due(data(live(), fetched: now.addingTimeInterval(-60)), now: now).contains(.cricketMatch("m")))
    }
    @Test func sleepsOvernightAtStumps() {
        let match = live(.test, start: "2026-12-15T04:00:00Z", status: "Day 2: Stumps")
        let d = data(match, fetched: time("2026-12-16T11:30:00Z"))
        #expect(!RefreshRules.due(d, now: time("2026-12-16T20:00:00Z")).contains(.cricketMatch("m")))
        #expect(RefreshRules.due(d, now: time("2026-12-17T04:01:00Z")).contains(.cricketMatch("m")))
    }
    @Test func fetchesFinalScoreMissedWhileClosed() {
        var ended = live(); ended.ended = true; ended.innings = []
        var d = data(ended, fetched: now)
        d.matchDetails["m"] = Cached(live(), at: now.addingTimeInterval(-9000))
        #expect(d.cricket(now).first?.ended == true)
        #expect(RefreshRules.due(d, now: now).contains(.cricketMatch("m")))
    }
    @Test func footballLivePollingFollowsTheMatch() throws {
        var d = AppData()
        let matches = try FootballDataProvider.parseMatches(fixture("fd_rm"))
        d.clubMatches["football/86"] = Cached(matches, at: now)
        let match = try #require(matches.first { $0.phase == .scheduled }), kickoff = match.kickoff
        d.pitchRefs = Cached([PitchRef(id: "other", kickoff: kickoff, home: .init(id: "x", name: "X"), away: .init(id: "y", name: "Y")), PitchRef(id: "p", kickoff: kickoff, home: .init(id: "h", name: "Deportivo La Coruña"), away: .init(id: "r", name: "Real Madrid"))], at: kickoff)
        #expect(d.pitchRef(for: match)?.id == "p")
        #expect(!RefreshRules.due(d, now: kickoff.addingTimeInterval(-600)).contains(.pitchLive(match.id)))
        #expect(RefreshRules.due(d, now: kickoff.addingTimeInterval(600)).contains(.pitchLive(match.id)))
        // With ESPN on, PitchAPI is asked only about a match that ESPN could not supply.
        #expect(!RefreshRules.due(d, now: kickoff.addingTimeInterval(600), espn: true).contains(.pitchLive(match.id)))
        #expect(RefreshRules.due(d, now: kickoff.addingTimeInterval(600), espn: true, failing: [match.id]).contains(.pitchLive(match.id)))
        d.pitchLive = [match.id: Cached(LiveFootball(id: "p", status: "finished", live: false, events: []), at: kickoff)]
        #expect(!RefreshRules.due(d, now: kickoff.addingTimeInterval(7000)).contains(.pitchLive(match.id)))
    }
    @Test func backoffGrowsAndHonoursRetryAfter() {
        #expect(RefreshRules.backoff(failures: 1, error: .offline, jitter: 0) == 60)
        #expect(RefreshRules.backoff(failures: 4, error: .server(500), jitter: 0) == 480)
        #expect(RefreshRules.backoff(failures: 20, error: .timedOut, jitter: 0) == 3600)
        #expect(RefreshRules.backoff(failures: 1, error: .rateLimited(retryAfter: 90), jitter: 0) == 90)
    }
    @Test func httpStatuses() {
        #expect(FetchError.from(status: 200, retryAfter: nil) == nil)
        #expect(FetchError.from(status: 401, retryAfter: nil) == .unauthorized)
        #expect(FetchError.from(status: 403, retryAfter: nil) == .unauthorized)
        #expect(FetchError.from(status: 404, retryAfter: nil) == .notFound)
        #expect(FetchError.from(status: 429, retryAfter: "12") == .rateLimited(retryAfter: 12))
        #expect(FetchError.from(status: 503, retryAfter: nil) == .server(503))
    }
    @Test func cacheRoundTripAndEnvFile() {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let cache = DiskCache(folder: folder)
        #expect(cache.load().cricketSearches.isEmpty)
        cache.save(data(live(), fetched: now))
        #expect(cache.load().matchDetails["m"]?.value.id == "m")
        try? Data("broken".utf8).write(to: folder.appending(path: "cache-v2.json"))
        #expect(cache.load().cricketSearches.isEmpty)
        #expect(EnvFile.parse("CricketData=a\nPitchAPI = \"b\"\nfootball-data=c=d\n#x=1\nEMPTY=") == [.cricketData: "a", .pitchAPI: "b", .footballData: "c=d"])
    }
}

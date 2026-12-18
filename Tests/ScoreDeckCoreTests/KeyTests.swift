import Foundation
import Testing
@testable import ScoreDeckCore

/// Saving a key asks its service once whether it works. The replies are what each service really sends for a wrong key.
@Suite struct KeyTests {
    private final class Service: HTTPFetching, @unchecked Sendable {
        let reply: Result<Data, FetchError>
        var asked: [(url: URL, headers: [String: String])] = []
        init(_ reply: Result<Data, FetchError>) { self.reply = reply }
        func get(_ url: URL, headers: [String: String]) async throws -> Data { asked.append((url, headers)); return try reply.get() }
    }
    private func test(_ provider: Provider, _ reply: Result<Data, FetchError>) async -> (KeyCheck, Service) {
        let service = Service(reply)
        return (await provider.check("made-up", http: service), service)
    }

    @Test func eachServiceIsAskedOnce() async throws {
        for (provider, host) in [(Provider.cricketData, "api.cricapi.com"), (.footballData, "api.football-data.org"), (.pitchAPI, "api.pitchapi.dev"), (.ballDontLie, "api.balldontlie.io")] {
            let (_, service) = await test(provider, .failure(.offline))
            #expect(service.asked.count == 1 && service.asked[0].url.host() == host)
            // The key goes to its own service only, in the place that service reads.
            #expect(service.asked[0].headers.values.contains("made-up") || service.asked[0].url.query()?.contains("made-up") == true)
        }
    }
    @Test func aWorkingCricketKeySaysWhatIsLeft() async throws {
        let (check, _) = await test(.cricketData, .success(try fixture("cric_series_india")))
        guard case .working(let quota) = check else { Issue.record("\(check)"); return }
        #expect(quota != nil && check.isWorking && check.message == "Working")
    }
    @Test func aWrongKeyIsNotAccepted() async {
        #expect(await test(.cricketData, .success(Data(#"{"status":"failure","reason":"Invalid API Key"}"#.utf8))).0 == .refused)
        #expect(await test(.footballData, .failure(.server(400))).0 == .refused) // "Your API token is invalid."
        #expect(await test(.footballData, .failure(.unauthorized)).0 == .refused)
        #expect(await test(.pitchAPI, .failure(.unauthorized)).0 == .refused)
        #expect(await test(.pitchAPI, .failure(.server(400))).0 == .unsure(.server(400)))
    }
    @Test func aLimitMeansTheKeyIsRight() async {
        #expect(await test(.cricketData, .success(Data(#"{"status":"failure","reason":"hits today exceeded hits limit"}"#.utf8))).0 == .limited)
        #expect(await test(.footballData, .failure(.rateLimited(retryAfter: 60))).0 == .limited)
    }
    @Test func noConnectionIsNotTheKeysFault() async {
        #expect(await test(.footballData, .failure(.offline)).0 == .unsure(.offline))
        #expect(KeyCheck.unsure(.offline).message == "Not tested: no internet connection")
    }
    /// A key that fails never replaces one that works.
    @Test func whichKeysAreKept() {
        for replacing in [false, true] {
            #expect(KeyCheck.working(nil).isKept(replacing: replacing) && KeyCheck.limited.isKept(replacing: replacing) && !KeyCheck.refused.isKept(replacing: replacing))
        }
        #expect(KeyCheck.unsure(.offline).isKept(replacing: false) && !KeyCheck.unsure(.offline).isKept(replacing: true))
    }
    @Test func theExampleFileHoldsNamesAndLinksOnly() throws {
        let text = try String(contentsOf: URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../.env.example"), encoding: .utf8)
        #expect(EnvFile.parse(text).isEmpty)
        for provider in Provider.allCases { #expect(text.contains(provider.signup.absoluteString)) }
        let filled = text.split(separator: "\n").map { $0.hasSuffix("=") ? $0 + "x" : String($0) }.joined(separator: "\n")
        #expect(EnvFile.parse(filled).count == Provider.allCases.count)
    }
}

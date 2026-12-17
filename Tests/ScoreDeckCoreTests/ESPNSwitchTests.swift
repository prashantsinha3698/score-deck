import Foundation
import Testing
@testable import ScoreDeckCore

struct ESPNSwitchTests {
    @Test func knowsESPNsAddresses() {
        for address in [ESPNProvider.site, "https://a.espncdn.com/photo.png", "https://site.web.api.espn.com/x", "https://www.espncricinfo.com/rss/x.xml", "https://fastcast.semfs.engsvc.go.com/x", "https://fcast.espncdn.com/x", "wss://a1.fastcast.semfs.engsvc.go.com:443/x"] {
            #expect(ESPNSwitch.covers(URL(string: address)!), "\(address)")
        }
        for address in ["https://api.football-data.org/v4", "https://www.theguardian.com/football/rss", "https://notespn.com/x", "https://espn.com.example.org/x"] {
            #expect(!ESPNSwitch.covers(URL(string: address)!), "\(address)")
        }
    }
    /// Nothing may be sent before someone chooses to turn it on, so a new switch is off and the request never leaves.
    @Test func offSendsNothing() async {
        let http = HTTPClient(espn: ESPNSwitch())
        await #expect(throws: FetchError.turnedOff) { try await http.get(URL(string: ESPNProvider.site)!, headers: [:]) }
    }
}

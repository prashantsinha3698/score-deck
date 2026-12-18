import CryptoKit
import ScoreDeckCore
import SwiftUI

/// What stands for a team: a national flag, a club badge, a logo on a tile, or a drawn shield when there is no picture anywhere.
package enum Badge: Hashable, Sendable {
    case flag(URL), crest(URL), tile(URL, colour: String), none
    package var url: URL? { switch self { case .flag(let u), .crest(let u), .tile(let u, _): u; case .none: nil } }

    /// Badges drawn in white, which would vanish on a light page.
    private static let white = ["london spirit", "mi london", "trent rockets", "southern brave", "san francisco unicorns", "seattle orcas"]
    private init(crest: URL, of team: String) {
        let name = team.lowercased()
        self = Self.white.contains { name.hasPrefix($0) } ? .tile(crest, colour: "2B2438") : .crest(crest)
    }
    package init(cricketer team: String, image: URL? = nil) {
        self = Flags.url(team).map(Badge.flag) ?? (Catalogue.picture(cricketer: team) ?? image).map { Badge(crest: $0, of: team) } ?? .none
    }
    /// League logos are made for white paper, apart from the PSL's. So are the Jazz's and the 76ers'.
    package init(_ entry: CatalogueEntry) {
        switch entry.kind {
        case .team: self = entry.sport == .cricket ? Badge(cricketer: entry.name) : ["UTA", "PHI"].contains(entry.short) && entry.sport == .basketball ? entry.crest.map { .tile($0, colour: "FFFFFF") } ?? .none : entry.crest.map(Badge.init(club:)) ?? .none
        case .league: self = entry.crest.map { .tile($0, colour: entry.short == "PSL" ? "14382A" : "FFFFFF") } ?? .none
        case .sport: self = .none
        }
    }
}

/// A shield with a team's short name, for a side with no picture or one that did not load.
package struct Shield: View {
    let short: String
    let size: CGFloat
    package init(_ short: String, size: CGFloat) { self.short = short; self.size = size }
    private static let known = ["RWP": "0E7C66", "WF": "B3202C", "GGW": "D9541E", "UPW": "5A2C91", "WPL": "4B2A91", "100W": "C2185B"]
    private static let others = ["6A3FC8", "1F7A52", "2D6BD0", "B86A00", "B3202C", "0E7C86", "8A3B8F", "4E5D78"]
    /// The same team always gets the same colour. Swift's own hash changes at every launch.
    private var colour: Color { Color(hex: Self.known[short] ?? Self.others[short.unicodeScalars.reduce(7) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF } % Self.others.count]) }
    package var body: some View {
        let text = String(short.prefix(4))
        Text(text).font(.system(size: size * (text.count > 3 ? 0.27 : 0.33), weight: .heavy, design: .rounded)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6)
            .padding(.bottom, size * 0.08).frame(width: size * 0.8, height: size * 0.94)
            .background(ShieldShape().fill(colour.gradient))
            .overlay(ShieldShape().stroke(.white.opacity(0.35), lineWidth: max(0.5, size * 0.03)).padding(size * 0.05))
            .frame(width: size, height: size)
    }
}

private struct ShieldShape: Shape {
    func path(in box: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: box.midX, y: box.minY))
        path.addQuadCurve(to: CGPoint(x: box.maxX, y: box.minY + box.height * 0.1), control: CGPoint(x: box.maxX - box.width * 0.2, y: box.minY + box.height * 0.12))
        path.addLine(to: CGPoint(x: box.maxX, y: box.minY + box.height * 0.5))
        path.addQuadCurve(to: CGPoint(x: box.midX, y: box.maxY), control: CGPoint(x: box.maxX, y: box.minY + box.height * 0.84))
        path.addQuadCurve(to: CGPoint(x: box.minX, y: box.minY + box.height * 0.5), control: CGPoint(x: box.minX, y: box.minY + box.height * 0.84))
        path.addLine(to: CGPoint(x: box.minX, y: box.minY + box.height * 0.1))
        path.addQuadCurve(to: CGPoint(x: box.midX, y: box.minY), control: CGPoint(x: box.minX + box.width * 0.2, y: box.minY + box.height * 0.12))
        return path
    }
}

package enum Flags {
    /// Names that differ from Apple's English region names, plus the home nations.
    private static let special = ["england": "gb-eng", "scotland": "gb-sct", "wales": "gb-wls", "great britain": "gb", "uk": "gb", "usa": "us", "united states of america": "us", "uae": "ae", "u.a.e.": "ae",
                                  "monte carlo": "mc", "holland": "nl", "turkey": "tr", "türkiye": "tr", "hong kong": "hk", "korea": "kr", "ireland": "ie", "china": "cn", "macau": "mo", "czech republic": "cz", "ivory coast": "ci"]
    private static let regions: [String: String] = {
        let english = Locale(identifier: "en_US")
        return Dictionary(Locale.Region.isoRegions.filter { $0.identifier.count == 2 }.compactMap { region in
            english.localizedString(forRegionCode: region.identifier).map { ($0.lowercased(), region.identifier.lowercased()) }
        }, uniquingKeysWith: { first, _ in first })
    }()
    /// Nil for sides with no national flag, such as the West Indies.
    package static func url(_ country: String) -> URL? {
        let name = country.lowercased().replacing(" women", with: "").trimmingCharacters(in: .whitespaces)
        guard let code = special[name] ?? regions[name] else { return nil }
        // The second set draws India's wheel correctly on macOS but leaves out England, Scotland and Wales.
        return code.hasPrefix("gb-") ? URL(string: "https://cdn.jsdelivr.net/gh/lipis/flag-icons@7.5.0/flags/4x3/\(code).svg")
            : URL(string: "https://cdn.jsdelivr.net/npm/country-flag-icons@1.5.19/3x2/\(code.uppercased()).svg")
    }
}

package enum F1Team: String, CaseIterable {
    case mclaren, mercedes, redbullracing, ferrari, williams, alpine, astonmartin, haasf1team, audi, cadillac, racingbulls
    package init?(_ name: String) {
        let text = name.lowercased()
        let match: F1Team? = if text.contains("racing bulls") || text.hasPrefix("rb ") || text == "rb" { .racingbulls }
            else if text.contains("red bull") { .redbullracing }
            else if text.contains("haas") { .haasf1team }
            else if text.contains("aston") { .astonmartin }
            else { Self.allCases.first { text.contains($0.rawValue) } }
        guard let match else { return nil }
        self = match
    }
    package var colour: String {
        switch self {
        case .mclaren: "F47600"; case .mercedes: "00A894"; case .redbullracing: "2B4C9B"; case .ferrari: "D40E1F"; case .williams: "1868DB"; case .alpine: "0090D0"
        case .astonmartin: "1E7A68"; case .haasf1team: "6E7376"; case .audi: "D9202A"; case .cadillac: "4A4A4D"; case .racingbulls: "4C74D9"
        }
    }
    package var badge: Badge {
        URL(string: "https://media.formula1.com/image/upload/c_lfill,w_128/q_auto/v1740000001/common/f1/2026/\(rawValue)/2026\(rawValue)logowhite.webp").map { .tile($0, colour: colour) } ?? .none
    }
}

extension Badge {
    package init(_ team: CricketTeam) { self.init(cricketer: team.name, image: team.image) }
    package init(_ team: FootballTeam) { self = team.image.map(Badge.init(club:)) ?? .none }
    package init(_ side: Game.Side) { self.init(team: side.team) }
    package init(team id: String) { self = Catalogue.entry(id).map(Badge.init) ?? .none }
    /// Juventus and Tottenham wear black and navy, which would vanish on a dark page.
    private init(club: URL) { self = ["109.png", "109.svg", "73.png", "73.svg"].contains(club.lastPathComponent) ? .tile(club, colour: "FFFFFF") : .crest(club) }
    package init(country: String) { self = Flags.url(country).map(Badge.flag) ?? .none }
}

/// Where the app keeps each downloaded picture, named after its address.
package enum ImageFiles {
    package static let folder = "ScoreDeck/Images"
    package static func name(_ url: URL) -> String { SHA256.hash(data: Data(url.absoluteString.utf8)).map { String(format: "%02x", $0) }.joined() }
}

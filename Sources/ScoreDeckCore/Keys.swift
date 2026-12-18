import Foundation
import Security

public enum Provider: String, CaseIterable, Codable, Sendable, Identifiable {
    case cricketData, footballData, pitchAPI, ballDontLie
    public var id: String { rawValue }
    public var name: String {
        switch self { case .cricketData: "CricketData"; case .footballData: "football-data.org"; case .pitchAPI: "PitchAPI"; case .ballDontLie: "BALLDONTLIE" }
    }
    public var purpose: String {
        switch self {
        case .cricketData: "cricket"
        case .footballData: "football fixtures and tables"
        case .pitchAPI: "live football scores"
        case .ballDontLie: "basketball"
        }
    }
    public var signup: URL {
        switch self {
        case .cricketData: URL(string: "https://cricketdata.org/signup.aspx")!
        case .footballData: URL(string: "https://www.football-data.org/client/register")!
        case .pitchAPI: URL(string: "https://pitchapi.dev/get-api-key")!
        case .ballDontLie: URL(string: "https://app.balldontlie.io/signup")!
        }
    }
}

// What the Keys page says about each service.
extension Provider {
    public var about: String {
        switch self {
        case .cricketData: "Cricket fixtures, results and tables. Free, 100 requests a day."
        case .footballData: "Football fixtures, results and tables. Free, 10 requests a minute."
        case .pitchAPI: "Live football scores. Free, 15,000 requests a day."
        case .ballDontLie: "Basketball fixtures, results and scores. Free, 5 requests a minute."
        }
    }
    public var site: String { signup.host()!.replacing("www.", with: "").replacing("app.", with: "") }
    public var whereToCopy: String {
        switch self {
        case .cricketData: "Copy the API key from your member page"
        case .footballData: "Copy the API token from the email they send you"
        case .pitchAPI: "Copy the API key they show you"
        case .ballDontLie: "Copy the API key from your account page"
        }
    }
    public var without: String {
        switch self {
        case .cricketData: "Without it: no cricket."
        case .footballData: "Without it: no football fixtures or tables, only your clubs' cup matches."
        case .pitchAPI: "Without it: no live football scores while ESPN is off."
        case .ballDontLie: "Without it: no basketball while ESPN is off."
        }
    }
    public var lane: Job.Lane { switch self { case .cricketData: .cricket; case .footballData: .footballData; case .pitchAPI: .pitch; case .ballDontLie: .ballDontLie } }

    /// Makes one request with the key and says how it went.
    public func check(_ key: String, http: any HTTPFetching) async -> KeyCheck {
        do {
            switch self {
            case .cricketData:
                let reply = try await CricketProvider(http: http, key: key).series(search: "India")
                guard let used = reply.used, let limit = reply.limit else { return .working(nil) }
                return .working(CricketQuota(used: used, limit: limit, at: .now))
            case .footballData: try await FootballDataProvider(http: http, key: key).test()
            case .pitchAPI: try await PitchProvider(http: http, key: key).test()
            case .ballDontLie: try await BallDontLieProvider(http: http, key: key).test()
            }
            return .working(nil)
        } catch {
            return switch error as? FetchError ?? .badData {
            case .unauthorized: .refused
            case .server(400) where self == .footballData: .refused // its answer to a token it does not know
            case .rateLimited: .limited
            case let other: .unsure(other)
            }
        }
    }
}

/// What a service said about a key.
public enum KeyCheck: Equatable, Sendable {
    case working(CricketQuota?), limited, refused
    /// The service could not be asked, which says nothing about the key.
    case unsure(FetchError)
    public var isWorking: Bool { if case .working = self { true } else { false } }
    public var message: String {
        switch self {
        case .working: "Working"
        case .limited: "The key is right, but its request limit is used up for now"
        case .refused: "This key was not accepted. Check that all of it was copied."
        case .unsure(let error): "Not tested: \(error.message.prefix(1).lowercased() + error.message.dropFirst())"
        }
    }
    /// A key that might not work must never replace one that does.
    public func isKept(replacing: Bool) -> Bool {
        switch self { case .working, .limited: true; case .refused: false; case .unsure: !replacing }
    }
}

public enum EnvFile {
    public static func parse(_ text: String) -> [Provider: String] {
        var keys: [Provider: String] = [:]
        for line in text.split(whereSeparator: \.isNewline) {
            let parts = line.split(separator: "=", maxSplits: 1)
            guard parts.count == 2, !line.hasPrefix("#") else { continue }
            let name = parts[0].lowercased().filter(\.isLetter)
            let value = parts[1].trimmingCharacters(in: CharacterSet(charactersIn: " \t\"'"))
            guard !value.isEmpty else { continue }
            if name.contains("cric") { keys[.cricketData] = value }
            else if name.contains("pitch") { keys[.pitchAPI] = value }
            else if name.contains("balldontlie") { keys[.ballDontLie] = value }
            else if name.contains("footballdata") { keys[.footballData] = value }
        }
        return keys
    }
}

public enum Keychain {
    private static func query(_ provider: Provider) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "app.scoredeck.keys", kSecAttrAccount as String: provider.rawValue]
    }
    public static func read(_ provider: Provider) -> String? {
        var q = query(provider)
        q[kSecReturnData as String] = true
        var item: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
    @discardableResult public static func write(_ value: String?, for provider: Provider) -> Bool {
        SecItemDelete(query(provider) as CFDictionary)
        guard let value, !value.isEmpty else { return true }
        var q = query(provider)
        q[kSecValueData as String] = Data(value.utf8)
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }
}

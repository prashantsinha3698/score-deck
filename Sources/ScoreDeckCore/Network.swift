import Foundation
import Synchronization

/// Messages here are shown to the user and must never include a URL: CricketData's URL contains the key.
public enum FetchError: Error, Equatable, Sendable {
    case missingKey, unauthorized, notFound, offline, timedOut, turnedOff
    case rateLimited(retryAfter: TimeInterval?)
    case server(Int)
    case badData
    case provider(String)

    public var message: String {
        switch self {
        case .missingKey: "Add a key in Settings"
        case .unauthorized: "The key was not accepted"
        case .notFound: "Not available from this source"
        case .offline: "No internet connection"
        case .timedOut: "The source took too long to respond"
        case .turnedOff: "ESPN is turned off in Settings"
        case .rateLimited: "Request limit reached, waiting"
        case .server(let code): "The source had a problem (\(code))"
        case .badData: "The source sent something unexpected"
        case .provider(let text): text
        }
    }

    static func from(status: Int, retryAfter: String?) -> FetchError? {
        switch status {
        case 200..<300: nil
        case 401, 403: .unauthorized
        case 404: .notFound
        case 429: .rateLimited(retryAfter: retryAfter.flatMap(TimeInterval.init))
        default: .server(status)
        }
    }
}

public protocol HTTPFetching: Sendable {
    func get(_ url: URL, headers: [String: String]) async throws -> Data
}

/// Whether anything may be sent to ESPN. It starts off, because ESPN's terms do not allow automated access and only the person using the app can decide about that.
/// Every request and picture is checked here, so off means ESPN is never contacted.
public final class ESPNSwitch: Sendable {
    public static let shared = ESPNSwitch()
    private let on = Mutex(false)
    public init() {}
    public var isOn: Bool { get { on.withLock { $0 } } set { on.withLock { $0 = newValue } } }
    public func allows(_ url: URL) -> Bool { isOn || !Self.covers(url) }
    static func covers(_ url: URL) -> Bool {
        guard let host = url.host()?.lowercased() else { return false }
        return ["espn.com", "espncdn.com", "espncricinfo.com", "engsvc.go.com"].contains { host == $0 || host.hasSuffix("." + $0) }
    }
}

public struct HTTPClient: HTTPFetching {
    private let session: URLSession
    private let espn: ESPNSwitch
    public init(espn: ESPNSwitch = .shared, patience: TimeInterval = 60) {
        self.espn = espn
        // Ephemeral, so URLs containing a key are never written to a disk cache.
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = patience
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: config)
    }
    public func get(_ url: URL, headers: [String: String]) async throws -> Data {
        guard espn.allows(url) else { throw FetchError.turnedOff }
        var request = URLRequest(url: url)
        request.setValue("ScoreDeck/1.0", forHTTPHeaderField: "User-Agent")
        for (key, value) in headers { request.setValue(value, forHTTPHeaderField: key) }
        let data: Data, response: URLResponse
        do { (data, response) = try await session.data(for: request) }
        catch let error as URLError { throw error.code == .timedOut ? FetchError.timedOut : FetchError.offline }
        guard let http = response as? HTTPURLResponse else { throw FetchError.badData }
        if let error = FetchError.from(status: http.statusCode, retryAfter: http.value(forHTTPHeaderField: "Retry-After")) { throw error }
        return data
    }
}

func decode<T: Decodable>(_ type: T.Type, _ data: Data) throws -> T {
    do { return try JSONDecoder().decode(type, from: data) } catch { throw FetchError.badData }
}

enum Dates {
    static func iso(_ text: String?) -> Date? {
        guard let text else { return nil }
        if let date = try? Date(text, strategy: .iso8601) { return date }
        return try? Date(text, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true))
    }
    /// For "2026-12-16T08:30:00", which the source means as UTC.
    static func utc(_ text: String?) -> Date? { text.flatMap { iso($0.hasSuffix("Z") ? $0 : $0 + "Z") } }
    public static func day(_ text: String) -> Date? { iso(text + "T00:00:00Z") }
    /// CricketData mixes "2026-12-13" and "Dec 27".
    static func loose(_ text: String, year: Int) -> Date? {
        if let date = day(text) { return date }
        let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
        let parts = text.split(separator: " ")
        guard parts.count >= 2, let day = Int(parts[1]), let month = months.firstIndex(of: parts[0].prefix(3).lowercased()) else { return nil }
        return Calendar.utc.date(from: DateComponents(year: year, month: month + 1, day: day))
    }
}

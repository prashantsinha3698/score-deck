import Foundation

public enum ESPNUpdate: Sendable {
    case cricket(event: String, CricketCard)
    case football(event: String, FootballCard)
    /// The card, and the score as the same document gives it.
    case game(event: String, GameCard, Game?)
    /// Every game of a league, by the catalogue's id.
    case games(league: String, [Game])
    /// Nothing changed, but the connection confirmed this is still being followed.
    case alive(ESPNRef)
}

/// One message on ESPN's push connection.
struct PushMessage {
    var op: String, topic: String, sequence: Int?, payload: String, code: Int?, session: String?
    init?(_ text: String) {
        guard let json = try? JSON(Data(text.utf8)), let op = json["op"].string else { return nil }
        self.op = op
        topic = json["tc"].string ?? ""; sequence = json["mid"].int; payload = json["pl"].string ?? ""; code = json["rc"].int; session = json["sid"].string
    }
    /// The changes inside a message. Larger ones arrive compressed.
    func patch() throws -> JSON {
        let body = try JSON(Data(payload.utf8))
        guard body["~c"].int == 1 else { return body["pl"] }
        guard let packed = body["pl"].string.flatMap({ Data(base64Encoded: $0) }), packed.count > 6,
              // Foundation reads bare deflate data, so drop the two-byte zlib header.
              let plain = try? (packed.dropFirst(2) as NSData).decompressed(using: .zlib) as Data else { throw FetchError.badData }
        return try JSON(plain)
    }
}

/// Follows matches over ESPN's WebSocket. It loads a snapshot of each match, then applies every change as it arrives.
public struct ESPNPush: Sendable {
    let http: any HTTPFetching
    public init(http: any HTTPFetching) { self.http = http }

    /// Ends when the connection drops or a change does not fit. The caller decides when to connect again.
    public func updates(_ refs: [ESPNRef]) -> AsyncStream<ESPNUpdate> {
        AsyncStream { continuation in
            let task = Task {
                try? await follow(refs) { continuation.yield($0) }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func follow(_ refs: [ESPNRef], yield: @Sendable (ESPNUpdate) -> Void) async throws {
        let host = try JSON(await http.get(URL(string: "https://fastcast.semfs.engsvc.go.com/public/websockethost")!, headers: [:]))
        guard let name = host["ip"].string, name.hasSuffix(".fastcast.semfs.engsvc.go.com"), let port = host["securePort"].int, let token = host["token"].string else { throw FetchError.badData }
        var address = URLComponents()
        address.scheme = "wss"; address.host = name; address.port = port; address.path = "/FastcastService/pubsub/profiles/12000"
        address.queryItems = [URLQueryItem(name: "TrafficManager-Token", value: token)]
        address.percentEncodedQuery = address.percentEncodedQuery?.replacing("+", with: "%2B")
        guard let url = address.url, ESPNSwitch.shared.allows(url) else { throw FetchError.turnedOff }

        let session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        let socket = session.webSocketTask(with: url)
        socket.maximumMessageSize = 8_000_000
        socket.resume()
        // The service sends a heartbeat about every 10 seconds, so a minute of silence means the connection is dead.
        let heard = Heard()
        let watchdog = Task {
            while !Task.isCancelled {
                try await Task.sleep(for: .seconds(15))
                if await heard.silence > 60 { socket.cancel(with: .goingAway, reason: nil); return }
            }
        }
        defer { watchdog.cancel() }

        try await withTaskCancellationHandler {
            try await socket.send(.string(#"{"op":"C"}"#))
            let byTopic = Dictionary(refs.map { ($0.topic, $0) }, uniquingKeysWith: { $1 })
            var documents: [String: (json: JSON, sequence: Int)] = [:]
            while !Task.isCancelled {
                guard case .string(let text) = try await socket.receive() else { continue }
                await heard.now()
                guard let message = PushMessage(text) else { continue }
                if message.op == "C" {
                    guard message.code == 200, let id = message.session else { throw FetchError.badData }
                    for ref in refs { try await socket.send(.string(#"{"op":"S","sid":"\#(id)","tc":"\#(ref.topic)"}"#)) }
                    continue
                }
                guard let ref = byTopic[message.topic] else { continue }
                switch message.op {
                case "H":
                    guard let snapshot = URL(string: message.payload), snapshot.scheme == "https", snapshot.host() == "fcast.espncdn.com", let sequence = message.sequence else { throw FetchError.badData }
                    documents[ref.topic] = (try JSON(await http.get(snapshot, headers: [:])), sequence)
                case "R", "P":
                    guard var document = documents.removeValue(forKey: ref.topic), let sequence = message.sequence else { continue }
                    if sequence > document.sequence {
                        guard sequence == document.sequence + 1 else { throw FetchError.badData } // missed one
                        try document.json.apply(patch: message.patch())
                        document.sequence = sequence
                    }
                    documents[ref.topic] = document
                case "I":
                    if let sequence = message.sequence, let last = documents[ref.topic]?.sequence, sequence > last {
                        guard sequence == last + 1 else { throw FetchError.badData }
                        documents[ref.topic]?.sequence = sequence
                    }
                    if documents[ref.topic] != nil { yield(.alive(ref)) }
                    continue
                default: continue
                }
                guard let json = documents[ref.topic]?.json else { continue }
                switch ref.sport {
                case .cricket: yield(.cricket(event: ref.event, try ESPNProvider.cricket(json)))
                case .soccer: yield(.football(event: ref.event, try ESPNProvider.football(json)))
                case .basketball:
                    let league = "\(ref.sport.rawValue)/\(ref.league)"
                    yield(ref.event.isEmpty ? .games(league: league, try ESPNProvider.pushedGames(json, league: league)) : .game(event: ref.event, try ESPNProvider.gameCard(json), ESPNProvider.cardGame(json, league: league)))
                }
            }
        } onCancel: { socket.cancel(with: .goingAway, reason: nil) }
    }

    private actor Heard {
        private var last = Date.now
        func now() { last = .now }
        var silence: TimeInterval { Date.now.timeIntervalSince(last) }
    }
}

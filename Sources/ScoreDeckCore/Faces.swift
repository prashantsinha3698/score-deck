import Foundation

/// A player's or manager's photo from Wikimedia Commons, where every picture is free to use as long as its author is named.
public struct Face: Codable, Hashable, Sendable {
    /// Nil when nobody has shared a photo, so that the app does not keep asking.
    public var photo: URL?
    /// Where the photo, its author and its licence are described.
    public var page: URL?
    /// "Daeri, CC BY-SA 4.0"
    public var credit: String?
    public init(photo: URL? = nil, page: URL? = nil, credit: String? = nil) { self.photo = photo; self.page = page; self.credit = credit }
}

/// Someone who has managed a club, and when.
public struct Manager: Codable, Hashable, Sendable {
    public var name: String
    public var from: Date?
    public var until: Date?
    public var face: Face
    public init(name: String, from: Date? = nil, until: Date? = nil, face: Face = Face()) { self.name = name; self.from = from; self.until = until; self.face = face }
    /// Whoever was in charge on that day. An old record can be left open, so the latest to start wins.
    public static func inCharge(_ all: [Manager], on date: Date) -> Manager? {
        all.filter { ($0.from ?? .distantPast) <= date && ($0.until ?? .distantFuture) >= date }.max { ($0.from ?? .distantPast) < ($1.from ?? .distantPast) }
    }
}

/// Finds photos that ESPN does not have. Wikidata knows many players by their ESPN number, and Wikimedia Commons keeps the pictures. Both are free and need no key.
public struct FaceProvider: Sendable {
    /// Wikidata's name for each kind of ESPN number.
    public enum Group: String, Sendable { case football = "P3681", cricket = "P2697" }
    /// Someone Wikidata does not know by number. `born` is "2003-03-23".
    public struct Wanted: Hashable, Sendable {
        public var id: String, name: String, born: String
        public init(id: String, name: String, born: String) { self.id = id; self.name = name; self.born = born }
    }
    /// What Wikidata answers for one person, before the picture's credit is known.
    struct Found: Equatable { var key: String, person: String, names: Set<String>, file: String? }

    let http: any HTTPFetching
    public init(http: any HTTPFetching) { self.http = http }

    /// Photos by ESPN number. Someone who is not in the answer is not known by number.
    public func faces(_ ids: [String], in group: Group) async throws -> [String: Face] {
        let known = ids.filter(Self.isNumber)
        var found: [Found] = []
        for part in Self.parts(known, of: 60) {
            found += try Self.people(await ask("SELECT ?key ?person ?file WHERE { VALUES ?key { \(part.map { "\"\($0)\"" }.joined(separator: " ")) } ?person wdt:\(group.rawValue) ?key . OPTIONAL { ?person wdt:P18 ?file } }"))
        }
        let files = Dictionary(found.compactMap { row in row.file.map { (row.key, $0) } }, uniquingKeysWith: { first, _ in first })
        let credited = try await credits(Array(Set(files.values)))
        return Dictionary(found.map { ($0.key, files[$0.key].flatMap { credited[$0] } ?? Face()) }, uniquingKeysWith: { first, _ in first })
    }
    /// Footballers by birthday and surname. Everyone asked for is in the answer, with an empty face when nobody fits.
    public func footballers(_ wanted: [Wanted]) async throws -> [String: Face] {
        let dated = wanted.filter { $0.born.wholeMatch(of: /\d{4}-\d\d-\d\d/) != nil }
        var files: [String: String] = [:]
        for part in Self.parts(dated, of: 20) {
            let days = Set(part.map(\.born)).sorted().map { "\"\($0)T00:00:00Z\"^^xsd:dateTime" }.joined(separator: " ")
            let found = try Self.people(await ask("SELECT ?key ?person ?name ?file WHERE { VALUES ?key { \(days) } ?person wdt:P569 ?key ; wdt:P106 wd:Q937857 ; rdfs:label|skos:altLabel ?name . FILTER(LANG(?name) IN (\"en\", \"es\", \"mul\")) OPTIONAL { ?person wdt:P18 ?file } }"))
            for player in part { files[player.id] = Self.match(player, found)?.file }
        }
        let credited = try await credits(Array(Set(files.values)))
        return Dictionary(wanted.map { ($0.id, files[$0.id].flatMap { credited[$0] } ?? Face()) }, uniquingKeysWith: { first, _ in first })
    }
    /// The last few managers of each club, by ESPN's number for it.
    public func managers(_ clubs: [String]) async throws -> [String: [Manager]] {
        let known = clubs.filter(Self.isNumber)
        guard !known.isEmpty else { return [:] }
        let listed = known.compactMap { id in Catalogue.wikidata[id].map { "(\"\(id)\" wd:\($0))" } }.joined(separator: " ")
        let others = known.filter { Catalogue.wikidata[$0] == nil }.map { "\"\($0)\"" }.joined(separator: " ")
        let rows = try await ask("""
            SELECT ?key ?name ?file ?from ?until WHERE { { VALUES (?key ?club) { \(listed) } } UNION { VALUES ?key { \(others) } ?club wdt:P13590 ?key } \
            ?club p:P286 ?term . ?term ps:P286 ?person . ?person wdt:P31 wd:Q5 ; rdfs:label ?name . FILTER NOT EXISTS { ?person wdt:P570 ?died } FILTER(LANG(?name) = "en") \
            OPTIONAL { ?term pq:P580 ?from } OPTIONAL { ?term pq:P582 ?until } OPTIONAL { ?person wdt:P18 ?file } FILTER(!BOUND(?until) || YEAR(?until) >= \(Calendar.utc.component(.year, from: .now) - 1)) }
            """)
        let terms = Self.terms(rows), credited = try await credits(Array(Set(terms.values.joined().compactMap(\.file))))
        return terms.mapValues { $0.map { term in var manager = term.manager; manager.face = term.file.flatMap { credited[$0] } ?? Face(); return manager } }
    }

    // MARK: Reading

    static func people(_ root: JSON) -> [Found] {
        var found: [String: Found] = [:], order: [String] = []
        for row in root["results"]["bindings"].array {
            guard let key = row["key"]["value"].string, let person = row["person"]["value"].string else { continue }
            let id = key + person
            if found[id] == nil { found[id] = Found(key: String(key.prefix { $0 != "T" }), person: person, names: [], file: file(row)); order.append(id) }
            if let name = row["name"]["value"].string { found[id]?.names.insert(name) }
        }
        return order.compactMap { found[$0] }
    }
    /// Two footballers can share a birthday, so the surname must fit too, and then the one with most names in common is taken. A draw is no match.
    static func match(_ player: Wanted, _ found: [Found]) -> Found? {
        let names = Set(words(player.name))
        guard let surname = words(player.name).last else { return nil }
        let fits = found.filter { $0.key == player.born }.compactMap { person -> (Found, Int)? in
            let best = person.names.map { Set(words($0)) }.filter { $0.contains(surname) }.map { $0.intersection(names).count }.max()
            return best.map { (person, $0) }
        }
        guard let most = fits.map(\.1).max() else { return nil }
        let best = fits.filter { $0.1 == most }
        return best.count == 1 ? best[0].0 : nil
    }
    static func terms(_ root: JSON) -> [String: [(manager: Manager, file: String?)]] {
        var terms: [String: [(manager: Manager, file: String?)]] = [:]
        for row in root["results"]["bindings"].array {
            guard let key = row["key"]["value"].string, let name = row["name"]["value"].string else { continue }
            let manager = Manager(name: name, from: Dates.iso(row["from"]["value"].string), until: Dates.iso(row["until"]["value"].string))
            if terms[key]?.contains(where: { $0.manager == manager }) != true { terms[key, default: []].append((manager, file(row))) }
        }
        return terms
    }
    static func credits(_ root: JSON) -> [String: Face] {
        let pages = root["query"]["pages"].array.compactMap { page -> (String, Face)? in
            let info = page["imageinfo"][0]
            guard let title = page["title"].string, let thumb = info["thumburl"].string, var address = URLComponents(string: thumb) else { return nil }
            address.query = nil // only counts visitors
            let author = text(info["extmetadata"]["Artist"]["value"].string ?? ""), licence = text(info["extmetadata"]["LicenseShortName"]["value"].string ?? "")
            return (String(title.dropFirst("File:".count)), Face(photo: address.url, page: info["descriptionurl"].string.flatMap(URL.init), credit: [author, licence].filter { !$0.isEmpty }.joined(separator: ", ")))
        }
        return Dictionary(pages, uniquingKeysWith: { first, _ in first })
    }
    private static func file(_ row: JSON) -> String? {
        row["file"]["value"].string.flatMap { $0.components(separatedBy: "Special:FilePath/").last?.removingPercentEncoding }?.replacing("_", with: " ")
    }
    /// Authors are written as small pieces of web page.
    static func text(_ html: String) -> String {
        let plain = html.replacing(/<[^>]+>/, with: " ").replacing("&amp;", with: "&").replacing("&quot;", with: "\"").replacing("&#039;", with: "'").replacing("&nbsp;", with: " ")
        let line = plain.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return line.count > 60 ? line.prefix(59).trimmingCharacters(in: .whitespaces) + "…" : line
    }
    private static func words(_ name: String) -> [String] { Catalogue.plain(name.replacing("-", with: " ")).split(separator: " ").map(String.init) }
    private static func isNumber(_ id: String) -> Bool { !id.isEmpty && id.allSatisfy { $0.isASCII && $0.isNumber } }
    private static func parts<T>(_ all: [T], of size: Int) -> [[T]] { stride(from: 0, to: all.count, by: size).map { Array(all[$0..<min($0 + size, all.count)]) } }

    // MARK: Asking

    private func ask(_ query: String) async throws -> JSON {
        try JSON(await http.get(Self.url("https://query.wikidata.org/sparql", ["format": "json", "query": query]), headers: ["Accept": "application/sparql-results+json"]))
    }
    private func credits(_ files: [String]) async throws -> [String: Face] {
        var all: [String: Face] = [:]
        for part in Self.parts(files.sorted(), of: 25) {
            let url = Self.url("https://commons.wikimedia.org/w/api.php", ["action": "query", "format": "json", "formatversion": "2", "prop": "imageinfo", "iiprop": "url|extmetadata", "iiextmetadatafilter": "Artist|LicenseShortName", "iiurlwidth": "960",
                                                                          "titles": part.map { "File:" + $0 }.joined(separator: "|")])
            all.merge(Self.credits(try JSON(await http.get(url, headers: [:])))) { first, _ in first }
        }
        return all
    }
    /// File names can hold a plus sign or an ampersand, which URLComponents would leave alone.
    static func url(_ address: String, _ items: [String: String]) -> URL {
        var parts = URLComponents(string: address)!
        func safe(_ text: String) -> String { text.addingPercentEncoding(withAllowedCharacters: .alphanumerics.intersection(.init(charactersIn: "\u{0}"..."\u{7F}")).union(.init(charactersIn: "-._~"))) ?? "" }
        parts.percentEncodedQuery = items.sorted { $0.key < $1.key }.map { "\(safe($0.key))=\(safe($0.value))" }.joined(separator: "&")
        return parts.url!
    }
}

import Foundation
import Testing
@testable import ScoreDeckCore

@Suite struct FaceTests {
    private let replies: JSON
    init() throws { replies = try JSON(fixture("wikidata_faces")) }

    @Test func playersByNumber() {
        let found = FaceProvider.people(replies["numbers"])
        #expect(found.map(\.key) == ["356000", "286176", "346612"])
        #expect(found.map(\.file) == ["Dean Huijsen 2024.jpg", "Moncayola1.jpg", nil])
    }
    @Test func playersByBirthday() {
        let found = FaceProvider.people(replies["birthdays"])
        func match(_ name: String, _ born: String) -> FaceProvider.Found? { FaceProvider.match(.init(id: "1", name: name, born: born), found) }
        #expect(match("Álvaro Carreras", "2003-03-23")?.file == "ÁlvaroCarreras.jpg") // he used to be known by another surname
        #expect(match("Diego Rico", "1993-02-23")?.file == "Diego Rico 2019.png") // another Diego was born that day
        #expect(match("Enrique Barja", "1997-04-01")?.file == "Kike Barja.jpg")
        let herrera = match("Sergio Herrera", "1993-06-05")
        #expect(herrera?.person.hasSuffix("Q24279005") == true && herrera?.file == nil) // not the older Sergio Herrera, who has a photo
        #expect(match("Raúl García", "2000-11-03") == nil) // two fit equally well, so neither is shown
        #expect(match("Unai Santos", "2005-11-02") == nil && match("Unai Santos", "") == nil)
    }
    @Test func photosNameTheirAuthor() throws {
        let faces = FaceProvider.credits(replies["credits"])
        #expect(faces.count == 2)
        let face = try #require(faces["Moncayola1.jpg"])
        #expect(face.photo?.absoluteString == "https://thumb.wikimedia.org/wikipedia/commons/thumb/f/fb/Moncayola1.jpg/500px-Moncayola1.jpg")
        #expect(face.credit == "Daeri, CC0" && face.page?.absoluteString == "https://commons.wikimedia.org/wiki/File:Moncayola1.jpg")
        #expect(faces["Dean Huijsen 2024.jpg"]?.credit == "CC BY-SA 4.0")
    }
    @Test func whoWasInCharge() {
        let terms = FaceProvider.terms(replies["managers"]).mapValues { $0.map(\.manager) }
        func manager(_ club: String, _ date: String) -> String? { Manager.inCharge(terms[club] ?? [], on: time(date))?.name }
        #expect(manager("360", "2026-12-19T12:00:00Z") == "Mauricio Pochettino" && manager("360", "2026-11-01T12:00:00Z") == "Michael Carrick" && manager("360", "2025-03-01T12:00:00Z") == "Ruben Amorim")
        #expect(manager("360", "2026-01-09T12:00:00Z") == nil) // between two managers
        #expect(manager("86", "2026-12-19T12:00:00Z") == "José Mourinho") // an end before its start is a slip in the record
    }
    private final class Service: HTTPFetching, @unchecked Sendable {
        var replies: [JSON], asked: [URL] = []
        init(_ replies: [JSON]) { self.replies = replies }
        func get(_ url: URL, headers: [String: String]) async throws -> Data { asked.append(url); return try JSONSerialization.data(withJSONObject: replies.removeFirst().any) }
    }
    @Test func askingInOneGo() async throws {
        let service = Service([replies["numbers"], replies["credits"]])
        let faces = try await FaceProvider(http: service).faces(["356000", "286176", "346612", "999", "x\" }"], in: .football)
        #expect(faces.count == 3 && faces["346612"] == Face() && faces["999"] == nil)
        #expect(faces["356000"]?.photo != nil && service.asked.count == 2 && service.asked.map { $0.host() } == ["query.wikidata.org", "commons.wikimedia.org"])
        #expect(service.asked[0].query()?.contains("999") == true && service.asked[0].query(percentEncoded: false)?.contains("x\"") == false)
        #expect(try await FaceProvider(http: Service([])).faces([], in: .football).isEmpty)
    }
    @Test func addressesKeepOddFileNames() {
        let url = FaceProvider.url("https://commons.wikimedia.org/w/api.php", ["titles": "File:A+B & C.jpg|File:Ü.jpg"])
        #expect(url.absoluteString == "https://commons.wikimedia.org/w/api.php?titles=File%3AA%2BB%20%26%20C.jpg%7CFile%3A%C3%9C.jpg")
    }
    @Test func everyClubHasAWikidataNumber() {
        #expect(Catalogue.footballClubs.allSatisfy { Catalogue.wikidata[$0.espn ?? ""] != nil })
        #expect(Set(Catalogue.wikidata.values).count == Catalogue.wikidata.count)
    }
    @Test func squadBirthdays() throws {
        let root = try JSON(Data(#"{"athletes":[{"id":"310637","dateOfBirth":"2003-03-23T08:00Z"},{"id":"5"}]}"#.utf8))
        #expect(ESPNProvider.parseBirthdays(root) == ["310637": "2003-03-23"])
    }
}

extension JSON {
    /// Back to what Foundation writes.
    fileprivate var any: Any {
        switch self { case .null: NSNull(); case .bool(let b): b; case .number(let n): n; case .string(let s): s; case .array(let a): a.map(\.any); case .object(let o): o.mapValues(\.any) }
    }
}

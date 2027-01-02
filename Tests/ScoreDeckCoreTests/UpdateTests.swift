import CryptoKit
import Foundation
import Testing
@testable import ScoreDeckCore

@Suite struct UpdateTests {
    static let sum = String(repeating: "ab", count: 32)
    /// What GitHub answers, cut down to what is read.
    func answer(tag: String = "v2.06.0", file: String = "ScoreDeck-2.6.0.zip", digest: String? = "sha256:\(sum)", size: Int = 6_433_809, draft: Bool = false, early: Bool = false,
                url: String = "https://github.com/prashantsinha3698/score-deck/releases/download/v2.06.0/ScoreDeck-2.6.0.zip",
                page: String = "https://github.com/prashantsinha3698/score-deck/releases/tag/v2.06.0") -> Data {
        let digest = digest.map { "\"\($0)\"" } ?? "null"
        return Data(#"{"tag_name":"\#(tag)","html_url":"\#(page)","draft":\#(draft),"prerelease":\#(early),"assets":[{"name":"ScoreDeck-2.6.0-checksums.txt","size":172,"digest":"sha256:00","browser_download_url":"https://github.com/a"},{"name":"\#(file)","size":\#(size),"digest":\#(digest),"browser_download_url":"\#(url)"}]}"#.utf8)
    }

    @Test func comparesVersions() throws {
        func v(_ text: String) throws -> Version { try #require(Version(text)) }
        #expect(try v("v2.06.0") == v("2.6.0") && v("2.6") == v("2.6.0") && v("2.6.0").description == "2.6.0")
        #expect(try v("2.5.0") < v("2.6.0") && v("2.9.9") < v("2.10.0") && v("2.10.0") < v("3.0.0"))
        #expect(try !(v("2.6.0") < v("v2.06.0")))
        for text in ["", "v", "two", "2..1", "2.-1.0", "2.6.0-beta", "1.2.3.4"] { #expect(Version(text) == nil, "\(text)") }
    }

    @Test func readsTheLatestRelease() throws {
        let release = try Release.parse(answer())
        #expect(release.version == Version("2.6.0"))
        #expect(release.page.absoluteString == "https://github.com/prashantsinha3698/score-deck/releases/tag/v2.06.0")
        let package = try #require(release.package)
        #expect(package.url.lastPathComponent == "ScoreDeck-2.6.0.zip" && package.size == 6_433_809 && package.sha256 == Self.sum)
    }

    /// Without all of these it can still be downloaded by hand, so the release itself is kept.
    @Test func installsOnlyWhatCanBeChecked() throws {
        #expect(try Release.parse(answer(digest: nil)).package == nil)
        #expect(try Release.parse(answer(digest: "md5:abc")).package == nil)
        #expect(try Release.parse(answer(digest: "sha256:abc")).package == nil)
        #expect(try Release.parse(answer(file: "ScoreDeck-2.5.0.zip")).package == nil)
        #expect(try Release.parse(answer(size: 900_000_000)).package == nil)
        for url in ["http://github.com/prashantsinha3698/score-deck/releases/download/v2.06.0/ScoreDeck-2.6.0.zip", "https://github.com.evil.example/prashantsinha3698/score-deck/releases/download/a.zip",
                    "https://github.com/someone/else/releases/download/v2.06.0/ScoreDeck-2.6.0.zip", "https://github.com/prashantsinha3698/score-deck/releases/download/../../../../someone/else/a.zip"] {
            #expect(try Release.parse(answer(url: url)).package == nil, "\(url)")
        }
        #expect(try Release.parse(answer(page: "https://evil.example/")).page == Release.Source.gitHub.latestPage)
    }

    @Test func ignoresDraftsAndEarlyVersions() {
        #expect(throws: FetchError.badData) { try Release.parse(answer(draft: true)) }
        #expect(throws: FetchError.badData) { try Release.parse(answer(early: true)) }
        #expect(throws: FetchError.badData) { try Release.parse(answer(tag: "nightly")) }
        #expect(throws: FetchError.badData) { try Release.parse(Data("<html>".utf8)) }
    }

    @Test func checksOnceADay() {
        let now = time("2027-01-02T12:00:00Z")
        #expect(Release.isCheckDue(last: nil, now: now))
        #expect(!Release.isCheckDue(last: now - 23 * 3600, now: now))
        #expect(Release.isCheckDue(last: now - 24 * 3600, now: now))
        #expect(Release.isCheckDue(last: now + 3600, now: now)) // the clock was put back
    }

    // MARK: The package

    /// Makes a small signed app, zipped the way release.sh does it.
    struct Made { let folder: URL, data: Data, package: Release.Package }
    func make(id: String = "app.scoredeck.test", version: String = "2.6.0", minimum: String = "15.0", named: String = "ScoreDeck.app", tamper: Bool = false, sign: Bool = true) throws -> Made {
        let folder = FileManager.default.temporaryDirectory.appending(path: "UpdateTests-\(UUID().uuidString)")
        let app = folder.appending(path: named), inside = app.appending(path: "Contents")
        try FileManager.default.createDirectory(at: inside.appending(path: "MacOS"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: inside.appending(path: "Resources"), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: URL(filePath: "/usr/bin/true"), to: inside.appending(path: "MacOS/ScoreDeck"))
        try Data("words".utf8).write(to: inside.appending(path: "Resources/Notices.txt"))
        let info = ["CFBundleIdentifier": id, "CFBundleExecutable": "ScoreDeck", "CFBundlePackageType": "APPL", "CFBundleShortVersionString": version, "CFBundleVersion": "32", "LSMinimumSystemVersion": minimum]
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0).write(to: inside.appending(path: "Info.plist"))
        if sign { try run("/usr/bin/codesign", "--force", "--sign", "-", app.path) }
        if tamper { try Data("other words".utf8).write(to: inside.appending(path: "Resources/Notices.txt")) }
        let zip = folder.appending(path: "a.zip")
        try run("/usr/bin/ditto", "-c", "-k", "--keepParent", app.path, zip.path)
        let data = try Data(contentsOf: zip)
        return Made(folder: folder, data: data, package: .init(url: URL(string: "https://github.com/a.zip")!, size: data.count, sha256: SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()))
    }
    func run(_ tool: String, _ arguments: String...) throws {
        let process = Process()
        process.executableURL = URL(filePath: tool); process.arguments = arguments
        process.standardError = FileHandle.nullDevice
        try process.run(); process.waitUntilExit()
        #expect(process.terminationStatus == 0)
    }
    func unpack(_ made: Made, data: Data? = nil, from current: String = "2.5.0") throws -> URL {
        let staging = made.folder.appending(path: "staging")
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
        return try UpdatePackage.unpack(data ?? made.data, made.package, version: Version("2.6.0")!, replacing: Version(current)!, id: "app.scoredeck.test", in: staging)
    }

    @Test func acceptsAGoodPackage() throws {
        let made = try make(); defer { try? FileManager.default.removeItem(at: made.folder) }
        let app = try unpack(made)
        #expect(app.lastPathComponent == "ScoreDeck.app" && UpdatePackage.isPublished(app))
        #expect(try FileManager.default.contentsOfDirectory(atPath: app.deletingLastPathComponent().path) == ["ScoreDeck.app"])
        #expect(!UpdatePackage.isPublished(URL(filePath: "/usr/bin/true"))) // signed by someone
    }

    @Test func refusesABrokenDownload() throws {
        let made = try make(); defer { try? FileManager.default.removeItem(at: made.folder) }
        var changed = made.data; changed[changed.count / 2] ^= 1
        #expect(throws: UpdateError.damaged) { try unpack(made, data: changed) }
        #expect(throws: UpdateError.damaged) { try unpack(made, data: made.data.dropLast()) }
    }

    @Test func refusesTheWrongApp() throws {
        func refused(_ made: Made, from current: String = "2.5.0", _ error: UpdateError = .wrongApp) { #expect(throws: error) { try unpack(made, from: current) }; try? FileManager.default.removeItem(at: made.folder) }
        refused(try make(id: "app.other"))
        refused(try make(version: "2.4.0"))           // not what the release said
        refused(try make(named: "Other.app"))
        refused(try make(tamper: true))               // changed after it was signed
        refused(try make(), from: "2.6.0")            // never the same again, or older
        refused(try make(), from: "2.7.0")
        refused(try make(minimum: "99.0"), .needsNewerMac)
    }

    @Test func swapsTheAppAndKeepsTheOldOneIfThatFails() throws {
        let old = try make(version: "2.5.0"), new = try make()
        defer { for made in [old, new] { try? FileManager.default.removeItem(at: made.folder) } }
        func version(_ app: URL) throws -> String? { try (PropertyListSerialization.propertyList(from: Data(contentsOf: app.appending(path: "Contents/Info.plist")), format: nil) as? [String: Any])?["CFBundleShortVersionString"] as? String }
        let installed = old.folder.appending(path: "ScoreDeck.app"), fresh = try unpack(new)
        #expect(throws: UpdateError.notAllowed) { try UpdatePackage.swap(installed, for: new.folder.appending(path: "missing.app")) }
        #expect(try version(installed) == "2.5.0")
        try UpdatePackage.swap(installed, for: fresh)
        #expect(try version(installed) == "2.6.0")
        #expect(try FileManager.default.contentsOfDirectory(atPath: old.folder.path).sorted() == ["ScoreDeck.app", "a.zip"]) // nothing left beside it
    }

    // MARK: Open at login

    @Test func opensAtLoginAfterAnUpdate() {
        // An update can make macOS forget, so it is asked again once. Otherwise what macOS says wins: it may have been removed there on purpose.
        #expect(LoginWish.atLaunch(wanted: true, isOn: false, isNewBuild: true) == .register)
        #expect(LoginWish.atLaunch(wanted: true, isOn: false, isNewBuild: false) == .remember(false))
        #expect(LoginWish.atLaunch(wanted: nil, isOn: true, isNewBuild: true) == .remember(true))
        #expect(LoginWish.atLaunch(wanted: true, isOn: true, isNewBuild: true) == nil)
        #expect(LoginWish.atLaunch(wanted: false, isOn: false, isNewBuild: true) == nil)
        #expect(LoginWish.atLaunch(wanted: nil, isOn: false, isNewBuild: true) == nil)
    }
}

import CryptoKit
import Foundation
import Security

/// "2.6.0", or a tag such as "v2.06.0", which is the same version.
public struct Version: Comparable, Hashable, Sendable, CustomStringConvertible {
    private let parts: [Int]
    public init?(_ text: String) {
        let pieces = (text.hasPrefix("v") ? text.dropFirst() : text[...]).split(separator: ".", omittingEmptySubsequences: false)
        let parts = pieces.compactMap { $0.allSatisfy(\.isASCII) && $0.allSatisfy(\.isNumber) ? Int($0) : nil }
        guard (1...3).contains(parts.count), parts.count == pieces.count else { return nil }
        self.parts = parts + Array(repeating: 0, count: 3 - parts.count)
    }
    public var description: String { parts.map(String.init).joined(separator: ".") }
    public static func < (a: Version, b: Version) -> Bool { a.parts.lexicographicallyPrecedes(b.parts) }
}

/// The newest version on GitHub.
public struct Release: Equatable, Sendable {
    /// Where versions are published. Nothing is ever installed from anywhere else.
    public struct Source: Sendable {
        public let api, latestPage: URL
        let pages, downloads: String
        public static let gitHub = Source(api: URL(string: "https://api.github.com/repos/prashantsinha3698/score-deck/releases/latest")!,
                                          latestPage: URL(string: "https://github.com/prashantsinha3698/score-deck/releases/latest")!,
                                          pages: "https://github.com/prashantsinha3698/score-deck/releases/", downloads: "https://github.com/prashantsinha3698/score-deck/releases/download/")
        #if DEBUG
        /// A folder served on this Mac, for trying a whole update without publishing one.
        public static func rehearsal(_ base: String) -> Source { Source(api: URL(string: base + "latest.json")!, latestPage: URL(string: base)!, pages: base, downloads: base) }
        #endif
        func holds(_ url: URL, under place: String) -> Bool { url.standardized == url && url.absoluteString.hasPrefix(place) }
    }
    public struct Package: Equatable, Sendable {
        public let url: URL, size: Int, sha256: String
    }

    public let version: Version
    public let page: URL
    /// Missing when the download cannot be checked. It can still be fetched by hand from the page.
    public let package: Package?

    public static func parse(_ data: Data, from source: Source = .gitHub) throws -> Release {
        struct Answer: Decodable {
            struct Asset: Decodable { let name: String, size: Int, digest: String?, browser_download_url: URL }
            let tag_name: String, html_url: URL, draft: Bool, prerelease: Bool, assets: [Asset]
        }
        let answer = try decode(Answer.self, data)
        guard !answer.draft, !answer.prerelease, let version = Version(answer.tag_name) else { throw FetchError.badData }
        let package = answer.assets.first { $0.name == "ScoreDeck-\(version).zip" }.flatMap { asset -> Package? in
            guard let sum = asset.digest.flatMap(checksum), (1..<200_000_000).contains(asset.size), source.holds(asset.browser_download_url, under: source.downloads) else { return nil }
            return Package(url: asset.browser_download_url, size: asset.size, sha256: sum)
        }
        return Release(version: version, page: source.holds(answer.html_url, under: source.pages) ? answer.html_url : source.latestPage, package: package)
    }
    /// GitHub works this out itself when a file is uploaded.
    private static func checksum(_ digest: String) -> String? {
        guard digest.hasPrefix("sha256:") else { return nil }
        let sum = digest.dropFirst(7).lowercased()
        return sum.count == 64 && sum.allSatisfy { "0123456789abcdef".contains($0) } ? sum : nil
    }

    public static func isCheckDue(last: Date?, now: Date) -> Bool {
        guard let last, last <= now else { return true }
        return now.timeIntervalSince(last) >= 24 * 3600
    }
}

/// Messages here are shown to the user.
public enum UpdateError: Error, Equatable, Sendable {
    case damaged, wrongApp, needsNewerMac, notAllowed
    public var message: String {
        switch self {
        case .damaged: "The download was incomplete or changed on the way, so it was thrown away"
        case .wrongApp: "The download did not pass the safety checks, so it was thrown away"
        case .needsNewerMac: "The new version needs a newer macOS"
        case .notAllowed: "macOS did not let ScoreDeck replace itself"
        }
    }
}

/// Checks a downloaded version and puts it in place of the one that is running.
public enum UpdatePackage {
    /// Unpacks into `folder`, which must be empty. What comes back has passed every check.
    public static func unpack(_ data: Data, _ package: Release.Package, version: Version, replacing current: Version, id: String, in folder: URL) throws -> URL {
        guard data.count == package.size, SHA256.hash(data: data).map({ String(format: "%02x", $0) }).joined() == package.sha256 else { throw UpdateError.damaged }
        let zip = folder.appending(path: "download.zip"), app = folder.appending(path: "ScoreDeck.app")
        try data.write(to: zip)
        defer { try? FileManager.default.removeItem(at: zip) }
        let unzip = Process()
        unzip.executableURL = URL(filePath: "/usr/bin/ditto")
        unzip.arguments = ["-x", "-k", zip.path, folder.path]
        unzip.standardError = FileHandle.nullDevice
        try unzip.run(); unzip.waitUntilExit()
        guard unzip.terminationStatus == 0 else { throw UpdateError.damaged }

        guard (try? app.resourceValues(forKeys: [.isSymbolicLinkKey]))?.isSymbolicLink == false,
              let info = (try? PropertyListSerialization.propertyList(from: Data(contentsOf: app.appending(path: "Contents/Info.plist")), format: nil)) as? [String: Any],
              info["CFBundleIdentifier"] as? String == id,
              (info["CFBundleShortVersionString"] as? String).flatMap(Version.init) == version, version > current,
              isIntact(app) else { throw UpdateError.wrongApp }
        let needs = (info["LSMinimumSystemVersion"] as? String ?? "0").split(separator: ".").map { Int($0) ?? 0 } + [0, 0, 0]
        guard ProcessInfo.processInfo.isOperatingSystemAtLeast(.init(majorVersion: needs[0], minorVersion: needs[1], patchVersion: needs[2])) else { throw UpdateError.needsNewerMac }
        return app
    }

    /// Both must be on the same disk. If it fails, the old app stays as it was.
    public static func swap(_ installed: URL, for new: URL) throws {
        // The new app's own details only: the old one may carry macOS's mark for a download, which belongs to that download.
        do { _ = try FileManager.default.replaceItemAt(installed, withItemAt: new, options: .usingNewMetadataOnly) }
        catch { throw UpdateError.notAllowed }
    }

    /// Every file is as it was when the app was signed.
    static func isIntact(_ app: URL) -> Bool {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code else { return false }
        return SecStaticCodeCheckValidity(code, SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSStrictValidate | kSecCSCheckNestedCode), nil) == errSecSuccess
    }
    /// Whether the app is signed anonymously, like every published version. One signed with a certificate was built on this Mac.
    public static func isPublished(_ app: URL) -> Bool {
        var code: SecStaticCode?, info: CFDictionary?
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code,
              SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let flags = (info as? [String: Any])?[kSecCodeInfoFlags as String] as? UInt32 else { return false }
        return SecCodeSignatureFlags(rawValue: flags).contains(.adhoc)
    }
}

/// What to do about "Open at login" when the app starts.
public enum LoginWish: Equatable, Sendable {
    case register, remember(Bool)
    public static func atLaunch(wanted: Bool?, isOn: Bool, isNewBuild: Bool) -> LoginWish? {
        if wanted == true, !isOn, isNewBuild { return .register }
        // Someone can also remove it in System Settings, and that is their choice.
        return isOn == (wanted ?? false) ? nil : .remember(isOn)
    }
}

import AppKit
import Observation
import ScoreDeckCore
import ScoreDeckUI

/// Downloads each flag, badge and photo once and keeps it in ~/Library/Caches/ScoreDeck/Images.
/// AsyncImage cancels and drops downloads when long tables redraw. Image addresses never contain keys.
@MainActor @Observable
final class ImageStore {
    static let shared = ImageStore()
    private var images: [URL: NSImage] = [:]
    @ObservationIgnored private var requested: Set<URL> = []
    @ObservationIgnored private let folder = URL.cachesDirectory.appending(path: ImageFiles.folder)

    private var missing: Set<URL> = []
    #if DEBUG
    /// For the README's pictures, which may show flags but not badges or photos.
    @ObservationIgnored var onlyFlags = false
    #endif

    func image(_ url: URL) -> NSImage? { images[url] }
    /// The picture could not be fetched, so something should be drawn in its place.
    func isMissing(_ url: URL) -> Bool { missing.contains(url) }

    func load(_ url: URL) {
        guard requested.insert(url).inserted else { return }
        #if DEBUG
        if onlyFlags, url.host() != "cdn.jsdelivr.net" { missing.insert(url); return }
        #endif
        let file = folder.appending(path: ImageFiles.name(url))
        Task {
            if let data = await Self.read(file), let image = NSImage(data: data) { images[url] = image; return }
            guard ESPNSwitch.shared.allows(url) else { missing.insert(url); return }
            guard let (data, response) = try? await URLSession.shared.data(from: url), let status = (response as? HTTPURLResponse)?.statusCode else {
                missing.insert(url)
                try? await Task.sleep(for: .seconds(60))
                requested.remove(url) // offline, so allow another try
                return
            }
            // A missing picture stays missing until the next launch.
            guard status == 200, let image = NSImage(data: data) else { missing.insert(url); return }
            images[url] = image
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try? data.write(to: file, options: .atomic)
        }
    }
    /// Lets pictures that were missing be asked for again.
    func tryAgain() { requested.subtract(missing); missing = [] }
    func clear() {
        try? FileManager.default.removeItem(at: folder)
        images = [:]; requested = []; missing = []
    }
    @concurrent private static func read(_ file: URL) async -> Data? { try? Data(contentsOf: file) }
}

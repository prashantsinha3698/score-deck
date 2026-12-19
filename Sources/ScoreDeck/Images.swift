import AppKit
import Vision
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
            if let data = await Self.read(file) {
                if data.isEmpty { missing.insert(url); return } // a photo without a face in it
                if let image = NSImage(data: data) { images[url] = image; return }
            }
            guard ESPNSwitch.shared.allows(url) else { missing.insert(url); return }
            guard let (data, response) = try? await URLSession.shared.data(from: url), let status = (response as? HTTPURLResponse)?.statusCode else {
                missing.insert(url)
                try? await Task.sleep(for: .seconds(60))
                requested.remove(url) // offline, so allow another try
                return
            }
            // A missing picture stays missing until the next launch.
            guard status == 200, NSImage(data: data) != nil else { missing.insert(url); return }
            let picture = url.host()?.hasSuffix("wikimedia.org") == true ? await Self.portrait(data) : data
            if let image = NSImage(data: picture) { images[url] = image } else { missing.insert(url) }
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try? picture.write(to: file, options: .atomic)
        }
    }
    /// Lets pictures that were missing be asked for again.
    func tryAgain() { requested.subtract(missing); missing = [] }
    func clear() {
        try? FileManager.default.removeItem(at: folder)
        images = [:]; requested = []; missing = []
    }
    /// People share photos of every shape, so this cuts a square around the largest face. The Mac looks for it; nothing is sent anywhere.
    /// Empty when no face is large enough to recognise, such as a player far away on the field.
    @concurrent private static func portrait(_ data: Data) async -> Data {
        guard let image = NSImage(data: data)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return Data() }
        let width = Double(image.width), height = Double(image.height), request = VNDetectFaceRectanglesRequest()
        try? VNImageRequestHandler(cgImage: image).perform([request])
        guard let face = request.results?.map(\.boundingBox).max(by: { $0.width * $0.height < $1.width * $1.height }), face.width * width >= 36 else { return Data() }
        let side = min(width, height, max(face.width * width, face.height * height) * 2.1)
        let square = CGRect(x: min(max(0, face.midX * width - side / 2), width - side), y: min(max(0, (1 - face.midY) * height - side * 0.47), height - side), width: side, height: side)
        return image.cropping(to: square.integral).flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .jpeg, properties: [.compressionFactor: 0.9]) } ?? Data()
    }
    @concurrent private static func read(_ file: URL) async -> Data? { try? Data(contentsOf: file) }
}

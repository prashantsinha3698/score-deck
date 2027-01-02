import AppKit
import ScoreDeckCore
import ServiceManagement
import SwiftUI

/// Looks for a newer version on GitHub, and installs it when asked to.
@MainActor @Observable
final class Updater {
    enum State: Equatable {
        case unknown, checking, current
        case available(Release), downloading(Release)
        /// Downloaded and checked, and waiting for a quiet moment.
        case ready(Release)
        case failed(String, Release?)
    }
    /// Why this copy cannot replace itself. The download page still works.
    enum Obstacle {
        case builtHere, notInApplications
        var advice: String {
            switch self {
            case .builtHere: "This copy was built on this Mac, so it is not replaced with a download. Build it again to update it, or download the published version."
            case .notInApplications: "ScoreDeck cannot replace itself where it is now. Quit it, drag it to Applications and open it from there."
            }
        }
    }

    private(set) var state = State.unknown
    private(set) var checkedAt = UserDefaults.standard.object(forKey: "updateCheckedAt") as? Date
    var checksDaily = UserDefaults.standard.object(forKey: "checksForUpdates") as? Bool ?? true {
        didSet { UserDefaults.standard.set(checksDaily, forKey: "checksForUpdates"); if checksDaily { Task { await look() } } }
    }
    /// Off at first, because macOS asks about each saved key after an update, and that should not come as a surprise.
    var installsAlone = UserDefaults.standard.bool(forKey: "installsUpdates") {
        didSet { UserDefaults.standard.set(installsAlone, forKey: "installsUpdates"); if installsAlone { Task { await look() } } }
    }
    let version = Version(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
    let obstacle: Obstacle?
    /// True when a restart would not interrupt anything. Set by the app.
    @ObservationIgnored var isQuiet: () -> Bool = { false }

    @ObservationIgnored private let source: Release.Source
    /// Longer than for scores: this is a whole app, perhaps on a slow connection.
    @ObservationIgnored private let http = HTTPClient(patience: 900)
    @ObservationIgnored private var unpacked: URL?
    @ObservationIgnored private var hasLooked = false
    @ObservationIgnored private var quietlyFailedAt = Date.distantPast

    init() {
        #if DEBUG
        source = ProcessInfo.processInfo.environment["SCOREDECK_UPDATES"].map(Release.Source.rehearsal) ?? .gitHub
        #else
        source = .gitHub
        #endif
        let app = Bundle.main.bundleURL, files = FileManager.default
        obstacle = if version == nil || !UpdatePackage.isPublished(app) { .builtHere }
            // macOS runs a download that was never moved from a hidden place where nothing can be written.
            else if app.path.contains("/AppTranslocation/") || !files.isWritableFile(atPath: app.path) || !files.isWritableFile(atPath: app.deletingLastPathComponent().path) { .notInApplications }
            else { nil }
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(10)) // scores first
            while !Task.isCancelled {
                guard let self else { return }
                await self.look()
                try? await Task.sleep(for: .seconds(60), tolerance: .seconds(10))
            }
        }
    }

    var latestPage: URL { source.latestPage }
    /// A version to tell people about.
    var offer: Release? {
        switch state {
        case .available(let release), .downloading(let release), .ready(let release), .failed(_, let release?): release
        default: nil
        }
    }
    var isBusy: Bool { switch state { case .checking, .downloading: true; default: false } }
    func canInstall(_ release: Release) -> Bool { obstacle == nil && release.package != nil }

    /// Once a minute: checks if a day has passed, and finishes an update that is waiting.
    private func look() async {
        // Opening the app counts as a new day, so an offer is not forgotten when it is closed.
        if checksDaily, !isBusy, quietlyFailedAt.timeIntervalSinceNow < -3600, !hasLooked || Release.isCheckDue(last: checkedAt, now: .now) { await check(quietly: true) }
        if installsAlone, case .available(let release) = state, canInstall(release) { await download(release) }
        if installsAlone, case .ready = state, isQuiet() { restart(quietly: true) }
    }

    /// A quiet check that fails says nothing, and is tried again an hour later.
    func check(quietly: Bool = false) async {
        guard !isBusy, let version else { return }
        if case .ready = state { return }
        if !quietly { state = .checking }
        do {
            let release = try Release.parse(try await http.get(source.api, headers: ["Accept": "application/vnd.github+json"]), from: source)
            hasLooked = true
            checkedAt = .now
            UserDefaults.standard.set(checkedAt, forKey: "updateCheckedAt")
            state = release.version > version ? .available(release) : .current
        } catch {
            if quietly { quietlyFailedAt = .now }
            else { state = .failed(error as? FetchError == .offline ? "No internet connection" : "GitHub did not answer. Try again in a few minutes", nil) }
        }
    }

    /// Downloads, checks, replaces this copy and opens the new one.
    func install() async {
        switch state {
        case .available(let release), .failed(_, let release?): await download(release)
        default: break
        }
        if case .ready = state { restart(quietly: false) }
    }

    private func download(_ release: Release) async {
        guard let package = release.package, let version, obstacle == nil, !isBusy else { return }
        state = .downloading(release)
        do {
            let data = try await http.get(package.url, headers: [:])
            // On the same disk as the app, so that the swap is a rename.
            let folder = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: Bundle.main.bundleURL, create: true)
            let id = Bundle.main.bundleIdentifier ?? ""
            do {
                unpacked = try await Task.detached { try UpdatePackage.unpack(data, package, version: release.version, replacing: version, id: id, in: folder) }.value
                state = .ready(release)
            } catch { try? FileManager.default.removeItem(at: folder); throw error }
        } catch {
            state = .failed((error as? UpdateError)?.message ?? (error as? FetchError == .offline ? "The internet connection was lost" : "The download did not finish"), release)
        }
    }

    private func restart(quietly: Bool) {
        guard case .ready(let release) = state, let unpacked else { return }
        let app = Bundle.main.bundleURL
        do { try UpdatePackage.swap(app, for: unpacked) }
        catch { state = .failed((error as? UpdateError ?? .notAllowed).message, release); return }
        try? FileManager.default.removeItem(at: unpacked.deletingLastPathComponent())
        // A small script outlives this copy: it waits for it to close, then opens the new one.
        let opener = Process()
        opener.executableURL = URL(filePath: "/bin/sh")
        opener.arguments = ["-c", "n=0; while kill -0 \"$1\" 2>/dev/null && [ $n -lt 150 ]; do sleep 0.2; n=$((n+1)); done; shift; exec /usr/bin/open \"$@\"", "sh",
                            String(ProcessInfo.processInfo.processIdentifier), app.path] + (quietly ? ["--args", AppDelegate.inBackground] : [])
        do { try opener.run() } catch { state = .failed("The new version is in place. Quit ScoreDeck and open it again", release); return }
        AppDelegate.quitCompletely()
    }
}

/// "Open at login". macOS keeps the real setting, but can lose it when an app without a paid signature is updated.
@MainActor enum LoginItem {
    static func afterLaunch() {
        let defaults = UserDefaults.standard, build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String
        guard Bundle.main.bundleIdentifier != nil, build != nil else { return }
        let status = SMAppService.mainApp.status
        // Waiting for approval means it was switched off in System Settings, so it is left alone.
        let isNewBuild = defaults.string(forKey: "loginBuild") != build && status != .requiresApproval
        switch LoginWish.atLaunch(wanted: defaults.object(forKey: "opensAtLogin") as? Bool, isOn: status == .enabled, isNewBuild: isNewBuild) {
        case .register: try? SMAppService.mainApp.register()
        case .remember(let isOn): defaults.set(isOn, forKey: "opensAtLogin")
        case nil: break
        }
        defaults.set(build, forKey: "loginBuild")
    }
    static func set(_ isOn: Bool) throws {
        try isOn ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
        UserDefaults.standard.set(isOn, forKey: "opensAtLogin")
    }
}

struct UpdateSettings: View {
    @Environment(Updater.self) private var updater
    @Environment(\.openURL) private var openURL
    var body: some View {
        @Bindable var updater = updater
        SwiftUI.Section {
            LabeledContent {
                if updater.isBusy { ProgressView().controlSize(.small) }
                else if let release = updater.offer {
                    if updater.canInstall(release) { Button(buttonName) { Task { await updater.install() } }.buttonStyle(.borderedProminent) }
                    else { Button("Download") { openURL(release.page) }.buttonStyle(.borderedProminent) }
                } else { Button("Check now") { Task { await updater.check() } } }
            } label: {
                Text("ScoreDeck \(updater.version?.description ?? "")")
                status
            }
            Toggle("Check for updates once a day", isOn: $updater.checksDaily)
            Toggle("Install updates automatically", isOn: $updater.installsAlone).disabled(!updater.checksDaily || updater.obstacle != nil)
            Link(updater.offer == nil ? "Latest release on GitHub" : "What's new, on GitHub", destination: updater.offer?.page ?? updater.latestPage)
        } header: { Text("Updates") } footer: {
            Text(updater.obstacle?.advice ?? "Automatic updates wait until no match is on and the window is closed, then ScoreDeck restarts by itself. After any update, macOS may ask once about each saved key: choose Always Allow.")
        }
    }
    private var buttonName: String {
        switch updater.state { case .ready: "Restart now"; case .failed: "Try again"; default: "Update and restart" }
    }
    @ViewBuilder private var status: some View {
        switch updater.state {
        case .checking: Text("Checking…")
        case .available(let release): Text("Version \(release.version.description) is available")
        case .downloading(let release): Text("Downloading version \(release.version.description)…")
        case .ready(let release): Text("Version \(release.version.description) is ready" + (updater.installsAlone ? ", and waiting for a quiet moment" : ""))
        case .failed(let problem, _): Text(problem + ".").foregroundStyle(.red)
        case .current: Text("This is the latest version")
        case .unknown: if let checked = updater.checkedAt { Text("Last checked \(checked.formatted(.relative(presentation: .named)))") } else { Text("Not checked yet") }
        }
    }
}

/// In the app menu. Opens Settings at the Updates part, and looks at once.
struct CheckForUpdates: View {
    let updater: Updater
    @Environment(\.openSettings) private var openSettings
    var body: some View {
        Button("Check for Updates…") {
            UserDefaults.standard.set("general", forKey: "settingsPage")
            openSettings(); NSApp.activate()
            Task { await updater.check() }
        }
    }
}

/// One line in the menu bar panel, there only when a newer version is.
struct UpdateNotice: View {
    @Environment(Updater.self) private var updater
    @Environment(\.openURL) private var openURL
    var body: some View {
        if let release = updater.offer {
            HStack {
                Label("ScoreDeck \(release.version.description) is available", systemImage: "arrow.down.circle.fill").font(.callout)
                Spacer()
                if updater.isBusy { ProgressView().controlSize(.small) }
                else if updater.canInstall(release) { Button("Update") { Task { await updater.install() } }.help("Installs it and restarts ScoreDeck") }
                else { Button("Download") { openURL(release.page) } }
            }
            Divider()
        }
    }
}

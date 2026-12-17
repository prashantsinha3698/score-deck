import Darwin
import Foundation

/// macOS draws the widgets in a small helper program inside the app, and keeps it running when the app is updated.
/// It then refuses everything the old helper draws ("Bundle version did not match"), so the widgets stop changing.
enum WidgetHelper {
    private static let name = "ScoreDeckWidget"

    /// After an update, ends the old helper. macOS starts the new one when a widget next needs drawing.
    static func replaceAfterUpdate() {
        guard let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String, UserDefaults.standard.string(forKey: "widgetBuild") != build else { return }
        for id in running() { kill(id, SIGTERM) }
        UserDefaults.standard.set(build, forKey: "widgetBuild")
    }

    /// This user's copies of the helper.
    private static func running() -> [pid_t] {
        var query = [CTL_KERN, KERN_PROC, KERN_PROC_UID, Int32(bitPattern: getuid())], size = 0
        guard sysctl(&query, 4, nil, &size, nil, 0) == 0 else { return [] }
        // Other programs can start between the two calls, so leave some room.
        var found = [kinfo_proc](repeating: kinfo_proc(), count: size / MemoryLayout<kinfo_proc>.stride + 32)
        size = found.count * MemoryLayout<kinfo_proc>.stride
        guard sysctl(&query, 4, &found, &size, nil, 0) == 0 else { return [] }
        return found.prefix(size / MemoryLayout<kinfo_proc>.stride).filter { process in
            withUnsafeBytes(of: process.kp_proc.p_comm) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) } == name
        }.map(\.kp_proc.p_pid)
    }
}

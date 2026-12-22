import AppKit

/// Lets ScoreDeck carry on in the menu bar after Quit, so moments still reach the notch.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    var store: Store?
    private static var isLeaving = false
    private var powerOffAskedAt = Date.distantPast
    override init() {
        super.init()
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.willPowerOffNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.powerOffAskedAt = .now } }
    }
    func applicationDidFinishLaunching(_ notification: Notification) { store?.desktopCard.update() }
    static func quitCompletely() { isLeaving = true; NSApp.terminate(nil) }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let store, store.staysOn, !Self.isLeaving, !isSessionEnding else { return .terminateNow }
        for window in NSApp.windows where window.styleMask.contains(.titled) { window.close() }
        store.path = []
        // No Dock icon. The menu bar item stays.
        NSApp.setActivationPolicy(.accessory)
        return .terminateCancel
    }
    /// Log out, restart and shut down must never be held up.
    private var isSessionEnding: Bool {
        // The reason is in the quit request: kAEQuitReason, "why?". Someone can cancel a log out, so the notice lasts two minutes.
        powerOffAskedAt.timeIntervalSinceNow > -120 || NSAppleEventManager.shared().currentAppleEvent?.attributeDescriptor(forKeyword: 0x7768_793F) != nil
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    /// Opening ScoreDeck again from the Dock, Finder or Spotlight.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        // The desktop card counts as a visible window, and is not one to come back to.
        let hasWindow = NSApp.windows.contains { $0.isVisible && $0.styleMask.contains(.titled) }
        if !hasWindow || NSApp.activationPolicy() == .accessory { store?.openMain(); return false }
        return true
    }
}

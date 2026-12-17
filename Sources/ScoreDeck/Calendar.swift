import EventKit
import ScoreDeckCore
import ScoreDeckUI
import SwiftUI
import UserNotifications

/// Adds matches to the Mac's calendar. ScoreDeck asks only to add events, so it can never read the calendar.
@MainActor @Observable
final class CalendarKeeper {
    enum Problem: String { case denied = "ScoreDeck may not add events. Allow it in System Settings, Privacy & Security, Calendars.", failed = "The event could not be saved." }
    private(set) var problem: Problem?
    /// What was added, with its start time, so a match that moves can be added again.
    private var added = UserDefaults.standard.dictionary(forKey: "calendarAdded") as? [String: Double] ?? [:] {
        didSet { UserDefaults.standard.set(added, forKey: "calendarAdded") }
    }
    @ObservationIgnored private let events = EKEventStore()

    func has(_ fixture: Fixture) -> Bool { added[fixture.id] == fixture.start.timeIntervalSince1970 }

    func add(_ fixtures: [Fixture], remindMinutes: Int) async {
        let new = fixtures.filter { !has($0) }
        guard !new.isEmpty else { return }
        guard (try? await events.requestWriteOnlyAccessToEvents()) == true else { problem = .denied; return }
        do {
            for fixture in new {
                let event = EKEvent(eventStore: events)
                event.title = fixture.title; event.startDate = fixture.start; event.endDate = fixture.end; event.isAllDay = fixture.isAllDay
                event.location = fixture.place.isEmpty ? nil : fixture.place
                event.notes = "\(fixture.event). Added by ScoreDeck. It does not move if the match is rescheduled."
                event.calendar = events.defaultCalendarForNewEvents
                if remindMinutes > 0, !fixture.isAllDay { event.addAlarm(EKAlarm(relativeOffset: TimeInterval(-remindMinutes * 60))) }
                try events.save(event, span: .thisEvent, commit: true)
                added[fixture.id] = fixture.start.timeIntervalSince1970
            }
            problem = nil
        } catch { problem = .failed }
    }
}

/// Reminders from macOS itself. They are set ahead of time, so they arrive even when ScoreDeck is closed.
enum Reminders {
    private static let mark = "match-"
    /// UserNotifications stops a program that is not inside an app.
    private static var isAvailable: Bool { Bundle.main.bundleURL.pathExtension == "app" }

    /// What macOS says. Blocked means it will not even ask, which happens in a temporary folder.
    enum Permission { case notAsked, allowed, denied, blocked }
    static func permission() async -> Permission {
        guard isAvailable else { return .notAsked }
        return switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus { case .authorized, .provisional: .allowed; case .denied: .denied; default: .notAsked }
    }
    /// Shows the question from macOS, and waits for the answer.
    static func ask() async -> Permission {
        guard isAvailable else { return .blocked }
        do { _ = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) }
        catch { return await permission() == .denied ? .denied : .blocked }
        return await permission()
    }
    /// ScoreDeck's own page in System Settings, Notifications.
    static var systemSettings: URL { URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(Bundle.main.bundleIdentifier ?? "")")! }
    static func plan(_ fixtures: [Fixture], minutes: Int) async {
        guard isAvailable else { return }
        let centre = UNUserNotificationCenter.current()
        centre.removePendingNotificationRequests(withIdentifiers: await centre.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(mark) })
        for fixture in fixtures {
            let wait = fixture.start.timeIntervalSinceNow - TimeInterval(minutes * 60)
            guard wait > 5 else { continue }
            let content = UNMutableNotificationContent()
            content.title = fixture.title
            content.body = "\(fixture.event) starts at \(When.time(fixture.start)) IST, in \(minutes) minutes."
            content.sound = .default
            try? await centre.add(UNNotificationRequest(identifier: mark + fixture.id, content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: wait, repeats: false)))
        }
    }
}

/// Adds one match to the calendar, then shows that it is there.
struct CalendarButton: View {
    @Environment(Store.self) private var store
    let fixture: Fixture
    var body: some View {
        let isAdded = store.calendar.has(fixture)
        Button { Task { await store.addToCalendar([fixture]) } } label: { Image(systemName: isAdded ? "calendar.badge.checkmark" : "calendar.badge.plus").frame(width: 22, height: 22).contentShape(.rect) }
            .buttonStyle(.borderless).foregroundStyle(isAdded ? AnyShapeStyle(Theme.field) : AnyShapeStyle(.secondary)).disabled(isAdded)
            .help(isAdded ? "In your calendar" : "Add to Calendar").accessibilityLabel(isAdded ? "\(fixture.title) is in your calendar" : "Add \(fixture.title) to Calendar")
    }
}

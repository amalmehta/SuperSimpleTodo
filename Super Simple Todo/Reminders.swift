import Foundation
import UserNotifications

/// Deadline notifications: one a day at a chosen time, only on days with something due or overdue.
/// `digest` decides what each one says (unit-tested); `Reminders.reschedule` hands them to macOS.
enum Reminders {
    /// Days ahead that get a notification scheduled. If the app isn't opened for longer, they stop.
    static let daysAhead = 7
    static let identifierPrefix = "deadline-digest-"

    /// What the notification on `day` says, or nil when nothing is due or overdue that day.
    /// Counts open tasks on the list; archived and snoozed ones are left out.
    static func digest(for day: Date, tasks: [TaskItem], calendar: Calendar = .current) -> (title: String, body: String)? {
        let d = calendar.startOfDay(for: day)
        let open = tasks.filter { !$0.isDone && !$0.isArchived }
        let due = open.filter { $0.deadline == d }.sorted { $0.priority > $1.priority }
        let overdue = open.filter { ($0.deadline ?? d) < d }.sorted { $0.priority > $1.priority }
        guard !due.isEmpty || !overdue.isEmpty else { return nil }
        var parts: [String] = []
        if !due.isEmpty { parts.append("\(due.count) due today") }
        if !overdue.isEmpty { parts.append("\(overdue.count) overdue") }
        let body = StaleTasks.summary((due + overdue).map(\.title))
        return (parts.joined(separator: " · "), body)
    }

    /// The moments to notify: `time` (minutes after midnight) on today and the next days, skipping times already past.
    static func fireDates(from now: Date, minutes: Int, calendar: Calendar = .current) -> [Date] {
        let today = calendar.startOfDay(for: now)
        return (0..<daysAhead).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  let fire = calendar.date(byAdding: .minute, value: minutes, to: day), fire > now else { return nil }
            return fire
        }
    }

    /// Asks macOS for permission to show notifications. Called only when you turn reminders on.
    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    /// Replaces every scheduled deadline notification with fresh ones built from `tasks`.
    /// With `enabled` false it only removes them. Runs off the main thread's critical path.
    static func reschedule(tasks: [TaskItem], enabled: Bool, minutes: Int, now: Date = Date()) {
        let center = UNUserNotificationCenter.current()
        let ids = (0..<daysAhead).map { identifierPrefix + "\($0)" }
        center.removePendingNotificationRequests(withIdentifiers: ids)
        guard enabled else { return }
        let calendar = Calendar.current
        for (index, fire) in fireDates(from: now, minutes: minutes, calendar: calendar).enumerated() {
            guard let digest = digest(for: fire, tasks: tasks, calendar: calendar) else { continue }
            let content = UNMutableNotificationContent()
            content.title = digest.title
            content.body = digest.body
            content.sound = .default
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            center.add(UNNotificationRequest(identifier: identifierPrefix + "\(index)", content: content, trigger: trigger))
        }
    }
}

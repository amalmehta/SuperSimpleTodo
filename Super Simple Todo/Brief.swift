import Foundation

/// The morning brief and "Plan my day": which open tasks need you today, worked out by fixed
/// rules (no AI), so the same list always gives the same answer. No SwiftUI, so it is unit-tested directly.
enum Brief {
    /// Open tasks on the list that are overdue, due today, or High priority: overdue first, then
    /// due today, then the rest; within each, highest priority first, then the order added.
    static func needsYou(_ tasks: [TaskItem], now: Date = Date(), calendar: Calendar = .current) -> [TaskItem] {
        let today = calendar.startOfDay(for: now)
        func rank(_ t: TaskItem) -> Int {
            guard let d = t.deadline else { return 2 }
            return d < today ? 0 : d == today ? 1 : 2
        }
        return tasks.enumerated()
            .filter { !$0.element.isDone && !$0.element.isArchived }
            .filter { ($0.element.deadline.map { $0 <= today } ?? false) || $0.element.priority == .high }
            .sorted { (rank($0.element), -$0.element.priority.rawValue, $0.offset)
                    < (rank($1.element), -$1.element.priority.rawValue, $1.offset) }
            .map(\.element)
    }

    /// "1 overdue · 2 due today · 1 high priority · 2 untouched", counting each task once, in that order.
    /// `untouched` counts tasks untouched for 30+ days that aren't in `needsYou`.
    static func summary(_ needsYou: [TaskItem], untouched: Int = 0, now: Date = Date(), calendar: Calendar = .current) -> String {
        let today = calendar.startOfDay(for: now)
        let overdue = needsYou.filter { ($0.deadline ?? today) < today }.count
        let dueToday = needsYou.filter { $0.deadline == today }.count
        let high = needsYou.count - overdue - dueToday
        var parts: [String] = []
        if overdue > 0 { parts.append("\(overdue) overdue") }
        if dueToday > 0 { parts.append("\(dueToday) due today") }
        if high > 0 { parts.append("\(high) high priority") }
        if untouched > 0 { parts.append("\(untouched) untouched") }
        return parts.joined(separator: " · ")
    }

    /// How many tasks "Plan my day" sends at most, so the message stays short enough to read.
    static let planLimit = 15

    /// The message "Plan my day" types into a new Claude chat: needs-you tasks first, then the other
    /// open tasks, each with priority, deadline and tags. Notes are left out on purpose.
    static func planPrompt(_ tasks: [TaskItem], now: Date = Date(), calendar: Calendar = .current) -> String {
        let urgent = needsYou(tasks, now: now, calendar: calendar)
        let ids = Set(urgent.map(\.id))
        let rest = tasks.filter { !$0.isDone && !$0.isArchived && !ids.contains($0.id) }
            .sorted { $0.priority > $1.priority }
        let chosen = Array((urgent + rest).prefix(planLimit))
        let day = now.formatted(.dateTime.weekday(.wide).month(.wide).day())
        var lines = ["Help me plan my day (\(day)). Here are my open tasks:"]
        for t in chosen {
            var bits: [String] = []
            if t.priority != .none { bits.append("\(t.priority.name.lowercased()) priority") }
            if let d = t.deadline {
                bits.append(d < calendar.startOfDay(for: now) ? "overdue (was due \(d.formatted(.dateTime.month(.abbreviated).day())))"
                            : "due \(d.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))")
            }
            if !t.tags.isEmpty { bits.append(t.tags.joined(separator: ", ")) }
            lines.append("- \(t.title)" + (bits.isEmpty ? "" : " (\(bits.joined(separator: "; ")))"))
        }
        let left = (urgent.count + rest.count) - chosen.count
        if left > 0 { lines.append("…and \(left) more.") }
        lines.append("Suggest an order for today, what to drop or postpone, and the first step for the top one.")
        return lines.joined(separator: "\n")
    }

    /// The day the brief was last closed, as "yyyy-MM-dd"; the brief stays closed for the rest of that day.
    static func dayKey(_ date: Date = Date()) -> String { TaskItem.dayFormatter.string(from: date) }
}

import Foundation

/// What you decided about one untouched task in a review.
enum ReviewChoice: String, CaseIterable, Identifiable {
    /// Due today, and touched, so it stops counting as untouched.
    case today
    /// Still on your list as it is; the 30-day clock starts again.
    case keep
    /// An overdue task kept with a new date (or none): Keep on an overdue task asks for one.
    case redate
    /// Waits in the archive until next Monday, then comes back.
    case snooze
    /// Ticked off.
    case done
    /// Parked in the archive.
    case archive
    /// Not decided now; it stays untouched and comes up next time.
    case skip

    var id: String { rawValue }

    /// The button's words.
    var title: String {
        switch self {
        case .today: "Today"
        case .keep: "Keep"
        case .snooze: "Snooze"
        case .done: "Done"
        case .archive: "Archive"
        case .skip: "Skip"
        case .redate: "New Date"
        }
    }

    /// The one key that picks it in the review.
    var key: Character {
        switch self {
        case .today: "t"
        case .keep: "k"
        case .snooze: "s"
        case .done: "d"
        case .archive: "a"
        case .skip: "→"
        case .redate: "n"
        }
    }

    /// "3 for today", "1 kept"… for the summary at the end.
    func counted(_ n: Int) -> String {
        switch self {
        case .today: "\(n) for today"
        case .keep: "\(n) kept"
        case .snooze: "\(n) snoozed"
        case .done: "\(n) done"
        case .archive: "\(n) archived"
        case .skip: "\(n) skipped"
        case .redate: n == 1 ? "1 date changed" : "\(n) dates changed"
        }
    }
}

/// Going through overdue and untouched tasks one at a time, so each gets its own decision instead of
/// archiving them all or none, and an overdue date gets fixed rather than left red. No SwiftUI, so it
/// is unit-tested directly.
struct ReviewSession: Equatable {
    /// The tasks to go through, fixed when the review starts: overdue first (longest overdue first),
    /// then untouched ones (oldest first).
    let ids: [UUID]
    /// How far through `ids` the review is.
    private(set) var position = 0
    private(set) var tally: [ReviewChoice: Int] = [:]

    init(tasks: [TaskItem], now: Date = Date(), calendar: Calendar = .current) {
        ids = Self.candidates(in: tasks, now: now, calendar: calendar).map(\.id)
    }

    /// Open tasks on the list that are overdue, then those untouched for `StaleTasks.days` days or more
    /// that aren't overdue, each task once.
    static func candidates(in tasks: [TaskItem], now: Date = Date(), calendar: Calendar = .current) -> [TaskItem] {
        let overdue = overdueTasks(in: tasks, now: now, calendar: calendar)
        let ids = Set(overdue.map(\.id))
        return overdue + StaleTasks.find(in: tasks, now: now, calendar: calendar).filter { !ids.contains($0.id) }
    }

    /// Open tasks on the list whose deadline is before today, longest overdue first.
    static func overdueTasks(in tasks: [TaskItem], now: Date = Date(), calendar: Calendar = .current) -> [TaskItem] {
        let today = calendar.startOfDay(for: now)
        return tasks.enumerated()
            .filter { !$0.element.isDone && !$0.element.isArchived && ($0.element.deadline.map { $0 < today } ?? false) }
            .sorted { ($0.element.deadline!, $0.offset) < ($1.element.deadline!, $1.offset) }
            .map(\.element)
    }

    /// Why a task is in the review, for the card: "Overdue since Oct 23 (41 days)" or
    /// "Untouched since Oct 21 (43 days)".
    static func reason(for task: TaskItem, now: Date = Date(), calendar: Calendar = .current) -> String {
        let today = calendar.startOfDay(for: now)
        func since(_ date: Date) -> String {
            let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: today).day ?? 0
            return "since \(date.formatted(.dateTime.month(.abbreviated).day())) (\(days == 1 ? "1 day" : "\(days) days"))"
        }
        if let deadline = task.deadline, deadline < today, !task.isDone { return "Overdue " + since(deadline) }
        return "Untouched " + since(task.lastActive)
    }

    var count: Int { ids.count }
    var isFinished: Bool { position >= ids.count }

    /// The task to decide on now, or nil when the review is over.
    func current(in tasks: [TaskItem]) -> TaskItem? {
        guard !isFinished else { return nil }
        return tasks.first { $0.id == ids[position] }
    }

    /// Records a decision (already applied to the store) and moves on, skipping tasks that left the
    /// list meanwhile (ticked, archived or deleted some other way).
    mutating func record(_ choice: ReviewChoice, tasks: [TaskItem]) {
        guard !isFinished else { return }
        tally[choice, default: 0] += 1
        position += 1
        skipGone(in: tasks)
    }

    /// Moves past tasks that are no longer open on the list.
    mutating func skipGone(in tasks: [TaskItem]) {
        while !isFinished, !(tasks.first { $0.id == ids[position] }.map { !$0.isDone && !$0.isArchived } ?? false) {
            position += 1
        }
    }

    /// "2 for today · 3 kept · 1 snoozed", in the buttons' order; "Nothing changed" if nothing was decided.
    var summary: String {
        let parts = ReviewChoice.allCases.compactMap { c in tally[c].map { c.counted($0) } }
        return parts.isEmpty ? "Nothing changed" : parts.joined(separator: " · ")
    }

    /// Review's date choices for an overdue task kept on the list: tomorrow, next Monday, or none.
    static func tomorrow(after now: Date = Date(), calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))!
    }

    /// Where Review's Snooze sends a task: next Monday, the same day the right-click Snooze ▸ Next Week uses.
    static func nextWeek(after now: Date = Date(), calendar: Calendar = .current) -> Date {
        calendar.nextDate(after: calendar.startOfDay(for: now), matching: DateComponents(weekday: 2),
                          matchingPolicy: .nextTime)!
    }
}

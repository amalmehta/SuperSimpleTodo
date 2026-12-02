import Foundation

/// What you decided about one untouched task in a review.
enum ReviewChoice: String, CaseIterable, Identifiable {
    /// Due today, and touched, so it stops counting as untouched.
    case today
    /// Still on your list as it is; the 30-day clock starts again.
    case keep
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
        }
    }
}

/// Going through the untouched tasks one at a time, so each gets its own decision instead of
/// archiving them all or none. No SwiftUI, so it is unit-tested directly.
struct ReviewSession: Equatable {
    /// The tasks to go through, oldest first, fixed when the review starts.
    let ids: [UUID]
    /// How far through `ids` the review is.
    private(set) var position = 0
    private(set) var tally: [ReviewChoice: Int] = [:]

    /// Starts on the open tasks untouched for `StaleTasks.days` days or more.
    init(tasks: [TaskItem], now: Date = Date(), calendar: Calendar = .current) {
        ids = StaleTasks.find(in: tasks, now: now, calendar: calendar).map(\.id)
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

    /// Where Review's Snooze sends a task: next Monday, the same day the right-click Snooze ▸ Next Week uses.
    static func nextWeek(after now: Date = Date(), calendar: Calendar = .current) -> Date {
        calendar.nextDate(after: calendar.startOfDay(for: now), matching: DateComponents(weekday: 2),
                          matchingPolicy: .nextTime)!
    }
}

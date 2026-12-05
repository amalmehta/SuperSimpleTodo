import XCTest
@testable import Super_Simple_Todo

/// The one-at-a-time review of overdue and untouched tasks, and fixing an overdue deadline in place.
@MainActor
final class ReviewTests: XCTestCase {
    private var fileURL: URL!
    private let cal = Calendar.current

    override func setUp() {
        fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("Tasks.json")
    }

    override func tearDown() {
        FileSaver.flush()
        try? FileManager.default.removeItem(at: fileURL.deletingLastPathComponent())
    }

    private func daysAgo(_ n: Int) -> Date { cal.date(byAdding: .day, value: -n, to: Date())! }

    /// A store whose tasks were added `ages` days ago (most untouched), via an imported file.
    private func store(ages: [(String, Int)]) -> TaskStore {
        let store = TaskStore(fileURL: fileURL)
        let tasks = ages.map { TaskItem(title: $0.0, createdAt: daysAgo($0.1)) }
        store.importBackup(Backup(exportedAt: Date(), tags: [], tasks: tasks, activity: []), mode: .merge)
        return store
    }

    func testReviewTakesUntouchedTasksOldestFirst() {
        let store = store(ages: [("Learn Rust", 40), ("Fix bike", 57), ("Fresh", 3), ("Call bank", 31)])
        let session = ReviewSession(tasks: store.tasks)
        XCTAssertEqual(session.ids.compactMap { id in store.tasks.first { $0.id == id }?.title },
                       ["Fix bike", "Learn Rust", "Call bank"])
        XCTAssertEqual(session.current(in: store.tasks)?.title, "Fix bike")
    }

    func testEachDecisionDoesWhatItSaysAndMovesOn() {
        let store = store(ages: [("A", 60), ("B", 50), ("C", 45), ("D", 40), ("E", 35), ("F", 31)])
        var session = ReviewSession(tasks: store.tasks)
        func decide(_ choice: ReviewChoice) {
            let task = session.current(in: store.tasks)!
            switch choice {
            case .today: store.dueToday(task.id)
            case .keep: store.keep([task.id])
            case .snooze: store.snooze([task.id], until: ReviewSession.nextWeek())
            case .done: store.toggle([task.id])
            case .archive: store.archive([task.id])
            case .skip, .redate: break
            }
            session.record(choice, tasks: store.tasks)
        }
        [ReviewChoice.today, .keep, .snooze, .done, .archive, .skip].forEach(decide)
        XCTAssertTrue(session.isFinished)
        let byTitle = Dictionary(uniqueKeysWithValues: store.tasks.map { ($0.title, $0) })
        XCTAssertEqual(byTitle["A"]?.deadline, cal.startOfDay(for: Date()))
        XCTAssertFalse(byTitle["A"]!.isArchived)
        XCTAssertNil(byTitle["B"]?.deadline)                    // Keep changes nothing visible…
        XCTAssertEqual(byTitle["C"]?.snoozedUntil, ReviewSession.nextWeek())
        XCTAssertTrue(byTitle["D"]!.isDone)
        XCTAssertTrue(byTitle["E"]!.isArchived)
        XCTAssertNil(byTitle["E"]?.snoozedUntil)
        // …but only the skipped one is still untouched.
        XCTAssertEqual(StaleTasks.find(in: store.tasks).map(\.title), ["F"])
        XCTAssertEqual(session.summary, "1 for today · 1 kept · 1 snoozed · 1 done · 1 archived · 1 skipped")
    }

    func testDoTodayCountsEvenWhenAlreadyDueToday() {
        let store = store(ages: [("Due today already", 40)])
        let id = store.tasks[0].id
        store.setDeadline(Date(), for: id)
        store.keep([])   // nothing selected: no change
        XCTAssertNotNil(store.tasks[0].touchedAt)   // setting the deadline touched it
        let before = store.tasks[0].touchedAt!
        store.dueToday(id, now: before.addingTimeInterval(60))
        XCTAssertEqual(store.tasks[0].touchedAt, before.addingTimeInterval(60))
    }

    func testDecisionsAreSeparateUndoSteps() {
        let store = store(ages: [("A", 40), ("B", 40)])
        let undo = UndoManager()
        undo.groupsByEvent = false
        store.undoManager = undo
        for task in store.tasks {
            undo.beginUndoGrouping()
            store.keep([task.id])
            undo.endUndoGrouping()
        }
        XCTAssertEqual(StaleTasks.find(in: store.tasks).count, 0)
        XCTAssertEqual(undo.undoActionName, "Keep Task")
        undo.undo()
        XCTAssertEqual(StaleTasks.find(in: store.tasks).count, 1)
    }

    func testTasksThatLeftTheListMeanwhileAreSkipped() {
        let store = store(ages: [("A", 60), ("B", 50), ("C", 40)])
        var session = ReviewSession(tasks: store.tasks)
        let b = store.tasks.first { $0.title == "B" }!.id
        store.delete(b)   // deleted elsewhere while A is showing
        store.keep([session.current(in: store.tasks)!.id])
        session.record(.keep, tasks: store.tasks)
        XCTAssertEqual(session.current(in: store.tasks)?.title, "C")
        XCTAssertEqual(session.position, 2)
    }

    func testNothingDecidedSaysSo() {
        let session = ReviewSession(tasks: [])
        XCTAssertTrue(session.isFinished)
        XCTAssertEqual(session.summary, "Nothing changed")
    }

    func testNextWeekIsNextMonday() {
        let wednesday = cal.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 15))!
        XCTAssertEqual(ReviewSession.nextWeek(after: wednesday, calendar: cal),
                       cal.date(from: DateComponents(year: 2026, month: 12, day: 7)))
        let monday = cal.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 8))!
        XCTAssertEqual(ReviewSession.nextWeek(after: monday, calendar: cal),
                       cal.date(from: DateComponents(year: 2026, month: 12, day: 14)))
    }

    // MARK: Overdue, fixed in place

    func testMovingAnOverdueDeadlineIsOneUndoableStep() {
        let store = TaskStore(fileURL: fileURL)
        let undo = UndoManager()
        undo.groupsByEvent = false
        store.undoManager = undo
        undo.beginUndoGrouping()
        store.add("Pay rent @2026-11-01")
        undo.endUndoGrouping()
        XCTAssertEqual(DeadlineLabel.text(for: store.tasks[0].deadline!), "Overdue")
        let tomorrow = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: Date()))!
        undo.beginUndoGrouping()
        store.setDeadline(tomorrow, for: store.tasks[0].id)   // what the label's Tomorrow does
        undo.endUndoGrouping()
        XCTAssertEqual(DeadlineLabel.text(for: store.tasks[0].deadline!), "Tomorrow")
        XCTAssertEqual(undo.undoActionName, "Set Deadline")
        undo.beginUndoGrouping()
        store.setDeadline(nil, for: store.tasks[0].id)        // Remove Deadline
        undo.endUndoGrouping()
        XCTAssertNil(store.tasks[0].deadline)
    }

    // MARK: Overdue tasks in the review (2026-12-04)

    private func day(_ n: Int) -> Date { cal.startOfDay(for: cal.date(byAdding: .day, value: n, to: Date())!) }

    func testReviewTakesOverdueTasksFirstThenUntouchedEachOnce() {
        var recentOverdue = TaskItem(title: "Pay rent", createdAt: daysAgo(5)); recentOverdue.deadline = day(-3)
        var longOverdue = TaskItem(title: "Call bank", createdAt: daysAgo(10)); longOverdue.deadline = day(-41)
        var staleOverdue = TaskItem(title: "Fix bike", createdAt: daysAgo(57)); staleOverdue.deadline = day(-18)
        let stale = TaskItem(title: "Learn Rust", createdAt: daysAgo(40))
        var dueLater = TaskItem(title: "Book flights", createdAt: daysAgo(2)); dueLater.deadline = day(6)
        var doneOverdue = TaskItem(title: "Old", isDone: true, createdAt: daysAgo(9)); doneOverdue.deadline = day(-9)
        let tasks = [recentOverdue, longOverdue, staleOverdue, stale, dueLater, doneOverdue]
        XCTAssertEqual(ReviewSession.candidates(in: tasks).map(\.title), ["Call bank", "Fix bike", "Pay rent", "Learn Rust"])
        XCTAssertEqual(ReviewSession(tasks: tasks).count, 4)
    }

    func testTheCardSaysWhyTheTaskIsThere() {
        var overdue = TaskItem(title: "Call bank", createdAt: daysAgo(50)); overdue.deadline = day(-41)
        let stale = TaskItem(title: "Learn Rust", createdAt: cal.startOfDay(for: daysAgo(43)))
        XCTAssertTrue(ReviewSession.reason(for: overdue).hasPrefix("Overdue since "), ReviewSession.reason(for: overdue))
        XCTAssertTrue(ReviewSession.reason(for: overdue).hasSuffix("(41 days)"), ReviewSession.reason(for: overdue))
        XCTAssertTrue(ReviewSession.reason(for: stale).hasPrefix("Untouched since "))
        XCTAssertTrue(ReviewSession.reason(for: stale).hasSuffix("(43 days)"), ReviewSession.reason(for: stale))
    }

    func testANewDateIsCountedAfterKept() {
        var overdue = TaskItem(title: "Call bank", createdAt: daysAgo(10)); overdue.deadline = day(-4)
        let store = TaskStore(fileURL: fileURL)
        store.importBackup(Backup(exportedAt: Date(), tags: [], tasks: [overdue], activity: []), mode: .replace)
        var session = ReviewSession(tasks: store.tasks)
        store.setDeadline(ReviewSession.tomorrow(), for: overdue.id)
        session.record(.redate, tasks: store.tasks)
        XCTAssertTrue(session.isFinished)
        XCTAssertEqual(store.tasks[0].deadline, day(1))
        XCTAssertTrue(ReviewSession.candidates(in: store.tasks).isEmpty)   // no longer overdue
        XCTAssertEqual(session.summary, "1 date changed")
    }

    func testSnoozingMovesAnEarlierDeadlineToTheDayItComesBack() {
        var overdue = TaskItem(title: "Call bank", createdAt: daysAgo(10)); overdue.deadline = day(-4)
        var later = TaskItem(title: "Taxes", createdAt: daysAgo(10)); later.deadline = day(40)
        let store = TaskStore(fileURL: fileURL)
        store.importBackup(Backup(exportedAt: Date(), tags: [], tasks: [overdue, later], activity: []), mode: .replace)
        let monday = ReviewSession.nextWeek()
        store.snooze([overdue.id, later.id], until: monday)
        let byTitle = Dictionary(uniqueKeysWithValues: store.tasks.map { ($0.title, $0) })
        XCTAssertEqual(byTitle["Call bank"]?.deadline, monday)
        XCTAssertEqual(byTitle["Taxes"]?.deadline, day(40))
    }

    func testTheBriefCountsUntouchedTasksLast() {
        var overdue = TaskItem(title: "Call bank"); overdue.deadline = day(-2)
        XCTAssertEqual(Brief.summary([overdue], untouched: 2), "1 overdue · 2 untouched")
        XCTAssertEqual(Brief.summary([], untouched: 1), "1 untouched")
        XCTAssertEqual(Brief.summary([overdue]), "1 overdue")
    }
}

import XCTest
@testable import Super_Simple_Todo

/// Repeating tasks, snoozing, notes, list search, the morning brief, Plan my day and deadline reminders.
@MainActor
final class ImprovementsTests: XCTestCase {
    private var fileURL: URL!
    private let cal = Calendar.current

    override func setUp() {
        fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("Tasks.json")
    }

    override func tearDown() {
        FileSaver.flush()   // a background save can be mid-write
        try? FileManager.default.removeItem(at: fileURL.deletingLastPathComponent())
    }

    /// A local day at noon; e.g. day(2026, 11, 30) is a Monday.
    private func day(_ y: Int, _ m: Int, _ d: Int, hour: Int = 12) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!
    }

    private func start(_ y: Int, _ m: Int, _ d: Int) -> Date { cal.startOfDay(for: day(y, m, d)) }

    /// An undo manager on the store, and a helper that runs one action as one undo step.
    private func undoable(_ store: TaskStore) -> (UndoManager, (() -> Void) -> Void) {
        let undo = UndoManager()
        undo.groupsByEvent = false
        store.undoManager = undo
        return (undo, { action in undo.beginUndoGrouping(); action(); undo.endUndoGrouping() })
    }

    // MARK: Repeating tasks

    func testParseReadsRepeatWords() {
        let parsed = TaskStore.parse("Water plants @daily #home")
        XCTAssertEqual(parsed.title, "Water plants")
        XCTAssertEqual(parsed.repeatRule, .daily)
        XCTAssertEqual(TaskStore.parse("Review @Weekly").repeatRule, .weekly)
        XCTAssertNil(TaskStore.parse("Email @dailynews").repeatRule)       // not a rule: stays in the title
        XCTAssertEqual(TaskStore.parse("Email @dailynews").title, "Email @dailynews")
    }

    func testAddingARepeatingTaskWithoutADayMakesItDueToday() {
        let store = TaskStore(fileURL: fileURL)
        store.add("Stretch @daily")
        XCTAssertEqual(store.tasks[0].repeatRule, .daily)
        XCTAssertEqual(store.tasks[0].deadline, cal.startOfDay(for: Date()))
        store.add("Plain task")
        XCTAssertNil(store.tasks[1].deadline)
    }

    func testTickingARepeatingTaskLogsItAndBringsItBackWithTheNextDay() {
        let store = TaskStore(fileURL: fileURL)
        store.add("Stretch @daily")
        let id = store.tasks[0].id
        store.setDeadline(start(2026, 11, 30), for: id)
        store.toggle([id], now: day(2026, 11, 30), calendar: cal)
        XCTAssertFalse(store.tasks[0].isDone)
        XCTAssertEqual(store.tasks[0].deadline, start(2026, 12, 1))
        XCTAssertEqual(store.events.last?.kind, .completed)
    }

    func testRepeatNextDaysSkipWeekendsAndCatchUpWhenLate() {
        // Friday 4 Dec 2026 → weekdays → Monday 7 Dec.
        XCTAssertEqual(Repeat.weekdays.next(after: start(2026, 12, 4)), start(2026, 12, 7))
        XCTAssertEqual(Repeat.monthly.next(after: start(2026, 1, 31)), start(2026, 2, 28))
        // Due 1 Nov, ticked 30 Nov: weekly moves on to the first Sunday on or after today (6 Dec), not 8 Nov.
        let next = Repeat.weekly.nextDeadline(from: start(2026, 11, 1), now: day(2026, 11, 30))
        XCTAssertEqual(next, start(2026, 12, 6))
        XCTAssertGreaterThanOrEqual(next, start(2026, 11, 30))
    }

    func testUndoTickOfARepeatingTaskPutsTheOldDayBack() {
        let store = TaskStore(fileURL: fileURL)
        let (undo, step) = undoable(store)
        step { store.add("Stretch @daily") }
        let before = store.tasks[0].deadline
        step { store.toggle(store.tasks[0].id) }
        XCTAssertNotEqual(store.tasks[0].deadline, before)
        undo.undo()
        XCTAssertEqual(store.tasks[0].deadline, before)
    }

    func testSetRepeatGivesADayAndCanBeCleared() {
        let store = TaskStore(fileURL: fileURL)
        store.add("Call mum")
        let id = store.tasks[0].id
        store.setRepeat(.weekly, for: id)
        XCTAssertEqual(store.tasks[0].repeatRule, .weekly)
        XCTAssertNotNil(store.tasks[0].deadline)
        store.setRepeat(nil, for: id)
        XCTAssertNil(store.tasks[0].repeatRule)
    }

    // MARK: Snooze

    func testSnoozedTasksWaitInTheArchiveAndComeBackOnTheirDay() {
        let store = TaskStore(fileURL: fileURL)
        store.add("Renew passport")
        let id = store.tasks[0].id
        store.snooze([id], until: day(2026, 12, 7), now: day(2026, 11, 30))
        XCTAssertTrue(store.tasks[0].isArchived)
        XCTAssertEqual(store.tasks[0].snoozedUntil, start(2026, 12, 7))
        XCTAssertTrue(store.sortedTasks.isEmpty)

        XCTAssertEqual(store.wakeSnoozed(now: day(2026, 12, 6)), 0)          // not yet
        XCTAssertEqual(store.wakeSnoozed(now: day(2026, 12, 7, hour: 0)), 1) // that morning
        XCTAssertFalse(store.tasks[0].isArchived)
        XCTAssertNil(store.tasks[0].snoozedUntil)
        XCTAssertEqual(store.sortedTasks.count, 1)
        // Saved, so a relaunch sees it back on the list.
        XCTAssertFalse(TaskStore(fileURL: fileURL).tasks[0].isArchived)
    }

    func testSnoozeIgnoresDoneTasksAndPastDaysAndRestoreClearsIt() {
        let store = TaskStore(fileURL: fileURL)
        store.add("Done one")
        store.add("Open one")
        store.toggle(store.tasks[0].id)
        store.snooze(Set(store.tasks.map(\.id)), until: day(2026, 12, 7), now: day(2026, 11, 30))
        XCTAssertFalse(store.tasks[0].isArchived)     // finished tasks aren't snoozed
        XCTAssertTrue(store.tasks[1].isArchived)
        store.snooze([store.tasks[0].id], until: day(2026, 11, 29), now: day(2026, 11, 30))
        XCTAssertFalse(store.tasks[0].isArchived)     // a past day does nothing
        store.restore([store.tasks[1].id])
        XCTAssertNil(store.tasks[1].snoozedUntil)
    }

    func testWakingIsNotAnUndoStep() {
        let store = TaskStore(fileURL: fileURL)
        let (undo, step) = undoable(store)
        step { store.add("Later") }
        step { store.snooze([store.tasks[0].id], until: day(2026, 12, 7), now: day(2026, 11, 30)) }
        XCTAssertEqual(undo.undoActionName, "Snooze Task")
        store.wakeSnoozed(now: day(2026, 12, 8))
        XCTAssertEqual(undo.undoActionName, "Snooze Task")   // still the last thing you did
    }

    // MARK: Notes and search

    func testNotesAreTrimmedBlankRemovesAndSearchFindsThem() {
        let store = TaskStore(fileURL: fileURL)
        store.add("Book flights")
        let id = store.tasks[0].id
        store.setNotes("  Window seat, Lisbon in March \n", for: id)
        XCTAssertEqual(store.tasks[0].notes, "Window seat, Lisbon in March")
        let q = ArchiveSearch.words("lisb")
        XCTAssertTrue(ArchiveSearch.matches(q, store.tasks[0], includeNotes: true))
        XCTAssertFalse(ArchiveSearch.matches(q, store.tasks[0]))   // the archive offer reads titles and tags only
        store.setNotes("   ", for: id)
        XCTAssertNil(store.tasks[0].notes)
    }

    func testNewFieldsSurviveExportAndOldFilesStillLoad() throws {
        let store = TaskStore(fileURL: fileURL)
        store.add("Stretch @weekly")
        store.add("Later")
        store.setNotes("Hips and back", for: store.tasks[0].id)
        store.snooze([store.tasks[1].id], until: Date().addingTimeInterval(86_400 * 3))
        let data = try store.backup().encoded()
        let back = try Backup.decode(data)
        XCTAssertEqual(back.tasks.map(\.repeatRule), store.tasks.map(\.repeatRule))
        XCTAssertEqual(back.tasks.map(\.snoozedUntil), store.tasks.map(\.snoozedUntil))
        XCTAssertEqual(back.tasks.map(\.notes), store.tasks.map(\.notes))
        XCTAssertEqual(back.version, 1)

        let old = #"[{"id":"\#(UUID().uuidString)","title":"Old","isDone":false,"createdAt":"2026-10-01T09:00:00Z"}]"#
        let task = try JSONDecoder.iso.decode([TaskItem].self, from: Data(old.utf8))[0]
        XCTAssertNil(task.repeatRule)
        XCTAssertNil(task.snoozedUntil)
        XCTAssertNil(task.notes)
    }

    func testDeleteAllIsUndoable() {
        let store = TaskStore(fileURL: fileURL)
        let (undo, step) = undoable(store)
        step { store.add("Something #work") }
        step { store.deleteAll() }
        XCTAssertTrue(store.tasks.isEmpty && store.tags.isEmpty && store.events.isEmpty)
        undo.undo()
        XCTAssertEqual(store.tasks.count, 1)
    }

    // MARK: Morning brief and Plan my day

    private func sample(now: Date) -> [TaskItem] {
        let today = cal.startOfDay(for: now)
        let yesterday = cal.date(byAdding: .day, value: -1, to: today)!
        let nextWeek = cal.date(byAdding: .day, value: 7, to: today)!
        return [
            TaskItem(title: "Later low", priority: .low, deadline: nextWeek),
            TaskItem(title: "High no day", priority: .high),
            TaskItem(title: "Due today", deadline: today),
            TaskItem(title: "Overdue", deadline: yesterday),
            TaskItem(title: "Done overdue", isDone: true, deadline: yesterday),
            TaskItem(title: "Archived high", priority: .high, archivedAt: now),
            TaskItem(title: "Private", priority: .medium, notes: "secret door code"),
        ]
    }

    func testNeedsYouIsOverdueThenTodayThenHighOnly() {
        let now = day(2026, 11, 30)
        let urgent = Brief.needsYou(sample(now: now), now: now)
        XCTAssertEqual(urgent.map(\.title), ["Overdue", "Due today", "High no day"])
        XCTAssertEqual(Brief.summary(urgent, now: now), "1 overdue · 1 due today · 1 high priority")
        XCTAssertEqual(Brief.summary([], now: now), "")
    }

    func testPlanPromptListsOpenTasksUrgentFirstWithoutNotes() {
        let now = day(2026, 11, 30)
        let prompt = Brief.planPrompt(sample(now: now), now: now)
        let lines = prompt.components(separatedBy: "\n")
        XCTAssertTrue(lines[1].hasPrefix("- Overdue (overdue"))
        XCTAssertTrue(lines[2].hasPrefix("- Due today (due"))
        XCTAssertTrue(prompt.contains("- Private (medium priority)"))
        XCTAssertFalse(prompt.contains("secret"))          // notes never leave the Mac
        XCTAssertFalse(prompt.contains("Done overdue"))
        XCTAssertFalse(prompt.contains("Archived high"))

        let many = (1...20).map { TaskItem(title: "Task \($0)") }
        let long = Brief.planPrompt(many, now: now)
        XCTAssertEqual(long.components(separatedBy: "\n- ").count - 1, Brief.planLimit)
        XCTAssertTrue(long.contains("…and 5 more."))
        XCTAssertTrue(NextStep.planURL(for: many, inApp: false, now: now).absoluteString.hasPrefix("https://claude.ai/new?q="))
    }

    // MARK: Deadline reminders

    func testDigestSaysWhatIsDueAndOverdueOrNothing() {
        let now = day(2026, 11, 30)
        let tasks = sample(now: now)
        let today = Reminders.digest(for: now, tasks: tasks)
        XCTAssertEqual(today?.title, "1 due today · 1 overdue")
        XCTAssertEqual(today?.body, "Due today and Overdue")
        // Two days on, "Due today" and "Overdue" are both overdue; the archived and done ones never count.
        let later = Reminders.digest(for: day(2026, 12, 2), tasks: tasks)
        XCTAssertEqual(later?.title, "2 overdue")
        XCTAssertNil(Reminders.digest(for: now, tasks: [TaskItem(title: "No day")]))
    }

    func testFireDatesSkipATimeAlreadyPastToday() {
        let at10 = day(2026, 11, 30, hour: 10)
        let dates = Reminders.fireDates(from: at10, minutes: 9 * 60)
        XCTAssertEqual(dates.count, Reminders.daysAhead - 1)            // 9:00 today has passed
        XCTAssertEqual(dates.first, cal.date(byAdding: .hour, value: 9, to: start(2026, 12, 1)))
        XCTAssertEqual(Reminders.fireDates(from: day(2026, 11, 30, hour: 8), minutes: 9 * 60).count, Reminders.daysAhead)
    }
}

private extension JSONDecoder {
    static var iso: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }
}

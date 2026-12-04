import XCTest
@testable import Super_Simple_Todo

/// Deadlines mirrored into Calendar, against a fake calendar (the real one is never touched by tests).
final class CalendarSyncTests: XCTestCase {
    private final class FakeCalendar: CalendarWriter {
        var events: [String: (title: String, day: Date)] = [:]
        var calls: [String] = []
        var failCreating: Set<String> = []
        private var next = 0

        func event(_ id: String) -> (title: String, day: Date)? { events[id] }
        func create(_ entry: CalendarEntry) throws -> String {
            if failCreating.contains(entry.title) { throw CocoaError(.fileWriteNoPermission) }
            next += 1
            let id = "e\(next)"
            events[id] = (entry.title, entry.day)
            calls.append("create \(entry.title)")
            return id
        }
        func update(_ id: String, to entry: CalendarEntry) throws {
            events[id] = (entry.title, entry.day)
            calls.append("update \(entry.title)")
        }
        func delete(_ id: String) throws {
            calls.append("delete \(events[id]?.title ?? id)")
            events[id] = nil
        }
    }

    private let cal = Calendar.current
    private func day(_ n: Int) -> Date { cal.startOfDay(for: cal.date(byAdding: .day, value: n, to: Date())!) }

    func testOnlyOpenTasksOnTheListWithADeadlineBecomeEvents() {
        let tasks = [TaskItem(title: "Pay rent", deadline: day(2)),
                     TaskItem(title: "No date"),
                     TaskItem(title: "Done", isDone: true, deadline: day(1)),
                     TaskItem(title: "Parked", deadline: day(3), archivedAt: Date()),
                     TaskItem(title: "Late", deadline: day(-5))]
        XCTAssertEqual(CalendarSync.entries(for: tasks).map(\.title), ["Pay rent", "Late"])
    }

    func testCreatesThenUpdatesOnlyWhatChangedThenRemovesWhatLeft() {
        let fake = FakeCalendar()
        var rent = TaskItem(title: "Pay rent", deadline: day(2))
        let taxes = TaskItem(title: "Taxes", deadline: day(30))
        var result = CalendarSync.sync(CalendarSync.entries(for: [rent, taxes]), known: [:], writer: fake)
        XCTAssertEqual(fake.calls, ["create Pay rent", "create Taxes"])
        XCTAssertEqual(result.map.count, 2)
        XCTAssertNil(result.error)

        fake.calls = []
        result = CalendarSync.sync(CalendarSync.entries(for: [rent, taxes]), known: result.map, writer: fake)
        XCTAssertEqual(fake.calls, [])   // nothing changed, nothing written

        rent.title = "Pay rent (December)"
        rent.deadline = day(3)
        result = CalendarSync.sync(CalendarSync.entries(for: [rent, taxes]), known: result.map, writer: fake)
        XCTAssertEqual(fake.calls, ["update Pay rent (December)"])
        XCTAssertEqual(fake.events[result.map[rent.id]!]?.day, day(3))

        fake.calls = []
        rent.isDone = true
        result = CalendarSync.sync(CalendarSync.entries(for: [rent, taxes]), known: result.map, writer: fake)
        XCTAssertEqual(fake.calls, ["delete Pay rent (December)"])
        XCTAssertEqual(Array(result.map.keys), [taxes.id])
    }

    func testAnEventDeletedInCalendarComesBackWhileTheTaskHasADeadline() {
        let fake = FakeCalendar()
        let rent = TaskItem(title: "Pay rent", deadline: day(2))
        var result = CalendarSync.sync(CalendarSync.entries(for: [rent]), known: [:], writer: fake)
        fake.events = [:]   // deleted by hand in Calendar
        fake.calls = []
        result = CalendarSync.sync(CalendarSync.entries(for: [rent]), known: result.map, writer: fake)
        XCTAssertEqual(fake.calls, ["create Pay rent"])
        XCTAssertEqual(fake.events.count, 1)
    }

    func testOneFailureIsReportedAndTheRestStillSync() {
        let fake = FakeCalendar()
        fake.failCreating = ["Pay rent"]
        let result = CalendarSync.sync(CalendarSync.entries(for: [TaskItem(title: "Pay rent", deadline: day(2)),
                                                                   TaskItem(title: "Taxes", deadline: day(9))]),
                                       known: [:], writer: fake)
        XCTAssertNotNil(result.error)
        XCTAssertEqual(fake.calls, ["create Taxes"])
        XCTAssertEqual(result.map.count, 1)
    }

    func testStatusLine() {
        XCTAssertEqual(CalendarSync.status(count: 1, place: "On My Mac"), "1 deadline in Calendar (On My Mac)")
        XCTAssertEqual(CalendarSync.status(count: 4, place: "iCloud"), "4 deadlines in Calendar (iCloud)")
    }
}

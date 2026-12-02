import Combine
import XCTest
@testable import Super_Simple_Todo

/// Saving in the background, saying when a save fails, and the daily backups.
@MainActor
final class SavingTests: XCTestCase {
    private var folder: URL!
    private var fileURL: URL { folder.appendingPathComponent("Tasks.json") }
    private var cancellables = Set<AnyCancellable>()

    override func setUp() {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() {
        FileSaver.flush()
        try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path)
        try? FileManager.default.removeItem(at: folder)
        cancellables = []
    }

    // MARK: Background saving

    func testAChangeReachesDiskOnceWritesFinish() {
        let store = TaskStore(fileURL: fileURL)
        store.add("Book flights !!!")
        store.flush()
        let reopened = TaskStore(fileURL: fileURL)
        XCTAssertEqual(reopened.tasks.map(\.title), ["Book flights"])
        XCTAssertEqual(reopened.tasks[0].priority, .high)
    }

    func testReopeningWaitsForPendingWrites() {
        let store = TaskStore(fileURL: fileURL)
        for i in 1...50 { store.add("Task \(i)") }
        // No flush here: opening the files again waits for the queue first.
        XCTAssertEqual(TaskStore(fileURL: fileURL).tasks.count, 50)
    }

    func testWritesWaitingTheirTurnCollapseIntoTheNewest() {
        let saver = FileSaver()
        let gate = DispatchSemaphore(value: 0)
        FileSaver.queue.async { gate.wait() }   // hold the queue, as a slow disk would
        var written: [Int] = []
        let lock = NSLock()
        for i in 1...5 {
            saver.save({ lock.lock(); written.append(i); lock.unlock() }, done: { _ in })
        }
        gate.signal()
        FileSaver.flush()
        XCTAssertEqual(written, [5])   // only the newest state, once
    }

    func testAFailedSaveIsReportedAndClearedByTheNextGoodOne() {
        let store = TaskStore(fileURL: fileURL)
        store.flush()
        try! FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)   // read-only
        let failed = expectation(description: "save problem reported")
        store.$saveProblem.compactMap { $0 }.first().sink { _ in failed.fulfill() }.store(in: &cancellables)
        store.add("Pay rent")
        wait(for: [failed], timeout: 5)
        XCTAssertEqual(store.tasks.count, 1)   // the change itself is kept in the window

        try! FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path)
        let cleared = expectation(description: "save problem cleared")
        store.$saveProblem.dropFirst().filter { $0 == nil }.first().sink { _ in cleared.fulfill() }.store(in: &cancellables)
        store.retrySave()
        wait(for: [cleared], timeout: 5)
        XCTAssertEqual(TaskStore(fileURL: fileURL).tasks.map(\.title), ["Pay rent"])
    }

    // MARK: Daily backups

    private var backups: URL { DailyBackup.folder(for: fileURL) }
    private func names() -> [String] { DailyBackup.files(in: backups).map(\.lastPathComponent) }
    private func day(_ d: Int, month: Int = 12) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: month, day: d, hour: 9))!
    }

    func testBackupFileNamesAreRecognisedExactly() {
        XCTAssertEqual(DailyBackup.fileName(forDay: "2026-12-02"), "Super Simple Todo 2026-12-02.json")
        XCTAssertEqual(DailyBackup.day(inFileName: "Super Simple Todo 2026-12-02.json"), "2026-12-02")
        for other in ["Super Simple Todo 2026-12-2.json", "Super Simple Todo 2026-12-02 copy.json",
                      "Super Simple Todo 2026-12-02.txt", "notes.json", "Super Simple Todo abcd-ef-gh.json"] {
            XCTAssertNil(DailyBackup.day(inFileName: other), other)
        }
    }

    func testOneBackupADayThatImportsBackAsTheSameData() throws {
        let store = TaskStore(fileURL: fileURL)
        store.add("Renew passport #home @fri")
        store.backUpIfNeeded(now: day(2))
        store.add("Added later the same day")
        store.backUpIfNeeded(now: day(2))   // already checked today: nothing new
        store.flush()
        XCTAssertEqual(names(), ["Super Simple Todo 2026-12-02.json"])
        let saved = try Backup.decode(Data(contentsOf: DailyBackup.files(in: backups)[0]))
        XCTAssertEqual(saved.tasks.map(\.title), ["Renew passport"])   // the state when it was taken
        XCTAssertEqual(saved.tasks[0].tags, ["Home"])

        let restored = TaskStore(fileURL: folder.appendingPathComponent("other/Tasks.json"))
        restored.importBackup(saved, mode: .replace)
        XCTAssertEqual(restored.tasks, saved.tasks)
        try? FileManager.default.removeItem(at: folder.appendingPathComponent("other"))
    }

    func testOnlyTheNewestFourteenAreKeptAndOtherFilesAreLeftAlone() throws {
        let store = TaskStore(fileURL: fileURL)
        store.add("Something worth keeping")
        try FileManager.default.createDirectory(at: backups, withIntermediateDirectories: true)
        try Data("mine".utf8).write(to: backups.appendingPathComponent("notes.json"))
        for d in 1...16 { store.backUpIfNeeded(now: day(d, month: 11)) }
        store.flush()
        XCTAssertEqual(names().count, DailyBackup.keep)
        XCTAssertEqual(names().first, "Super Simple Todo 2026-11-03.json")
        XCTAssertEqual(names().last, "Super Simple Todo 2026-11-16.json")
        XCTAssertTrue(FileManager.default.fileExists(atPath: backups.appendingPathComponent("notes.json").path))
    }

    func testAnEmptyStoreIsntBackedUpSoGoodCopiesStay() {
        let store = TaskStore(fileURL: fileURL)
        store.add("Keep me")
        store.backUpIfNeeded(now: day(1))
        store.deleteAll()
        store.backUpIfNeeded(now: day(2))
        store.flush()
        XCTAssertEqual(names(), ["Super Simple Todo 2026-12-01.json"])
    }

    func testDeleteBackupsRemovesThemAll() {
        let store = TaskStore(fileURL: fileURL)
        store.add("Something")
        store.backUpIfNeeded(now: day(1))
        store.deleteBackups()
        store.flush()
        XCTAssertFalse(FileManager.default.fileExists(atPath: backups.path))
    }
}

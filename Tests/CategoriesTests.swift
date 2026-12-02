import XCTest
@testable import Super_Simple_Todo

/// Categories: coloured tags, one per task, seeded on first launch, and the Activity balance.
@MainActor
final class CategoriesTests: XCTestCase {
    private var fileURL: URL!
    private var folder: URL { fileURL.deletingLastPathComponent() }
    private let cal = Calendar.current

    override func setUp() {
        fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("Tasks.json")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() {
        FileSaver.flush()   // a background save can be mid-write
        try? FileManager.default.removeItem(at: folder)
    }

    private func write(_ json: String, to name: String) {
        try! json.data(using: .utf8)!.write(to: folder.appendingPathComponent(name))
    }

    private let starterCategories = ["Work", "Learning", "Home", "Health", "Purchases", "Fun", "Hobbies", "People"]

    // MARK: Seeding

    func testFreshInstallStartsWithEightCategoriesThenDaily() {
        let store = TaskStore(fileURL: fileURL)
        XCTAssertEqual(store.categoryNames, starterCategories)
        XCTAssertEqual(store.tags, starterCategories + ["Daily"])
        XCTAssertEqual(store.plainTags, ["Daily"])
        XCTAssertEqual(store.categories["Health"], .green)
        XCTAssertEqual(store.categories["Work"], .blue)
        XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent("Categories.json").path))
    }

    func testOldStarterTagsFoldIntoCategoriesOnTasksAndHistory() {
        write(#"["Daily","Fitness","Work","Study","Garden"]"#, to: "Tags.json")
        write(#"[{"id":"6F1C2B4E-1111-4A6B-9C11-000000000001","title":"Run","isDone":false,"priority":0,"tags":["Fitness","Daily"],"createdAt":"2026-11-01T09:00:00Z"}]"#,
              to: "Tasks.json")
        write(#"[{"id":"6F1C2B4E-1111-4A6B-9C11-0000000000E1","date":"2026-11-01T09:00:00Z","kind":"completed","taskTitle":"Read","tags":["Study"]}]"#,
              to: "Activity.json")
        let store = TaskStore(fileURL: fileURL)
        XCTAssertEqual(store.tags, starterCategories + ["Daily", "Garden"])
        XCTAssertEqual(store.tasks[0].tags, ["Health", "Daily"])
        XCTAssertEqual(store.category(of: store.tasks[0]), "Health")
        XCTAssertEqual(store.events[0].tags, ["Learning"])

        // Runs once: making Health plain again survives a relaunch.
        store.setCategoryColor(nil, for: "Health")
        let reloaded = TaskStore(fileURL: fileURL)
        XCTAssertNil(reloaded.categories["Health"])
        XCTAssertEqual(reloaded.tags, store.tags)
    }

    func testFoldSkippedWhenTheNewNameIsAlreadyATag() {
        write(#"["Fitness","health"]"#, to: "Tags.json")
        let store = TaskStore(fileURL: fileURL)
        XCTAssertTrue(store.tags.contains("Fitness"))
        XCTAssertEqual(store.categories["health"], .green)        // existing spelling kept
        XCTAssertNil(store.categories["Health"])
        XCTAssertNil(store.categories["Fitness"])
    }

    func testDeleteAllDoesNotBringTheStarterCategoriesBack() {
        let store = TaskStore(fileURL: fileURL)
        store.deleteAll()
        XCTAssertTrue(store.categories.isEmpty)
        XCTAssertTrue(TaskStore(fileURL: fileURL).categories.isEmpty)
    }

    // MARK: One category per task

    func testTypingTwoCategoriesKeepsTheFirstAndPutsItFirst() {
        let store = TaskStore(fileURL: fileURL)
        store.add("Run with Sam #sam #health #people")
        XCTAssertEqual(store.tasks[0].title, "Run with Sam")
        XCTAssertEqual(store.tasks[0].tags, ["Health", "Sam"])
        XCTAssertTrue(store.tags.contains("People"))
    }

    func testRenameWithACategoryReplacesTheOldOne() {
        let store = TaskStore(fileURL: fileURL)
        store.add("Plan trip #work #daily")
        store.rename(store.tasks[0].id, to: "Plan trip #fun #lisbon")
        XCTAssertEqual(store.tasks[0].tags, ["Fun", "Daily", "Lisbon"])
        store.rename(store.tasks[0].id, to: "Plan trip #paris")
        XCTAssertEqual(store.tasks[0].tags, ["Fun", "Daily", "Lisbon", "Paris"])  // plain tags only add
    }

    func testToggleTagReplacesTheCategory() {
        let store = TaskStore(fileURL: fileURL)
        store.add("Call Mum #people #daily")
        let id = store.tasks[0].id
        store.toggleTag("Home", for: id)
        XCTAssertEqual(store.tasks[0].tags, ["Home", "Daily"])
        store.toggleTag("Home", for: id)
        XCTAssertEqual(store.tasks[0].tags, ["Daily"])
    }

    func testSetCategoryForSeveralTasksIsOneUndoStep() {
        let store = TaskStore(fileURL: fileURL)
        store.add("A #work #x")
        store.add("B")
        let undo = UndoManager()
        undo.groupsByEvent = false
        store.undoManager = undo
        undo.beginUndoGrouping()
        store.setCategory("Hobbies", for: Set(store.tasks.map(\.id)))
        undo.endUndoGrouping()
        XCTAssertEqual(store.tasks.map(\.tags), [["Hobbies", "X"], ["Hobbies"]])
        undo.undo()
        XCTAssertEqual(store.tasks.map(\.tags), [["Work", "X"], []])
        store.undoManager = nil

        store.setCategory(nil, for: [store.tasks[0].id])
        XCTAssertEqual(store.tasks[0].tags, ["X"])
        store.setCategory("Garden", for: [store.tasks[1].id])          // not a category: ignored
        XCTAssertEqual(store.tasks[1].tags, [])
    }

    // MARK: Managing categories

    func testColourMakesATagACategoryAndRenameKeepsColourAndHistory() {
        let store = TaskStore(fileURL: fileURL)
        store.add("Water roses #garden")
        store.toggle(store.tasks[0].id)
        store.setCategoryColor(.teal, for: "Garden")
        XCTAssertEqual(store.categoryNames.last, "Garden")
        XCTAssertTrue(store.renameTag("Garden", to: "Outdoors"))
        XCTAssertEqual(store.categories["Outdoors"], .teal)
        XCTAssertNil(store.categories["Garden"])
        XCTAssertEqual(store.tasks[0].tags, ["Outdoors"])
        XCTAssertTrue(store.events.allSatisfy { $0.tags == ["Outdoors"] })
        store.deleteTag("Outdoors")
        XCTAssertNil(store.categories["Outdoors"])

        let reloaded = TaskStore(fileURL: fileURL)
        XCTAssertEqual(reloaded.categories, store.categories)
    }

    func testCategoryColourChangesAreUndoable() {
        let store = TaskStore(fileURL: fileURL)
        let undo = UndoManager()
        undo.groupsByEvent = false
        store.undoManager = undo
        undo.beginUndoGrouping()
        store.setCategoryColor(.rose, for: "Work")
        undo.endUndoGrouping()
        XCTAssertEqual(store.categories["Work"], .rose)
        undo.undo()
        XCTAssertEqual(store.categories["Work"], .blue)
    }

    // MARK: Export and import

    func testBackupCarriesCategoriesAndOlderFilesKeepThisMacsColours() throws {
        let source = TaskStore(fileURL: fileURL)
        source.setCategoryColor(.amber, for: "Daily")
        let decoded = try Backup.decode(try source.backup().encoded())
        XCTAssertEqual(decoded.categories?["Daily"], .amber)

        let otherURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("Tasks.json")
        defer { try? FileManager.default.removeItem(at: otherURL.deletingLastPathComponent()) }
        let target = TaskStore(fileURL: otherURL)
        target.importBackup(decoded, mode: .replace)
        XCTAssertEqual(target.categories["Daily"], .amber)

        // A file from before categories (no "categories" key) keeps the colours already here.
        var old = decoded
        old.categories = nil
        target.setCategoryColor(.plum, for: "Work")
        target.importBackup(old, mode: .replace)
        XCTAssertEqual(target.categories["Work"], .plum)
        XCTAssertEqual(target.categories["Daily"], .amber)
    }

    // MARK: Purchases, added later (2026-12-02)

    private let sevenStarters = #"{"Work":"blue","Learning":"indigo","Home":"teal","Health":"green","Fun":"amber","Hobbies":"rose","People":"plum"}"#
    private let sevenStarterTags = #"["Work","Learning","Home","Health","Fun","Hobbies","People","Daily"]"#

    func testExistingDataGetsPurchasesOnceAfterTheOtherCategories() {
        write(sevenStarters, to: "Categories.json")
        write(sevenStarterTags, to: "Tags.json")
        let store = TaskStore(fileURL: fileURL)
        XCTAssertEqual(store.categories["Purchases"], .olive)
        XCTAssertEqual(store.tags, ["Work", "Learning", "Home", "Health", "Fun", "Hobbies", "People", "Purchases", "Daily"])
        let saved = try! JSONDecoder().decode([String: CategoryColor].self,
                                              from: Data(contentsOf: folder.appendingPathComponent("Categories.json")))
        XCTAssertEqual(saved["Purchases"], .olive)   // on disk straight away

        // Deleting it keeps it gone: it's offered once per data folder, not on every launch.
        store.deleteTag("Purchases")
        store.flush()
        XCTAssertNil(TaskStore(fileURL: fileURL).categories["Purchases"])
    }

    func testAPlainPurchasesTagBecomesTheCategoryKeepingItsSpelling() {
        write(sevenStarters, to: "Categories.json")
        write(#"["Work","Learning","Home","Health","Fun","Hobbies","People","Daily","purchases"]"#, to: "Tags.json")
        let store = TaskStore(fileURL: fileURL)
        XCTAssertEqual(store.categories["purchases"], .olive)
        XCTAssertNil(store.categories["Purchases"])
        XCTAssertEqual(store.tags.suffix(2), ["purchases", "Daily"])
        XCTAssertEqual(store.tags.filter { $0.lowercased() == "purchases" }.count, 1)
    }

    func testPurchasesIsntAddedAfterDeleteAll() {
        write("{}", to: "Categories.json")
        write("[]", to: "Tags.json")
        let store = TaskStore(fileURL: fileURL)
        XCTAssertTrue(store.categories.isEmpty)
        XCTAssertTrue(store.tags.isEmpty)
    }

    func testPurchasesTypesAsACategory() {
        let store = TaskStore(fileURL: fileURL)
        store.add("Buy hiking boots #purchases #fun")
        XCTAssertEqual(store.tasks[0].tags, ["Purchases"])   // the first category typed wins
        XCTAssertEqual(store.categoryNames.firstIndex(of: "Purchases"), 4)   // between Health and Fun
    }

    // MARK: Balance

    func testBalanceCountsCompletionsByCategoryInRange() {
        let now = cal.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: 18))!
        func done(_ daysAgo: Int, _ tags: [String], kind: ActivityEvent.Kind = .completed) -> ActivityEvent {
            ActivityEvent(date: cal.date(byAdding: .day, value: -daysAgo, to: now)!, kind: kind,
                          taskTitle: "t", tags: tags)
        }
        let events = [done(0, ["Work"]), done(1, ["Daily", "Work"]), done(2, ["Health"]), done(3, []),
                      done(6, ["Fun"]), done(7, ["Fun"]),                   // 7 days ago: outside a 7-day range
                      done(0, ["Work"], kind: .added), done(0, ["Health"], kind: .uncompleted)]
        let categories: [String: CategoryColor] = ["Work": .blue, "Health": .green, "Fun": .amber]
        let shares = categoryBalance(events, categories: categories, order: ["Fun", "Work", "Daily", "Health"],
                                     days: 7, endingAt: now, calendar: cal)
        XCTAssertEqual(shares.map(\.label), ["Fun", "Work", "Health", "No category"])
        XCTAssertEqual(shares.map(\.count), [1, 2, 1, 1])
        XCTAssertEqual(categoryBalance(events, categories: categories, order: [], days: 7,
                                       endingAt: now, calendar: cal).map(\.label), ["No category"])
        XCTAssertTrue(categoryBalance([], categories: categories, order: ["Work"], days: 7).isEmpty)
    }

    func testSpokenTextNamesTheCategorySeparately() {
        XCTAssertEqual(TagChips.spokenText(["Sam", "Health"], colors: ["Health": .green]),
                       "Category: Health. Tags: Sam")
        XCTAssertEqual(TagChips.spokenText(["Sam"], colors: [:]), "Tags: Sam")
    }
}

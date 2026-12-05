import SwiftUI
import WidgetKit
import XCTest
@testable import Super_Simple_Todo

/// The desktop widget's snapshot and ticks, and what the Siri / Shortcuts actions say.
@MainActor
final class WidgetAndIntentsTests: XCTestCase {
    private var folder: URL!
    private let cal = Calendar.current

    override func setUp() {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() {
        FileSaver.flush()
        try? FileManager.default.removeItem(at: folder)
    }

    private func day(_ n: Int) -> Date { cal.startOfDay(for: cal.date(byAdding: .day, value: n, to: Date())!) }

    private var sampleTasks: [TaskItem] {
        [TaskItem(title: "Pay rent", priority: .medium, tags: ["Home"], deadline: day(-3)),
         TaskItem(title: "Finish report", priority: .high, tags: ["Work"], deadline: day(0)),
         TaskItem(title: "Buy printer ink", tags: ["Purchases", "errands"], deadline: day(0)),
         TaskItem(title: "Taxes", deadline: day(5), notes: "Private note"),
         TaskItem(title: "Far away", deadline: day(30)),
         TaskItem(title: "Big goal", priority: .high),
         TaskItem(title: "Someday"),
         TaskItem(title: "Done", isDone: true, deadline: day(0)),
         TaskItem(title: "Parked", deadline: day(-1), archivedAt: Date())]
    }

    private let colors: [String: CategoryColor] = ["Home": .teal, "Work": .blue, "Purchases": .olive]

    // MARK: Snapshot

    func testTheSnapshotHoldsTheWeekAheadAndHighPriorityOnly() throws {
        let snap = WidgetSnapshot.make(from: sampleTasks, categories: colors)
        XCTAssertEqual(snap.items.map(\.title), ["Pay rent", "Finish report", "Buy printer ink", "Taxes", "Big goal"])
        let ink = snap.items[2]
        XCTAssertEqual(ink.category, "Purchases")
        XCTAssertEqual(ink.colorLight, CategoryColor.olive.hex.light)
        try snap.write(to: folder)
        let text = try String(contentsOf: folder.appendingPathComponent(WidgetSnapshot.fileName), encoding: .utf8)
        XCTAssertFalse(text.contains("Private note"))   // notes never go to the widget
        XCTAssertEqual(WidgetSnapshot.read(from: folder)?.items, snap.items)   // the time is kept to the second
    }

    func testWhatNeedsYouFollowsTheBriefAndMovesOnAtMidnight() {
        let snap = WidgetSnapshot.make(from: sampleTasks, categories: colors)
        let today = snap.needsYou(now: Date())
        XCTAssertEqual(today.map(\.item.title), ["Pay rent", "Finish report", "Buy printer ink", "Big goal"])
        XCTAssertEqual(WidgetSnapshot.summary(today), "1 overdue · 2 due today · 1 high priority")
        // Tomorrow, today's two are overdue too, in the same order as the brief would give.
        let tomorrow = snap.needsYou(now: day(1).addingTimeInterval(3600))
        XCTAssertEqual(tomorrow.map(\.urgency), [.overdue, .overdue, .overdue, .high])
        XCTAssertEqual(Brief.needsYou(sampleTasks).map(\.title), today.map(\.item.title))
    }

    // MARK: Ticks from the widget

    func testATickFromTheWidgetTicksTheTaskOnceAndLeavesTheSnapshotAtOnce() throws {
        let store = TaskStore(fileURL: folder.appendingPathComponent("Tasks.json"))
        store.importBackup(Backup(exportedAt: Date(), tags: [], tasks: sampleTasks, activity: []), mode: .replace)
        let bridge = WidgetBridge(folder: store.widgetFolder)
        bridge.update(from: store)
        let rent = store.tasks.first { $0.title == "Pay rent" }!
        let done = store.tasks.first { $0.title == "Done" }!

        try WidgetTicks.add(rent.id, in: store.widgetFolder)
        try WidgetTicks.add(done.id, in: store.widgetFolder)   // already done: left alone, not unticked
        XCTAssertFalse(WidgetSnapshot.read(from: store.widgetFolder)!.items.contains { $0.id == rent.id })

        bridge.applyTicks(to: store)
        XCTAssertTrue(store.tasks.first { $0.id == rent.id }!.isDone)
        XCTAssertTrue(store.tasks.first { $0.id == done.id }!.isDone)
        XCTAssertEqual(store.events.filter { $0.kind == .completed }.count, 1)
        XCTAssertTrue(WidgetTicks.read(from: store.widgetFolder).isEmpty)
        bridge.applyTicks(to: store)   // nothing left to apply
        XCTAssertEqual(store.events.filter { $0.kind == .completed }.count, 1)
    }

    // MARK: Siri, Shortcuts and Spotlight

    func testAddingSaysWhatTheTaskBecame() {
        let store = TaskStore(fileURL: folder.appendingPathComponent("Tasks.json"))
        IntentsBridge.store = store
        defer { IntentsBridge.store = nil }
        store.add("Buy printer ink #purchases !! @today")
        let task = store.tasks.first { $0.title == "Buy printer ink" }!
        XCTAssertEqual(IntentText.added(task, category: store.category(of: task)),
                       "Added \u{201C}Buy printer ink\u{201D} (Purchases, Medium priority, due today).")
        XCTAssertEqual(IntentText.added(TaskItem(title: "Plain"), category: nil), "Added \u{201C}Plain\u{201D}.")
    }

    func testWhatsDueTodayReadsTheBrief() {
        XCTAssertEqual(IntentText.dueToday(sampleTasks),
                       "1 overdue · 2 due today · 1 high priority: Pay rent, Finish report, Buy printer ink, Big goal.")
        XCTAssertEqual(IntentText.dueToday([TaskItem(title: "Someday")]), "Nothing is overdue, due today or High priority.")
    }

    // MARK: How it looks (renders sample widgets for a look by eye; nothing is asserted about pixels)

    func testRenderSampleWidgets() throws {
        let snap = WidgetSnapshot.make(from: sampleTasks, categories: colors)
        let out = FileManager.default.temporaryDirectory.appendingPathComponent("SuperSimpleTodoWidgetRenders")
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let sizes: [(WidgetFamily, CGSize)] = [(.systemSmall, CGSize(width: 170, height: 170)),
                                               (.systemMedium, CGSize(width: 364, height: 170)),
                                               (.systemLarge, CGSize(width: 364, height: 382))]
        for scheme in [ColorScheme.light, .dark] {
            for (family, size) in sizes {
                let view = NeedsYouWidgetView(date: Date(), snapshot: snap, family: family)
                    .padding(16)
                    .frame(width: size.width, height: size.height)
                    .background(WidgetPalette.background(scheme))
                    .environment(\.colorScheme, scheme)
                let renderer = ImageRenderer(content: view)
                renderer.scale = 2
                let image = try XCTUnwrap(renderer.nsImage)
                let tiff = try XCTUnwrap(image.tiffRepresentation)
                let png = try XCTUnwrap(NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]))
                try png.write(to: out.appendingPathComponent("\(family)-\(scheme).png"))
            }
        }
        print("Widget renders: \(out.path)")
    }
}

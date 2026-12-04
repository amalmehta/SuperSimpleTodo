import Foundation
import WidgetKit

extension WidgetSnapshot {
    /// The open tasks on the list that could need you within the next week (overdue, due in 7 days or
    /// less, or High priority), soonest first, at most 40. Titles and categories only: no notes.
    @MainActor
    static func make(from tasks: [TaskItem], categories: [String: CategoryColor], now: Date = Date(),
                     calendar: Calendar = .current) -> WidgetSnapshot {
        let horizon = calendar.date(byAdding: .day, value: 7, to: calendar.startOfDay(for: now))!
        let chosen = tasks.enumerated()
            .filter { !$0.element.isDone && !$0.element.isArchived
                && ($0.element.priority == .high || ($0.element.deadline.map { $0 <= horizon } ?? false)) }
            .sorted { ($0.element.deadline ?? .distantFuture, -$0.element.priority.rawValue, $0.offset)
                    < ($1.element.deadline ?? .distantFuture, -$1.element.priority.rawValue, $1.offset) }
            .prefix(40)
            .map(\.element)
        let items = chosen.map { t -> Item in
            let category = t.tags.first { categories[$0] != nil }
            let hex = category.flatMap { categories[$0] }?.hex
            return Item(id: t.id, title: t.title, priority: t.priority.rawValue,
                        due: t.deadline.map(TaskItem.dayFormatter.string(from:)),
                        category: category, colorLight: hex?.light, colorDark: hex?.dark)
        }
        return WidgetSnapshot(written: now, items: items)
    }
}

/// The app's side of the desktop widget: keeps its snapshot current, asks WidgetKit to redraw, and
/// applies ticks made in the widget. Owned by the app delegate; never started while hosting the tests.
@MainActor
final class WidgetBridge {
    let folder: URL
    private var watcher: DispatchSourceFileSystemObject?

    init(folder: URL) { self.folder = folder }

    /// Ticks off the tasks ticked in the widget that are still open on the list (one undo step), then
    /// forgets the ticks.
    func applyTicks(to store: TaskStore) {
        let ids = WidgetTicks.read(from: folder)
        guard !ids.isEmpty else { return }
        WidgetTicks.clear(in: folder)
        let open = Set(ids).filter { id in store.tasks.contains { $0.id == id && !$0.isDone && !$0.isArchived } }
        if !open.isEmpty { store.toggle(open) }
    }

    /// Writes the snapshot when what the widget would show has changed, and asks for a redraw.
    func update(from store: TaskStore) {
        applyTicks(to: store)
        let snapshot = WidgetSnapshot.make(from: store.tasks, categories: store.categories)
        if let old = WidgetSnapshot.read(from: folder), old.items == snapshot.items { return }
        do {
            try snapshot.write(to: folder)
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            NSLog("Super Simple Todo: could not write the widget snapshot: \(error)")
        }
    }

    /// Calls `onChange` when something lands in the folder (a tick from the widget), so it's applied in
    /// seconds while the app runs.
    func watch(_ onChange: @escaping @MainActor () -> Void) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let fd = open(folder.path, O_EVTONLY)
        guard fd >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: .write, queue: .main)
        source.setEventHandler { MainActor.assumeIsolated { onChange() } }
        source.setCancelHandler { close(fd) }
        source.resume()
        watcher = source
    }
}

import AppIntents
import Foundation

/// The store the app's Siri, Shortcuts and Spotlight actions work on: the app delegate's one store,
/// set as the app starts (the system opens the app in the background to run an action).
@MainActor
enum IntentsBridge {
    static var store: TaskStore?
}

/// What the actions say back, worked out without the system so it's unit-tested directly.
enum IntentText {
    /// "Added “Buy printer ink” (Purchases, due Fri)." from what was typed and the task it became.
    static func added(_ task: TaskItem, category: String?, now: Date = Date(), calendar: Calendar = .current) -> String {
        var bits: [String] = []
        if let category { bits.append(category) }
        if task.priority != .none { bits.append("\(task.priority.name) priority") }
        if let deadline = task.deadline {
            bits.append("due " + (calendar.isDate(deadline, inSameDayAs: now) ? "today"
                                  : deadline.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())))
        }
        return "Added \u{201C}\(task.title)\u{201D}" + (bits.isEmpty ? "." : " (\(bits.joined(separator: ", "))).")
    }

    /// "2 overdue · 1 due today: Pay rent, Call the bank and Taxes." or a calm "nothing" line.
    static func dueToday(_ tasks: [TaskItem], now: Date = Date(), calendar: Calendar = .current) -> String {
        let urgent = Brief.needsYou(tasks, now: now, calendar: calendar)
        guard !urgent.isEmpty else { return "Nothing is overdue, due today or High priority." }
        return Brief.summary(urgent, now: now, calendar: calendar) + ": "
            + StaleTasks.summary(urgent.map(\.title), shown: 4) + "."
    }
}

enum TaskIntentError: LocalizedError {
    case notReady, empty
    var errorDescription: String? {
        switch self {
        case .notReady: "Super Simple Todo is still starting. Try again in a moment."
        case .empty: "There was no task to add."
        }
    }
}

/// "Add a task to Super Simple Todo": adds it as if typed in the add field, so #tag, !priority and
/// @day work. Runs in the app, on this Mac; nothing leaves it.
struct AddTaskIntent: AppIntent {
    static let title: LocalizedStringResource = "Add a Task"
    static let description = IntentDescription("Adds a task to Super Simple Todo. #tag, !!, @fri and @daily work as they do in the add field.")
    static let openAppWhenRun = false

    @Parameter(title: "Task", requestValueDialog: "What's the task?")
    var text: String

    static var parameterSummary: some ParameterSummary {
        Summary("Add \(\.$text) to Super Simple Todo")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<String> {
        guard let store = IntentsBridge.store else { throw TaskIntentError.notReady }
        let before = Set(store.tasks.map(\.id))
        store.add(text)
        guard let task = store.tasks.first(where: { !before.contains($0.id) }) else { throw TaskIntentError.empty }
        let line = IntentText.added(task, category: store.category(of: task))
        return .result(value: task.title, dialog: "\(line)")
    }
}

/// "What's due in Super Simple Todo": the morning brief's list, read out or shown.
struct DueTodayIntent: AppIntent {
    static let title: LocalizedStringResource = "What's Due Today"
    static let description = IntentDescription("Says what's overdue, due today or High priority in Super Simple Todo.")
    static let openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<String> {
        guard let store = IntentsBridge.store else { throw TaskIntentError.notReady }
        let line = IntentText.dueToday(store.tasks)
        return .result(value: line, dialog: "\(line)")
    }
}

/// Ready-made phrases for Siri and Spotlight; both actions also appear in the Shortcuts app.
struct TodoShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: AddTaskIntent(),
                    phrases: ["Add a task to \(.applicationName)", "New \(.applicationName) task"],
                    shortTitle: "Add a Task", systemImageName: "plus.circle")
        AppShortcut(intent: DueTodayIntent(),
                    phrases: ["What's due in \(.applicationName)", "What needs me today in \(.applicationName)"],
                    shortTitle: "What's Due Today", systemImageName: "checklist")
    }
}

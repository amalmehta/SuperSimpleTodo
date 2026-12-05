import SwiftUI

@main
struct SuperSimpleTodoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @AppStorage(Prefs.showMenuBar) private var showMenuBar = true
    private var store: TaskStore { appDelegate.store }

    var body: some Scene {
        Window("Super Simple Todo", id: "main") {
            ContentView()
                .environmentObject(store)
        }
        .defaultSize(width: 420, height: 560)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Task") { NotificationCenter.default.post(name: .newTask, object: nil) }
                    .keyboardShortcut("n")
            }
            CommandGroup(after: .newItem) {
                Divider()
                Button("Export…") { BackupPanels.export(store) }
                Button("Import…") { BackupPanels.importFile(into: store) }
            }
            CommandGroup(before: .toolbar) {
                Button("Tasks") { NotificationCenter.default.post(name: .showTab, object: "tasks") }
                    .keyboardShortcut("1", modifiers: [.command, .option])
                Button("Calendar") { NotificationCenter.default.post(name: .showTab, object: "calendar") }
                    .keyboardShortcut("2", modifiers: [.command, .option])
                Button("Activity") { NotificationCenter.default.post(name: .showTab, object: "activity") }
                    .keyboardShortcut("3", modifiers: [.command, .option])
                Button("Archive") { NotificationCenter.default.post(name: .toggleArchive, object: nil) }
                    .keyboardShortcut("a", modifiers: [.command, .shift])
                Button("Find…") { NotificationCenter.default.post(name: .findTasks, object: nil) }
                    .keyboardShortcut("f")
                Divider()
            }
            CommandMenu("Tasks") {
                // ⌘1–⌘3 match typing !, !! or !!! after a task.
                ForEach(Priority.allCases.reversed()) { p in
                    Button(p == .none ? "No Priority" : "\(p.name) Priority") {
                        NotificationCenter.default.post(name: .setPriority, object: p)
                    }
                    .keyboardShortcut(KeyEquivalent(Character("\(p.rawValue)")))
                }
                Divider()
                Button("Plan My Day with Claude") { NotificationCenter.default.post(name: .planDay, object: nil) }
                    .keyboardShortcut("p", modifiers: [.command, .shift])
                Button("Review Tasks…") { NotificationCenter.default.post(name: .reviewUntouched, object: nil) }
                    .disabled(ReviewSession.candidates(in: store.tasks).isEmpty)
                Divider()
                Button("Archive Selected") { NotificationCenter.default.post(name: .archiveSelection, object: nil) }
                    .keyboardShortcut("a", modifiers: [.command, .control])
                Button("Archive Done") { store.archiveDone() }
                    .keyboardShortcut(.delete, modifiers: [.command, .shift])
                    .disabled(store.doneCount == 0)
            }
        }

        Settings {
            SettingsView()
                .environmentObject(store)
                .environmentObject(appDelegate.calendarSyncer)
        }

        MenuBarExtra("Super Simple Todo", systemImage: "checklist", isInserted: $showMenuBar) {
            MenuBarPanel()
                .environmentObject(store)
        }
        .menuBarExtraStyle(.window)
    }
}

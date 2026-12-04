import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: TaskStore
    @EnvironmentObject private var calendarSyncer: CalendarSyncer
    @AppStorage("hideDoneTasks") private var hideDoneTasks = false
    @State private var newTag = ""
    @State private var renaming: String?
    @State private var renameText = ""
    @State private var confirmClear = false
    @State private var confirmDeleteAll = false
    @AppStorage(Prefs.remindersOn) private var remindersOn = false
    @AppStorage(Prefs.reminderMinutes) private var reminderMinutes = Prefs.defaultReminderMinutes
    @AppStorage(Prefs.showMenuBar) private var showMenuBar = true
    @AppStorage(Prefs.quickAddHotKey) private var quickAddHotKey = true
    /// Shown when macOS has notifications turned off for the app.
    @State private var notificationsBlocked = false

    /// The reminder time as a date today, for the time picker.
    private var reminderTime: Binding<Date> {
        Binding(get: {
            Calendar.current.date(byAdding: .minute, value: reminderMinutes, to: Calendar.current.startOfDay(for: Date()))!
        }, set: { date in
            let c = Calendar.current.dateComponents([.hour, .minute], from: date)
            reminderMinutes = (c.hour ?? 9) * 60 + (c.minute ?? 0)
        })
    }

    var body: some View {
        Form {
            Section {
                Toggle("Hide done tasks", isOn: $hideDoneTasks)
            }
            Section {
                Toggle("Remind me about deadlines", isOn: $remindersOn)
                    .onChange(of: remindersOn) { _, on in
                        guard on else { return }
                        Task {
                            let allowed = await Reminders.requestPermission()
                            notificationsBlocked = !allowed
                            if !allowed { remindersOn = false }
                        }
                    }
                if remindersOn {
                    DatePicker("Every day at", selection: reminderTime, displayedComponents: .hourAndMinute)
                }
                if notificationsBlocked {
                    Text("Notifications are off for Super Simple Todo. Turn them on in System Settings \u{25B8} Notifications, then try again.")
                        .font(.caption)
                        .foregroundStyle(Theme.terracotta)
                }
            } header: {
                Text("Reminders")
            } footer: {
                Text("One notification a day, only when something is due or overdue, e.g. \u{201C}2 due today \u{00B7} 1 overdue: Pay rent, Run 5k and 1 more\u{201D}. It's worked out on this Mac for the next 7 days; open the app at least once a week to keep it going.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            CalendarSettingsSection()
            Section {
                Toggle("Show in the menu bar", isOn: $showMenuBar)
                Toggle("Quick Add from any app with \u{2303}\u{2325}Space", isOn: $quickAddHotKey)
            } header: {
                Text("Menu Bar and Quick Add")
            } footer: {
                Text("The menu bar icon opens a small panel to add a task and tick off what needs you today. \u{2303}\u{2325}Space opens a floating add field over whatever you're doing.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section {
                List {
                    ForEach(store.tags, id: \.self) { name in
                        HStack {
                            if renaming == name {
                                TextField("Name", text: $renameText)
                                    .onSubmit(commitRename)
                                    .onExitCommand { renaming = nil }
                            } else {
                                categoryMenu(name)
                                Text(name)
                                Text("\(store.tasks.filter { $0.tags.contains(name) }.count)")
                                    .foregroundStyle(.tertiary)
                            }
                            Spacer()
                            Button("Rename") { renaming = name; renameText = name }
                                .buttonStyle(.borderless)
                            Button {
                                store.deleteTag(name)
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Delete \(name)")
                            .help("Delete tag; it's removed from every task")
                        }
                    }
                    .onMove { store.moveTag(from: $0, to: $1) }
                }
                .frame(height: 210)
                HStack {
                    TextField("New tag", text: $newTag)
                        .onSubmit(addTag)
                    Button("Add", action: addTag)
                        .disabled(newTag.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            } header: {
                Text("Tags and Categories")
            } footer: {
                Text("A tag with a colour is a category, the one area a task belongs to. Click a dot to colour a tag or make it plain; related areas share a colour family. Drag to reorder. Renaming updates every task; deleting removes it from them.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section {
                HStack {
                    Text("\(store.events.count) actions recorded")
                    Spacer()
                    Button("Clear History…") { confirmClear = true }
                        .disabled(store.events.isEmpty)
                }
            } header: {
                Text("History")
            } footer: {
                Text("Clears the Activity tab's chart and timeline. Your tasks stay. To remove single entries, select them on the Activity tab and press ⌫, or right-click to edit. ⌘Z in the main window undoes.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Stored only on this Mac, in your Library folder:", systemImage: "lock")
                    Text("Tasks.json (\(store.tasks.count) tasks, with notes), Tags.json (\(store.tags.count) tags), Categories.json (\(store.categories.count) categories) and Activity.json (\(store.events.count) actions).")
                        .foregroundStyle(.secondary)
                    Text(backupLine)
                        .foregroundStyle(.secondary)
                    Text("Nothing is sent anywhere by the app: no account, no analytics, no network. Ask Claude and Plan my day open Claude with task titles typed in (never notes); you choose whether to press send. Reminders are scheduled by macOS on this Mac. Calendar, if you turn it on, holds deadline titles and days in the account you choose there. The desktop widget reads a small copy of open titles (no notes) kept beside your data, and Siri reads titles aloud when you ask what's due.")
                        .foregroundStyle(.secondary)
                }
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Button("Show in Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting([TaskStore.defaultFileURL])
                    }
                    Button("Export…") { BackupPanels.export(store) }
                }
                HStack {
                    Button("Show Backups") {
                        let folder = store.backupFolder
                        if FileManager.default.fileExists(atPath: folder.path) {
                            NSWorkspace.shared.activateFileViewerSelecting([DailyBackup.files(in: folder).last ?? folder])
                        } else {
                            NSSound.beep()
                        }
                    }
                    .help("The daily copies, newest last")
                    Button("Restore…") { BackupPanels.importFile(into: store, from: store.backupFolder) }
                        .help("Pick a daily copy, then Merge or Replace (\u{2318}Z undoes it)")
                    Spacer()
                    Button("Delete All Data…", role: .destructive) { confirmDeleteAll = true }
                }
            } header: {
                Text("Your Data")
            }
            Section("Keyboard Shortcuts") {
                ForEach(ShortcutGuide.all, id: \.keys) { shortcut in
                    LabeledContent(shortcut.action) {
                        Text(shortcut.keys)
                            .monospaced()
                            .accessibilityLabel(Self.spoken(shortcut.keys))
                    }
                }
            }
        }
        .formStyle(.grouped)
        .confirmationDialog("Delete all your data?", isPresented: $confirmDeleteAll) {
            Button("Delete Everything", role: .destructive) {
                store.deleteAll()
                store.deleteBackups()
                calendarSyncer.removeCalendar()
                UserDefaults.standard.set(false, forKey: CalendarSyncer.onKey)
            }
        } message: {
            Text("This deletes every task (archived ones too), tag and history entry from this Mac, the daily backups, and the Super Simple Todo calendar if Calendar is on. Export first if you want a copy. Until you quit, \u{2318}Z in the main window brings the tasks back, but not the backups.")
        }
        .confirmationDialog("Clear all history?", isPresented: $confirmClear) {
            Button("Clear History", role: .destructive) { store.clearHistory() }
        } message: {
            Text("This removes every entry from the Activity tab. Your tasks aren't affected.")
        }
        .frame(width: 380)
    }

    /// "A copy is saved each day you open the app (the last 14 are kept). Latest: today."
    private var backupLine: String {
        let base = "A copy of everything is saved in Backups each day you open the app; the last \(DailyBackup.keep) are kept."
        guard let latest = DailyBackup.files(in: store.backupFolder).last,
              let key = DailyBackup.day(inFileName: latest.lastPathComponent),
              let day = TaskItem.dayFormatter.date(from: key) else { return base + " None yet." }
        let when = Calendar.current.isDateInToday(day) ? "today"
            : day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        return base + " Latest: \(when)."
    }

    /// Key symbols spelled out for VoiceOver ("⇧⌘⌫" → "Shift Command Delete").
    static func spoken(_ keys: String) -> String {
        let names: [Character: String] = ["⌘": "Command ", "⌃": "Control ", "⇧": "Shift ", "⌥": "Option ", "⌫": "Delete",
                                          "↑": "Up Arrow", "↓": "Down Arrow", "/": "or"]
        return keys.map { names[$0] ?? String($0) }.joined()
            .split(separator: " ").joined(separator: " ")
    }

    /// A dot showing the tag's colour (hollow for a plain tag) that opens a menu to change it.
    private func categoryMenu(_ name: String) -> some View {
        let color = store.categories[name]
        return Menu {
            Picker("Colour", selection: Binding(
                get: { color },
                set: { store.setCategoryColor($0, for: name) }
            )) {
                Text("Plain Tag (No Category)").tag(CategoryColor?.none)
                ForEach(CategoryColor.allCases) { c in Text(c.name).tag(CategoryColor?.some(c)) }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            // A menu button draws its label as a template (one colour), so the dot is a ready-coloured image.
            if let color {
                Image(nsImage: color.dot)
            } else {
                Image(systemName: "circle.dashed").foregroundStyle(.secondary)
            }
        }
        .frame(width: 14)
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(color == nil ? "A plain tag. Pick a colour to make it a category." : "Category colour: \(color!.name)")
        .accessibilityLabel(color == nil ? "\(name) is a plain tag" : "\(name) is a category, \(color!.name)")
    }

    private func addTag() {
        store.addTag(newTag)
        newTag = ""
    }

    private func commitRename() {
        if let old = renaming { store.renameTag(old, to: renameText) }
        renaming = nil
    }
}

/// Settings ▸ Calendar: turn on deadlines in Calendar, choose the account (On My Mac when macOS offers
/// it), see how many are there, and turn it off (which removes the app's calendar).
private struct CalendarSettingsSection: View {
    @EnvironmentObject private var store: TaskStore
    @EnvironmentObject private var syncer: CalendarSyncer
    @AppStorage(CalendarSyncer.onKey) private var isOn = false
    @AppStorage(CalendarSyncer.placeKey) private var placeID = ""
    @State private var places: [CalendarPlace] = []
    @State private var blocked = false
    @State private var confirmOff = false

    private var place: CalendarPlace? { places.first { $0.id == placeID } }

    private var toggle: Binding<Bool> {
        Binding(get: { isOn }, set: { on in
            if on { turnOn() } else { confirmOff = true }
        })
    }

    var body: some View {
        Section {
            Toggle("Show deadlines in Calendar", isOn: toggle)
            if isOn {
                Picker("Where", selection: $placeID) {
                    if place == nil { Text("Choose\u{2026}").tag("") }
                    ForEach(places) { Text($0.name).tag($0.id) }
                }
                .onChange(of: placeID) { old, _ in
                    if !old.isEmpty { syncer.removeCalendar() }   // moving: the old calendar goes
                    syncer.sync(store.tasks)
                }
                if place == nil {
                    Text(places.contains(where: \.isOnThisMac) ? "Choose where the calendar goes."
                         : "On My Mac isn't offered while iCloud calendars are on. Choose an account, or turn this off.")
                        .font(.caption)
                        .foregroundStyle(Theme.terracotta)
                } else if let place, !place.isOnThisMac {
                    Text("\(place.name) keeps these titles and days on its servers and shows them on your other devices.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let problem = syncer.problem {
                    Text(problem).font(.caption).foregroundStyle(Theme.terracotta)
                } else if !syncer.status.isEmpty {
                    Text(syncer.status).font(.caption).foregroundStyle(.secondary)
                }
            }
            if blocked {
                Text("Calendar access is off for Super Simple Todo. Turn it on in System Settings \u{25B8} Privacy & Security \u{25B8} Calendars, then try again.")
                    .font(.caption)
                    .foregroundStyle(Theme.terracotta)
            }
        } header: {
            Text("Calendar")
        } footer: {
            Text("Open tasks with a deadline show as all-day events in a calendar of their own, \u{201C}Super Simple Todo\u{201D}, and follow your changes; finished and archived tasks leave it. Only titles and days go there, never notes or tags. Change tasks here: edits made in Calendar are put back.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .onAppear { places = syncer.places() }
        .confirmationDialog("Remove the Super Simple Todo calendar?", isPresented: $confirmOff) {
            Button("Remove Calendar", role: .destructive) {
                syncer.removeCalendar()
                isOn = false
            }
        } message: {
            Text("Its events leave Calendar on every device that shows it. Your tasks and your other calendars aren't touched.")
        }
    }

    private func turnOn() {
        Task {
            let allowed = await syncer.requestAccess()
            blocked = !allowed
            guard allowed else { return }
            places = syncer.places()
            if place == nil, let local = places.first(where: \.isOnThisMac) { placeID = local.id }
            isOn = true
            syncer.sync(store.tasks)
        }
    }
}

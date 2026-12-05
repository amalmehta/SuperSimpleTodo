import Foundation

/// Holds the tasks, tags and activity log, and saves them to JSON files after every change.
/// Every change goes through `change(_:_:)`, which also makes it undoable.
@MainActor
final class TaskStore: ObservableObject {
    @Published private(set) var tasks: [TaskItem] = []
    @Published private(set) var events: [ActivityEvent] = []
    /// Known tag names in display order (offered in menus and Settings).
    @Published private(set) var tags: [String] = []
    /// Tags that are categories, with their colour. A task has at most one category.
    @Published private(set) var categories: [String: CategoryColor] = [:]
    /// Set by the window so ⌘Z / ⇧⌘Z work; nil in tests unless a test sets one.
    var undoManager: UndoManager?
    /// Why the last save failed (e.g. the disk is full), or nil while the files are up to date.
    /// The app says so in an alert and in the footer; the next change, or Try Again, saves again.
    @Published private(set) var saveProblem: String?

    private let saver = FileSaver()
    /// The day the daily backup was last checked, so the minute timer goes to the disk once a day.
    private var backupCheckedDay: String?

    private let fileURL: URL
    private var activityURL: URL {
        fileURL.deletingLastPathComponent().appendingPathComponent("Activity.json")
    }
    private var tagsURL: URL {
        fileURL.deletingLastPathComponent().appendingPathComponent("Tags.json")
    }
    private var categoriesURL: URL {
        fileURL.deletingLastPathComponent().appendingPathComponent("Categories.json")
    }
    /// Written by the sections version of the app; read once by `migrateSections` to carry its names over as tags.
    private var legacySectionsURL: URL {
        fileURL.deletingLastPathComponent().appendingPathComponent("Sections.json")
    }

    static let starterTags = ["Daily", "Fitness", "Work", "Study"]

    /// True when the app was launched only to host the unit tests (Xcode sets this variable for that run).
    nonisolated static var isTestHost: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    /// Where the test host keeps its data: a fresh empty folder per run, so tests never read or write yours.
    nonisolated static let testHostFileURL = FileManager.default.temporaryDirectory
        .appendingPathComponent("SuperSimpleTodo-TestHost-\(UUID().uuidString)", isDirectory: true)
        .appendingPathComponent("Tasks.json")

    /// Preferences the store keeps for itself. The test host gets its own domain, so a test run can't
    /// change what the real app remembers.
    static let defaults: UserDefaults = isTestHost
        ? UserDefaults(suiteName: "com.amalmehta.SuperSimpleTodo.TestHost")! : .standard

    nonisolated static var defaultFileURL: URL {
        if isTestHost { return testHostFileURL }
        // For trying the app on sample data: `open "Super Simple Todo.app" --args -TasksFile /path/Tasks.json`
        if let path = UserDefaults.standard.string(forKey: "TasksFile") {
            return URL(fileURLWithPath: path)
        }
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return support.appendingPathComponent("Super Simple Todo", isDirectory: true)
            .appendingPathComponent("Tasks.json")
    }

    init(fileURL: URL = TaskStore.defaultFileURL) {
        self.fileURL = fileURL
        FileSaver.flush()   // an earlier store's writes land before these files are read
        load()
    }

    /// Tasks on the list, in the order added (archived ones left out).
    var activeTasks: [TaskItem] { tasks.filter { !$0.isArchived } }

    /// The archive: parked open tasks first, then finished ones, most recently archived first.
    var archivedTasks: [TaskItem] { ArchiveSearch.sorted(tasks.filter(\.isArchived)) }

    /// Finished tasks still on the list.
    var doneCount: Int { tasks.filter { $0.isDone && !$0.isArchived }.count }

    /// The list: open tasks first, then done ones; within each, highest priority first, then the order
    /// added. Archived tasks aren't on it (nor on the calendar).
    var sortedTasks: [TaskItem] {
        tasks.enumerated()
            .filter { !$0.element.isArchived }
            .sorted {
                ($1.element.isDone ? 1 : 0, $0.element.priority, $1.offset)
                    > ($0.element.isDone ? 1 : 0, $1.element.priority, $0.offset)
            }
            .map(\.element)
    }

    /// The tasks the list shows: sorted, optionally without done ones, optionally only one tag's.
    func visibleTasks(hideDone: Bool, tag: String?) -> [TaskItem] {
        TagFilter(tag: tag).apply(to: sortedTasks, hideDone: hideDone)
    }

    /// Category names in tag order.
    var categoryNames: [String] { tags.filter { categories[$0] != nil } }

    /// Tags that aren't categories, in order.
    var plainTags: [String] { tags.filter { categories[$0] == nil } }

    /// The task's category: its first tag that is one.
    func category(of task: TaskItem) -> String? { task.tags.first { categories[$0] != nil } }

    // MARK: Tasks

    /// Adds a task. Words like "!", "!!" or "!!!" set Low, Medium or High priority, each "#word"
    /// adds that tag (creating it if it doesn't exist yet), and "@fri", "@tomorrow" or "@oct30" sets a deadline.
    func add(_ title: String) {
        let parsed = Self.parse(Self.flatten(title))
        guard !parsed.title.isEmpty else { return }
        change("Add Task") {
            // A repeating task with no day given is due today.
            let deadline = parsed.deadline ?? (parsed.repeatRule == nil ? nil : Calendar.current.startOfDay(for: Date()))
            let typed = parsed.tags.compactMap { ensureTag(Self.tagName(fromTag: $0)) }.uniqued()
            let task = TaskItem(title: parsed.title, priority: parsed.priority,
                                tags: withOneCategory(typed),
                                deadline: deadline, link: parsed.link, repeatRule: parsed.repeatRule)
            tasks.append(task)
            log(.added, task)
        }
    }

    /// Changes a task's title. "#tags" in the new text are added, "!" markers set the priority,
    /// and an "@day" sets the deadline.
    func rename(_ id: UUID, to text: String) {
        let parsed = Self.parse(Self.flatten(text))
        guard let i = tasks.firstIndex(where: { $0.id == id }), !parsed.title.isEmpty else { return }
        let newTags = parsed.tags.map { Self.tagName(fromTag: $0) }
        let samePriority = parsed.priority == .none || parsed.priority == tasks[i].priority
        let sameDeadline = parsed.deadline == nil || parsed.deadline == tasks[i].deadline
        let sameLink = parsed.link == nil || parsed.link == tasks[i].link
        let sameRepeat = parsed.repeatRule == nil || parsed.repeatRule == tasks[i].repeatRule
        guard parsed.title != tasks[i].title || !newTags.isEmpty || !samePriority || !sameDeadline || !sameLink
                || !sameRepeat
        else { return }
        change("Edit Task") {
            tasks[i].title = parsed.title
            tasks[i].touchedAt = Date()
            if let deadline = parsed.deadline { tasks[i].deadline = deadline }
            if let link = parsed.link { tasks[i].link = link }
            if let rule = parsed.repeatRule {
                tasks[i].repeatRule = rule
                if tasks[i].deadline == nil { tasks[i].deadline = Calendar.current.startOfDay(for: Date()) }
            }
            let typed = newTags.compactMap(ensureTag)
            if let category = typed.first(where: { categories[$0] != nil }) {
                tasks[i].tags = [category] + tasks[i].tags.filter { categories[$0] == nil }
            }
            for name in typed where categories[name] == nil && !tasks[i].tags.contains(name) {
                tasks[i].tags.append(name)
            }
            if !samePriority {
                tasks[i].priority = parsed.priority
                log(.priorityChanged, tasks[i], detail: parsed.priority.name)
            }
        }
    }

    /// Sets or clears a task's deadline (any time on that day counts as the day).
    func setDeadline(_ date: Date?, for id: UUID, calendar: Calendar = .current) {
        guard let i = tasks.firstIndex(where: { $0.id == id }) else { return }
        let day = date.map { calendar.startOfDay(for: $0) }
        guard tasks[i].deadline != day else { return }
        change(day == nil ? "Remove Deadline" : "Set Deadline") {
            tasks[i].deadline = day
            tasks[i].touchedAt = Date()
        }
    }

    /// Review ▸ Today: due today and touched now, so it stops counting as untouched (also when it was
    /// already due today, which `setDeadline` would leave alone).
    func dueToday(_ id: UUID, now: Date = Date(), calendar: Calendar = .current) {
        guard let i = tasks.firstIndex(where: { $0.id == id }) else { return }
        change("Make Due Today") {
            tasks[i].deadline = calendar.startOfDay(for: now)
            tasks[i].touchedAt = now
        }
    }

    /// Review ▸ Keep: leaves the task as it is but counts as touching it, so the 30-day clock starts again.
    func keep(_ ids: Set<UUID>, now: Date = Date()) {
        let indices = tasks.indices.filter { ids.contains(tasks[$0].id) }
        guard !indices.isEmpty else { return }
        change(indices.count == 1 ? "Keep Task" : "Keep Tasks") {
            for i in indices { tasks[i].touchedAt = now }
        }
    }

    /// Sets or removes a task's link. Returns false (and changes nothing) if the text isn't a web address.
    @discardableResult
    func setLink(_ text: String?, for id: UUID) -> Bool {
        guard let i = tasks.firstIndex(where: { $0.id == id }) else { return false }
        var url: URL?
        if let text, !text.trimmingCharacters(in: .whitespaces).isEmpty {
            guard let parsed = Self.webAddress(text, requireMarker: false) else { return false }
            url = parsed
        }
        guard tasks[i].link != url else { return true }
        change(url == nil ? "Remove Link" : "Set Link") {
            tasks[i].link = url
            tasks[i].touchedAt = Date()
        }
        return true
    }

    /// Tasks due on the given day, open ones first, then by priority.
    func tasks(dueOn day: Date, calendar: Calendar = .current) -> [TaskItem] {
        sortedTasks.filter { $0.deadline.map { calendar.isDate($0, inSameDayAs: day) } ?? false }
    }

    /// Completions logged on the given day, earliest first.
    func completions(on day: Date, calendar: Calendar = .current) -> [ActivityEvent] {
        events.filter { $0.kind == .completed && calendar.isDate($0.date, inSameDayAs: day) }
    }

    func setPriority(_ priority: Priority, for id: UUID) {
        setPriority(priority, for: Set([id]))
    }

    /// Sets the priority of several tasks as one undo step.
    func setPriority(_ priority: Priority, for ids: Set<UUID>) {
        let indices = tasks.indices.filter { ids.contains(tasks[$0].id) && tasks[$0].priority != priority }
        guard !indices.isEmpty else { return }
        change("Change Priority") {
            for i in indices {
                tasks[i].priority = priority
                tasks[i].touchedAt = Date()
                log(.priorityChanged, tasks[i], detail: priority.name)
            }
        }
    }

    func toggle(_ id: UUID) {
        toggle(Set([id]))
    }

    /// Ticks or unticks tasks. If any of them is open, all become done; otherwise all reopen.
    /// A repeating task is logged as completed and comes straight back, open, due on its next day.
    func toggle(_ ids: Set<UUID>, now: Date = Date(), calendar: Calendar = .current) {
        let indices = tasks.indices.filter { ids.contains(tasks[$0].id) }
        guard !indices.isEmpty else { return }
        let markDone = indices.contains { !tasks[$0].isDone }
        change(markDone ? "Complete" : "Untick") {
            for i in indices where tasks[i].isDone != markDone {
                tasks[i].touchedAt = now
                if markDone, let rule = tasks[i].repeatRule {
                    log(.completed, tasks[i])
                    tasks[i].deadline = rule.nextDeadline(from: tasks[i].deadline, now: now, calendar: calendar)
                    continue
                }
                tasks[i].isDone = markDone
                log(markDone ? .completed : .uncompleted, tasks[i])
            }
        }
    }

    /// Makes a task repeat (or stop repeating). A repeating task needs a day, so it gets today if it has none.
    func setRepeat(_ rule: Repeat?, for id: UUID, calendar: Calendar = .current) {
        guard let i = tasks.firstIndex(where: { $0.id == id }), tasks[i].repeatRule != rule else { return }
        change(rule == nil ? "Stop Repeating" : "Repeat") {
            tasks[i].repeatRule = rule
            tasks[i].touchedAt = Date()
            if rule != nil, tasks[i].deadline == nil { tasks[i].deadline = calendar.startOfDay(for: Date()) }
        }
    }

    /// Sets or clears a task's note. Blank text removes it.
    func setNotes(_ text: String, for id: UUID) {
        guard let i = tasks.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let notes = trimmed.isEmpty ? nil : trimmed
        guard tasks[i].notes != notes else { return }
        change(notes == nil ? "Remove Note" : "Edit Note") {
            tasks[i].notes = notes
            tasks[i].touchedAt = Date()
        }
    }

    func delete(_ id: UUID) {
        delete(Set([id]))
    }

    func delete(_ ids: Set<UUID>) {
        guard tasks.contains(where: { ids.contains($0.id) }) else { return }
        change(ids.count == 1 ? "Delete Task" : "Delete Tasks") {
            tasks.filter { ids.contains($0.id) }.forEach { log(.deleted, $0) }
            tasks.removeAll { ids.contains($0.id) }
        }
    }

    /// Moves every finished task on the list to the archive (Archive Done, ⇧⌘⌫).
    func archiveDone() {
        let ids = Set(tasks.filter { $0.isDone && !$0.isArchived }.map(\.id))
        archive(ids, actionName: "Archive Done")
    }

    // MARK: Archive

    /// Takes tasks off the list and puts them in the archive, unchanged. Not logged in Activity.
    func archive(_ ids: Set<UUID>, actionName: String? = nil, now: Date = Date()) {
        let indices = tasks.indices.filter { ids.contains(tasks[$0].id) && !tasks[$0].isArchived }
        guard !indices.isEmpty else { return }
        change(actionName ?? (indices.count == 1 ? "Archive Task" : "Archive Tasks")) {
            for i in indices {
                tasks[i].archivedAt = now
                tasks[i].snoozedUntil = nil
            }
        }
    }

    /// Archives tasks until a day, when `wakeSnoozed` brings them back onto the list by itself. A deadline
    /// before that day moves to it, so the task doesn't come back already overdue.
    func snooze(_ ids: Set<UUID>, until day: Date, now: Date = Date(), calendar: Calendar = .current) {
        let until = calendar.startOfDay(for: day)
        let indices = tasks.indices.filter { ids.contains(tasks[$0].id) && !tasks[$0].isDone }
        guard !indices.isEmpty, until > calendar.startOfDay(for: now) else { return }
        change(indices.count == 1 ? "Snooze Task" : "Snooze Tasks") {
            for i in indices {
                tasks[i].archivedAt = tasks[i].archivedAt ?? now
                tasks[i].snoozedUntil = until
                // It comes back due that day at the earliest, never already overdue.
                if let deadline = tasks[i].deadline, deadline < until { tasks[i].deadline = until }
            }
        }
    }

    /// Brings back snoozed tasks whose day has come. Not an undo step (you didn't do it) and not
    /// logged in Activity. Returns how many came back.
    @discardableResult
    func wakeSnoozed(now: Date = Date(), calendar: Calendar = .current) -> Int {
        let today = calendar.startOfDay(for: now)
        let indices = tasks.indices.filter { tasks[$0].isArchived && (tasks[$0].snoozedUntil.map { $0 <= today } ?? false) }
        guard !indices.isEmpty else { return 0 }
        for i in indices {
            tasks[i].archivedAt = nil
            tasks[i].snoozedUntil = nil
            tasks[i].touchedAt = now
        }
        save()
        return indices.count
    }

    /// Deletes every task, tag and history entry (Settings ▸ Your Data). ⌘Z in the main window brings them back.
    func deleteAll() {
        guard !tasks.isEmpty || !events.isEmpty || !tags.isEmpty else { return }
        change("Delete All Data") {
            tasks = []
            events = []
            tags = []
            categories = [:]
        }
    }

    /// Brings archived tasks back onto the list, open, as if just touched (so they don't count as
    /// untouched straight away). A finished task comes back unticked, logged as Unticked.
    func restore(_ ids: Set<UUID>, now: Date = Date()) {
        let indices = tasks.indices.filter { ids.contains(tasks[$0].id) && tasks[$0].isArchived }
        guard !indices.isEmpty else { return }
        change(indices.count == 1 ? "Restore Task" : "Restore Tasks") {
            for i in indices {
                tasks[i].archivedAt = nil
                tasks[i].snoozedUntil = nil
                tasks[i].touchedAt = now
                if tasks[i].isDone {
                    tasks[i].isDone = false
                    log(.uncompleted, tasks[i])
                }
            }
        }
    }

    // MARK: Tags

    /// Adds a tag to the known list, or finds an existing one with the same name ignoring case.
    /// Returns the tag's name as stored, or nil if the name is blank.
    @discardableResult
    func addTag(_ name: String) -> String? {
        var result: String?
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if tags.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) || trimmed.isEmpty {
            return ensureTag(trimmed)
        }
        change("Add Tag") { result = ensureTag(trimmed) }
        return result
    }

    /// Renames a tag everywhere. Refuses a blank name or one another tag uses.
    @discardableResult
    func renameTag(_ old: String, to new: String) -> Bool {
        let trimmed = new.trimmingCharacters(in: .whitespaces)
        guard let i = tags.firstIndex(of: old), !trimmed.isEmpty, trimmed != old,
              !tags.contains(where: { $0 != old && $0.caseInsensitiveCompare(trimmed) == .orderedSame })
        else { return false }
        change("Rename Tag") {
            tags[i] = trimmed
            for j in tasks.indices {
                tasks[j].tags = tasks[j].tags.map { $0 == old ? trimmed : $0 }
            }
            // History follows the rename, so Activity's balance still counts it under the same category.
            for j in events.indices {
                events[j].tags = events[j].tags.map { $0 == old ? trimmed : $0 }
            }
            if let color = categories.removeValue(forKey: old) { categories[trimmed] = color }
        }
        return true
    }

    /// Deletes a tag and removes it from every task.
    func deleteTag(_ name: String) {
        change("Delete Tag") {
            tags.removeAll { $0 == name }
            categories[name] = nil
            for j in tasks.indices { tasks[j].tags.removeAll { $0 == name } }
        }
    }

    func moveTag(from source: IndexSet, to destination: Int) {
        change("Move Tag") { tags.move(fromOffsets: source, toOffset: destination) }
    }

    /// Adds the tag to the task if it doesn't have it, otherwise removes it. Creates unknown tags.
    func toggleTag(_ name: String, for id: UUID) {
        guard let i = tasks.firstIndex(where: { $0.id == id }),
              !name.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        change("Change Tags") {
            guard let tag = ensureTag(name) else { return }
            tasks[i].touchedAt = Date()
            if tasks[i].tags.contains(tag) {
                tasks[i].tags.removeAll { $0 == tag }
            } else if categories[tag] != nil {
                tasks[i].tags = [tag] + tasks[i].tags.filter { categories[$0] == nil }
            } else {
                tasks[i].tags.append(tag)
            }
        }
    }

    // MARK: Categories

    /// Puts tasks in a category, replacing the one they had, or takes them out of any (nil).
    func setCategory(_ name: String?, for ids: Set<UUID>) {
        guard name.map({ categories[$0] != nil }) ?? true else { return }
        let indices = tasks.indices.filter { ids.contains(tasks[$0].id) && category(of: tasks[$0]) != name }
        guard !indices.isEmpty else { return }
        change(name == nil ? "Remove Category" : "Set Category") {
            for i in indices {
                tasks[i].tags = (name.map { [$0] } ?? []) + tasks[i].tags.filter { categories[$0] == nil }
                tasks[i].touchedAt = Date()
            }
        }
    }

    /// Makes a tag a category with this colour, changes its colour, or (nil) makes it a plain tag again.
    /// Tasks keep their tags either way; a task that ends up with two categories keeps both until one is changed.
    func setCategoryColor(_ color: CategoryColor?, for tag: String) {
        guard tags.contains(tag), categories[tag] != color else { return }
        let actionName = color == nil ? "Make Plain Tag" : (categories[tag] == nil ? "Make Category" : "Change Colour")
        change(actionName) { categories[tag] = color }
    }

    /// Typed or imported tags with at most one category: the first one, moved to the front. Later
    /// categories are dropped (a task belongs to one area); plain tags keep their order.
    private func withOneCategory(_ names: [String]) -> [String] {
        let plain = names.filter { categories[$0] == nil }
        guard let first = names.first(where: { categories[$0] != nil }) else { return plain }
        return [first] + plain
    }

    // MARK: History

    /// Replaces a logged action with an edited copy (same id). Doesn't touch any task.
    func updateEvent(_ event: ActivityEvent) {
        guard let i = events.firstIndex(where: { $0.id == event.id }), events[i] != event else { return }
        change("Edit History") {
            var edited = event
            edited.taskTitle = Self.flatten(event.taskTitle)
            edited.tags = event.tags.compactMap(ensureTag).uniqued()
            events[i] = edited
            events.sort { $0.date < $1.date }
        }
    }

    /// Deletes logged actions. Doesn't touch any task.
    func deleteEvents(_ ids: Set<UUID>) {
        guard events.contains(where: { ids.contains($0.id) }) else { return }
        change("Delete History") { events.removeAll { ids.contains($0.id) } }
    }

    /// Deletes the whole activity log. Doesn't touch any task.
    func clearHistory() {
        guard !events.isEmpty else { return }
        change("Clear History") { events.removeAll() }
    }

    // MARK: Export and import

    /// Everything in the store, for File ▸ Export….
    func backup(exportedAt: Date = Date()) -> Backup {
        Backup(exportedAt: exportedAt, tags: tags, tasks: tasks, activity: events, categories: categories)
    }

    /// Brings in an exported file as one undo step. Replace swaps everything for the file's contents.
    /// Merge keeps everything here and skips any task or history entry whose ID is already here; the
    /// rest is added (tasks after the current ones, history in date order, new tags after the current ones).
    @discardableResult
    func importBackup(_ backup: Backup, mode: ImportMode) -> ImportSummary {
        var summary = ImportSummary()
        change("Import") {
            let keptColors = categories
            if mode == .replace {
                tasks = []
                tags = []
                categories = [:]
                events = backup.activity
                summary.eventsAdded = events.count
            } else {
                let eventIDs = Set(events.map(\.id))
                let newEvents = backup.activity.filter { !eventIDs.contains($0.id) }
                events = (events + newEvents).sorted { $0.date < $1.date }
                summary.eventsAdded = newEvents.count
            }
            backup.tags.forEach { _ = ensureTag($0) }
            // A file from before categories has none: keep this Mac's colours for the tags it brings.
            for (name, color) in backup.categories ?? keptColors {
                if let tag = tags.first(where: { $0.caseInsensitiveCompare(name) == .orderedSame }), categories[tag] == nil {
                    categories[tag] = color
                }
            }
            let taskIDs = Set(tasks.map(\.id))
            for var task in backup.tasks {
                guard !taskIDs.contains(task.id) else {
                    summary.tasksSkipped += 1
                    continue
                }
                task.tags = task.tags.compactMap(ensureTag).uniqued()
                tasks.append(task)
                summary.tasksAdded += 1
            }
        }
        return summary
    }

    // MARK: Parsing

    static func flatten(_ text: String) -> String {
        text.components(separatedBy: .newlines).joined(separator: " ").trimmingCharacters(in: .whitespaces)
    }

    /// Splits typed text into a title, a priority ("!"/"!!"/"!!!" words), tags ("#" followed by a letter)
    /// and a deadline ("@" followed by a day `parseDay` understands). Anything else, including an "@"
    /// word that isn't a day, stays in the title. If nothing but markers was typed, the text is the title.
    static func parse(_ text: String, now: Date = Date(), calendar: Calendar = .current)
        -> (title: String, priority: Priority, tags: [String], deadline: Date?, link: URL?, repeatRule: Repeat?) {
        var words: [Substring] = []
        var priority = Priority.none
        var tags: [String] = []
        var deadline: Date?
        var link: URL?
        var repeatRule: Repeat?
        for word in text.split(separator: " ") {
            if link == nil, let url = webAddress(String(word), requireMarker: true) {
                link = url
                continue
            }
            if (1...3).contains(word.count), word.allSatisfy({ $0 == "!" }) {
                priority = Priority(rawValue: word.count)!
            } else if word.first == "#", word.dropFirst().first?.isLetter == true {
                tags.append(String(word.dropFirst()))
            } else if word.first == "@", let rule = Repeat(rawValue: word.dropFirst().lowercased()) {
                repeatRule = rule
            } else if word.first == "@", let day = parseDay(String(word.dropFirst()), now: now, calendar: calendar) {
                deadline = day
            } else {
                words.append(word)
            }
        }
        if words.isEmpty { return (text, .none, [], nil, nil, nil) }
        return (words.joined(separator: " "), priority, tags, deadline, link, repeatRule)
    }

    /// A web address from text: "https://…", "http://…" or "www.…" (and, when `requireMarker` is false,
    /// a bare "example.com/page"). Returns nil for anything else, including email addresses.
    static func webAddress(_ raw: String, requireMarker: Bool) -> URL? {
        var text = raw.trimmingCharacters(in: .whitespaces)
        while let last = text.last, ".,;:!?)\"'".contains(last) { text.removeLast() }
        let lower = text.lowercased()
        let hasScheme = lower.hasPrefix("http://") || lower.hasPrefix("https://")
        if !hasScheme {
            guard lower.hasPrefix("www.") || !requireMarker, !text.contains("@") else { return nil }
            text = "https://" + text
        }
        guard let url = URL(string: text), let host = url.host(), host.contains("."),
              !host.hasPrefix("."), !host.hasSuffix(".") else { return nil }
        return url
    }

    /// Understands "today", "tomorrow"/"tmrw", weekday names ("fri", "friday": the next one, today
    /// included), "oct30"/"october30"/"30oct", "10/30" and "2026-10-30". A month and day without a
    /// year that has already passed means next year. Returns the start of that day, or nil.
    static func parseDay(_ raw: String, now: Date = Date(), calendar: Calendar = .current) -> Date? {
        let word = raw.lowercased().trimmingCharacters(in: .punctuationCharacters.subtracting(CharacterSet(charactersIn: "/-")))
        let today = calendar.startOfDay(for: now)
        switch word {
        case "today", "tod": return today
        case "tomorrow", "tmrw", "tom": return calendar.date(byAdding: .day, value: 1, to: today)
        default: break
        }
        // A word counts as a weekday or month only if it's that name or a 3+ letter start of it.
        func match(_ word: Substring, _ names: [String]) -> Int? {
            word.count >= 3 ? names.firstIndex { $0.hasPrefix(word) } : nil
        }
        let weekdays = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
        if let index = match(Substring(word), weekdays) {
            let ahead = (index + 1 - calendar.component(.weekday, from: today) + 7) % 7
            return calendar.date(byAdding: .day, value: ahead, to: today)
        }
        let currentYear = calendar.component(.year, from: today)
        func day(_ year: Int?, _ month: Int, _ dayOfMonth: Int) -> Date? {
            var parts = DateComponents(year: year ?? currentYear, month: month, day: dayOfMonth)
            guard let date = calendar.date(from: parts),
                  calendar.component(.day, from: date) == dayOfMonth else { return nil }   // rejects "feb30"
            if year == nil, date < today {
                parts.year = currentYear + 1
                return calendar.date(from: parts)
            }
            return date
        }
        let iso = word.split(separator: "-").compactMap { Int($0) }
        if iso.count == 3, word.split(separator: "-").count == 3 { return day(iso[0], iso[1], iso[2]) }
        let slash = word.split(separator: "/").compactMap { Int($0) }
        if slash.count == 2, word.split(separator: "/").count == 2 { return day(nil, slash[0], slash[1]) }
        let months = ["january", "february", "march", "april", "may", "june", "july", "august",
                      "september", "october", "november", "december"]
        let letters = word.prefix { $0.isLetter }, digits = word.drop { $0.isLetter }
        if let m = match(letters, months), let d = Int(digits) { return day(nil, m + 1, d) }
        let leadDigits = word.prefix { $0.isNumber }, trail = word.drop { $0.isNumber }
        if let m = match(trail, months), let d = Int(leadDigits) { return day(nil, m + 1, d) }
        return nil
    }

    /// "#deep-work" -> "Deep work".
    nonisolated static func tagName(fromTag tag: String) -> String {
        let spaced = tag.replacingOccurrences(of: "-", with: " ").replacingOccurrences(of: "_", with: " ")
        return spaced.prefix(1).uppercased() + spaced.dropFirst()
    }

    // MARK: Changes, undo and saving

    private struct Snapshot {
        var tasks: [TaskItem], events: [ActivityEvent], tags: [String], categories: [String: CategoryColor]
    }

    /// Runs a change, saves, and registers an undo step that restores the state from before it.
    private func change(_ actionName: String, _ body: () -> Void) {
        let before = Snapshot(tasks: tasks, events: events, tags: tags, categories: categories)
        body()
        registerUndo(restoring: before, actionName: actionName)
        save()
    }

    /// Restores a snapshot, registering the opposite step so undo and redo alternate.
    private func registerUndo(restoring snapshot: Snapshot, actionName: String) {
        guard let undoManager else { return }
        undoManager.registerUndo(withTarget: self) { store in
            MainActor.assumeIsolated {
                let current = Snapshot(tasks: store.tasks, events: store.events, tags: store.tags,
                                       categories: store.categories)
                store.tasks = snapshot.tasks
                store.events = snapshot.events
                store.tags = snapshot.tags
                store.categories = snapshot.categories
                store.registerUndo(restoring: current, actionName: actionName)
                store.save()
            }
        }
        undoManager.setActionName(actionName)
    }

    /// The stored name for a tag, adding it to the known list if it's new. Call inside `change`.
    private func ensureTag(_ name: String) -> String? {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        if let existing = tags.first(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            return existing
        }
        tags.append(trimmed)
        return trimmed
    }

    private func log(_ kind: ActivityEvent.Kind, _ task: TaskItem, detail: String? = nil) {
        events.append(ActivityEvent(kind: kind, taskTitle: task.title, detail: detail, tags: task.tags))
    }

    private func load() {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        tasks = read([TaskItem].self, from: fileURL, decoder) ?? []
        let savedTags = read([String].self, from: tagsURL, decoder)
        tags = savedTags ?? Self.starterTags
        let savedEvents = read([ActivityEvent].self, from: activityURL, decoder)
        if let savedEvents {
            events = savedEvents
        } else {
            // First launch with activity tracking: the only history we have is when tasks were added.
            events = tasks.sorted { $0.createdAt < $1.createdAt }
                .map { ActivityEvent(date: $0.createdAt, kind: .added, taskTitle: $0.title) }
        }
        let migrated = migrateSections(hasTagsFile: savedTags != nil, hasActivityFile: savedEvents != nil, decoder)
        // A tag used on a task but missing from the list (e.g. a hand-edited file) is added to it.
        for name in tasks.flatMap(\.tags) where !tags.contains(name) { tags.append(name) }
        let savedCategories = read([String: CategoryColor].self, from: categoriesURL, decoder)
        if let savedCategories {
            categories = savedCategories
            for name in categories.keys.sorted() where !tags.contains(name) { tags.append(name) }
        } else {
            seedCategories()
        }
        let addedCategories = addLaterCategories()
        if migrated || savedCategories == nil || addedCategories {
            save()
            FileSaver.flush()   // upgrades are on disk before anything else happens
        }
    }

    /// Which `Categories.addedLater` names this data folder has already been offered.
    private var offeredCategoriesKey: String { "offeredCategories:" + fileURL.deletingLastPathComponent().path }

    /// Gives existing data the starter categories added since it was set up (Purchases), once each:
    /// a plain tag of that name gets the colour, otherwise the tag is added after the other categories.
    /// Data with no categories at all (after Delete All) is left alone. Returns true if anything changed.
    private func addLaterCategories() -> Bool {
        var offered = Set(Self.defaults.stringArray(forKey: offeredCategoriesKey) ?? [])
        var changed = false
        for (name, color) in Categories.addedLater where !offered.contains(name) {
            offered.insert(name)
            guard !categories.isEmpty,
                  !categories.keys.contains(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) else { continue }
            let tag = tags.first { $0.caseInsensitiveCompare(name) == .orderedSame } ?? name
            tags.removeAll { $0 == tag }
            let position = tags.lastIndex { categories[$0] != nil }.map { $0 + 1 } ?? 0
            tags.insert(tag, at: position)
            categories[tag] = color
            changed = true
        }
        Self.defaults.set(offered.sorted(), forKey: offeredCategoriesKey)
        return changed
    }

    /// First launch with categories: adds the starter categories ahead of the other tags, folding the
    /// old starter tags in (Fitness becomes Health and Study becomes Learning, on tasks and in history,
    /// unless that name is already a tag). Not an undo step; saved straight away so it runs once.
    private func seedCategories() {
        for (old, new) in Categories.folds {
            guard let oldName = tags.first(where: { $0.caseInsensitiveCompare(old) == .orderedSame }),
                  !tags.contains(where: { $0.caseInsensitiveCompare(new) == .orderedSame }) else { continue }
            tags = tags.map { $0 == oldName ? new : $0 }
            for i in tasks.indices { tasks[i].tags = tasks[i].tags.map { $0 == oldName ? new : $0 } }
            for i in events.indices { events[i].tags = events[i].tags.map { $0 == oldName ? new : $0 } }
        }
        var seeded: [String] = []
        for (name, color) in Categories.starter {
            let existing = tags.first { $0.caseInsensitiveCompare(name) == .orderedSame } ?? name
            categories[existing] = color
            seeded.append(existing)
        }
        tags = seeded + tags.filter { !seeded.contains($0) }
    }

    /// The `"section"` key on tasks and logged actions saved by the sections version.
    private struct LegacySection: Decodable {
        var section: String?
    }

    /// One-time upgrade from the sections version, which saved an optional `"section"` on each task
    /// and logged action, and the section names, in order, in Sections.json. Each section becomes the
    /// tag of the same name (Sections.json's order becomes the tag order; task order is unchanged).
    /// Returns true if anything was migrated; the caller then saves, so the files are in the tags
    /// format from then on. Sections.json is renamed to Sections.migrated.json rather than deleted.
    private func migrateSections(hasTagsFile: Bool, hasActivityFile: Bool, _ decoder: JSONDecoder) -> Bool {
        func sections(in url: URL) -> [String?] {
            guard let data = try? Data(contentsOf: url),
                  let items = try? decoder.decode([LegacySection].self, from: data) else { return [] }
            return items.map { item in
                item.section.map { $0.trimmingCharacters(in: .whitespaces) }.flatMap { $0.isEmpty ? nil : $0 }
            }
        }
        let hasSectionsFile = FileManager.default.fileExists(atPath: legacySectionsURL.path)
        let names = hasTagsFile ? nil : read([String].self, from: legacySectionsURL, decoder)
        let taskSections = sections(in: fileURL)
        let eventSections = hasActivityFile ? sections(in: activityURL) : []
        guard hasSectionsFile || (taskSections + eventSections).contains(where: { $0 != nil }) else { return false }

        if let names {
            tags = []
            names.forEach { _ = ensureTag($0) }
        }
        for (i, section) in zip(tasks.indices, taskSections) {
            if let section, let tag = ensureTag(section), !tasks[i].tags.contains(tag) { tasks[i].tags.append(tag) }
        }
        // A logged action keeps its section even if that section was deleted later, without adding it to the list.
        for (i, section) in zip(events.indices, eventSections) {
            guard let section else { continue }
            let tag = tags.first { $0.caseInsensitiveCompare(section) == .orderedSame } ?? section
            if !events[i].tags.contains(tag) { events[i].tags.append(tag) }
        }
        if FileManager.default.fileExists(atPath: legacySectionsURL.path) {
            // If an earlier Sections.migrated.json is in the way, add the date so neither is lost
            // and Sections.json still moves (otherwise every launch would migrate again).
            var backup = legacySectionsURL.deletingPathExtension().appendingPathExtension("migrated.json")
            if FileManager.default.fileExists(atPath: backup.path) {
                let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
                backup = legacySectionsURL.deletingPathExtension().appendingPathExtension("migrated-\(stamp).json")
            }
            try? FileManager.default.moveItem(at: legacySectionsURL, to: backup)
        }
        // The sections version remembered which sections were collapsed; nothing reads it now.
        UserDefaults.standard.removeObject(forKey: "collapsedSections")
        return true
    }

    /// Reads a JSON file. A file that exists but can't be read is renamed to
    /// "<name>.unreadable-<date>.json" so the next save can't overwrite it.
    private func read<T: Decodable>(_ type: T.Type, from url: URL, _ decoder: JSONDecoder) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        if let value = try? decoder.decode(type, from: data) { return value }
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let backup = url.deletingPathExtension().appendingPathExtension("unreadable-\(stamp).json")
        try? FileManager.default.moveItem(at: url, to: backup)
        NSLog("Super Simple Todo: \(url.lastPathComponent) couldn't be read; kept it as \(backup.lastPathComponent)")
        return nil
    }

    /// Saves in the background (`FileSaver`): the change is already showing, and the disk catches up.
    private func save() {
        let tasks = tasks, events = events, tags = tags, categories = categories
        let fileURL = fileURL, activityURL = activityURL, tagsURL = tagsURL, categoriesURL = categoriesURL
        saver.save({
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            try encoder.encode(tasks).write(to: fileURL, options: .atomic)
            try encoder.encode(events).write(to: activityURL, options: .atomic)
            try encoder.encode(tags).write(to: tagsURL, options: .atomic)
            try encoder.encode(categories).write(to: categoriesURL, options: .atomic)
        }, done: { [weak self] error in
            if let error { NSLog("Super Simple Todo: could not save tasks: \(error)") }
            let problem = error?.localizedDescription
            Task { @MainActor in
                if let self, self.saveProblem != problem { self.saveProblem = problem }
            }
        })
    }

    /// Saves again after a failure (the alert's Try Again).
    func retrySave() { save() }

    /// Waits for pending writes (before quitting; tests that read the files).
    func flush() { FileSaver.flush() }

    // MARK: Daily backups

    /// Where the daily copies go: a Backups folder beside the data.
    var backupFolder: URL { DailyBackup.folder(for: fileURL) }

    /// Where the desktop widget's snapshot and ticks live, beside the tasks.
    var widgetFolder: URL { fileURL.deletingLastPathComponent().appendingPathComponent("Widget", isDirectory: true) }

    /// Writes today's backup if there isn't one yet (checked once a day). An empty store isn't backed
    /// up, so after Delete All nothing pushes good copies out.
    func backUpIfNeeded(now: Date = Date()) {
        let day = TaskItem.dayFormatter.string(from: now)
        guard backupCheckedDay != day else { return }
        backupCheckedDay = day
        guard !tasks.isEmpty || !events.isEmpty else { return }
        let backup = backup(exportedAt: now), folder = backupFolder
        FileSaver.queue.async {
            do { try DailyBackup.write(backup, day: day, to: folder) } catch {
                NSLog("Super Simple Todo: could not write the daily backup: \(error)")
            }
        }
    }

    /// Deletes every daily backup (Delete All Data). Can't be undone.
    func deleteBackups() {
        let folder = backupFolder
        FileSaver.queue.async { try? FileManager.default.removeItem(at: folder) }
    }
}

extension Array where Element: Hashable {
    /// The elements in order, without repeats.
    func uniqued() -> [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}

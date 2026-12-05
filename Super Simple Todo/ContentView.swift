import SwiftUI

extension Notification.Name {
    static let newTask = Notification.Name("SuperSimpleTodo.newTask")
    static let showTab = Notification.Name("SuperSimpleTodo.showTab")
    static let findTasks = Notification.Name("SuperSimpleTodo.findTasks")
    static let planDay = Notification.Name("SuperSimpleTodo.planDay")
    /// Shows the Tasks tab filtered to one category (object: its name). Sent from Activity's balance bar.
    static let showCategory = Notification.Name("SuperSimpleTodo.showCategory")
    /// Opens the one-at-a-time review of untouched tasks (Tasks ▸ Review Untouched Tasks…).
    static let reviewUntouched = Notification.Name("SuperSimpleTodo.reviewUntouched")
}

struct ContentView: View {
    @EnvironmentObject private var store: TaskStore
    @Environment(\.undoManager) private var undoManager
    // For screenshots: `--args -StartTab activity` opens on the Activity tab.
    @State private var tab = UserDefaults.standard.string(forKey: "StartTab") ?? "tasks"

    var body: some View {
        TabView(selection: $tab) {
            TasksView(isActive: tab == "tasks").tabItem { Text("Tasks") }.tag("tasks")
            CalendarView().tabItem { Text("Calendar") }.tag("calendar")
            ActivityView().tabItem { Text("Activity") }.tag("activity")
        }
        .frame(minWidth: 340, minHeight: 360)
        .tint(Theme.accent)
        .environment(\.categoryColors, store.categories)
        .openingAnimation()
        .onAppear { store.undoManager = undoManager }
        .onChange(of: undoManager) { store.undoManager = undoManager }
        .onReceive(NotificationCenter.default.publisher(for: .showTab)) { note in
            if let name = note.object as? String { tab = name }
        }
        .onReceive(NotificationCenter.default.publisher(for: .newTask)) { _ in tab = "tasks" }
        .onReceive(NotificationCenter.default.publisher(for: .showCategory)) { _ in tab = "tasks" }
        .onReceive(NotificationCenter.default.publisher(for: .reviewUntouched)) { _ in tab = "tasks" }
    }
}

struct TasksView: View {
    /// False while another tab is showing, so menu shortcuts don't change tasks you can't see.
    var isActive = true
    @EnvironmentObject private var store: TaskStore
    @AppStorage("hideDoneTasks") private var hideDoneTasks = false
    @State private var newTitle = ""
    @FocusState private var inputFocused: Bool
    @FocusState private var listFocused: Bool
    @State private var selection = Set<UUID>()
    @State private var tagFilter = TagFilter()
    /// The task being renamed in place, and its text.
    @State private var editingID: UUID?
    @State private var editText = ""
    @FocusState private var editFocused: Bool
    /// The task the "New Tag…" prompt is adding a tag to.
    @State private var tagTarget: TaskItem?
    @State private var newTagName = ""
    /// The task the "Pick a Date…" sheet is setting a deadline for.
    @State private var deadlineTarget: TaskItem?
    /// The task the "Add Link…" prompt is for, and the typed address.
    @State private var linkTarget: TaskItem?
    @State private var linkText = ""
    @Environment(\.openURL) private var openURL
    /// True while the Tasks tab shows the archive instead of the list.
    @State private var showingArchive = false
    @State private var archiveQuery = ""
    @State private var archiveSelection = Set<UUID>()
    @FocusState private var searchFocused: Bool
    @FocusState private var archiveListFocused: Bool
    /// The untouched tasks showing when you chose Not Now; the nudge returns once another one appears.
    /// The day the morning brief was closed ("yyyy-MM-dd"); it stays closed for the rest of that day.
    @AppStorage(Prefs.briefClosedDay) private var briefClosedDay = ""
    /// True while the list shows only what needs you today ("Show just these").
    @State private var focusNeedsYou = false
    /// The ⌘F search over the list, and whether its field is showing.
    @State private var searching = false
    @State private var searchText = ""
    @FocusState private var listSearchFocused: Bool
    /// The task whose note is being edited, and the text.
    @State private var noteTarget: TaskItem?
    @State private var noteText = ""
    /// The task the "Snooze ▸ Pick a Date…" sheet is for.
    @State private var snoozeTarget: TaskItem?
    /// The untouched-task review while it's open.
    @State private var review: ReviewSession?

    private var needsYou: [TaskItem] { Brief.needsYou(store.tasks) }

    private var visibleTasks: [TaskItem] {
        var list = tagFilter.apply(to: store.sortedTasks, hideDone: hideDoneTasks)
        if focusNeedsYou {
            let ids = Set(needsYou.map(\.id))
            list = list.filter { ids.contains($0.id) }
        }
        let q = ArchiveSearch.words(searchText)
        if !q.isEmpty { list = list.filter { ArchiveSearch.matches(q, $0, includeNotes: true) } }
        return list
    }

    /// Clears the narrowest thing narrowing the list (search, then focus, then tag). False if none was on.
    private func clearOneFilter() -> Bool {
        if searching || !searchText.isEmpty {
            searchText = ""
            withAnimation(motion) { searching = false }
        } else if focusNeedsYou {
            withAnimation(motion) { focusNeedsYou = false }
        } else if tagFilter.isActive {
            tagFilter.clear()
        } else {
            return false
        }
        return true
    }

    private var archiveResults: [TaskItem] {
        ArchiveSearch.filter(store.tasks, query: archiveQuery)
    }

    /// Open tasks untouched for `StaleTasks.days` days that the brief doesn't already list as urgent.
    private func untouched(besides urgent: [TaskItem]) -> [TaskItem] {
        let ids = Set(urgent.map(\.id))
        return StaleTasks.find(in: store.tasks).filter { !ids.contains($0.id) }
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Shown briefly after the last open task is ticked.
    @State private var celebrating = false

    private var motion: Animation? { reduceMotion ? nil : .easeInOut(duration: 0.2) }

    var body: some View {
        content
            // Activity's balance bar: show the list filtered to that category.
            .onReceive(NotificationCenter.default.publisher(for: .showCategory)) { note in
                guard let name = note.object as? String else { return }
                showingArchive = false
                searchText = ""
                tagFilter.show(name)
            }
            .onReceive(NotificationCenter.default.publisher(for: .reviewUntouched)) { _ in startReview() }
            .sheet(isPresented: Binding(get: { review != nil }, set: { if !$0 { review = nil } })) {
                if let review {
                    ReviewSheet(session: review)
                        .environmentObject(store)
                        .environment(\.categoryColors, store.categories)
                }
            }
    }

    /// Opens the review on every overdue and untouched task.
    private func startReview() {
        let session = ReviewSession(tasks: store.tasks)
        guard session.count > 0 else { return NSSound.beep() }
        showingArchive = false
        review = session
    }

    /// The screen, then its prompts and sheets, then its menu commands: three short chains, because one
    /// long chain took the compiler over a minute to type-check.
    private var screen: some View {
        VStack(alignment: .leading, spacing: 0) {
            if showingArchive {
                archiveScreen
            } else {
                listScreen
            }
            footer
        }
        .background(Theme.background)
        .overlay(alignment: .bottom) {
            if celebrating {
                Label("All done — nice work!", systemImage: "party.popper")
                    .font(.callout.weight(.medium))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Theme.card, in: Capsule())
                    .overlay(Capsule().stroke(Theme.cardStroke))
                    .shadow(color: .black.opacity(0.08), radius: 8, y: 2)
                    .padding(.bottom, 48)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .onChange(of: store.doneCount) { old, new in
            // Celebrate only the moment the last open task gets ticked.
            guard new > old, new == store.activeTasks.count, new > 0 else { return }
            withAnimation(reduceMotion ? nil : .spring(duration: 0.4)) { celebrating = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.4)) { celebrating = false }
            }
        }
    }

    private var withDialogs: some View {
        screen
        .alert(linkTarget?.link == nil ? "Add Link" : "Edit Link",
               isPresented: Binding(get: { linkTarget != nil }, set: { if !$0 { linkTarget = nil } })) {
            TextField("https://…", text: $linkText)
            Button("Save") {
                if let task = linkTarget, !store.setLink(linkText, for: task.id) { NSSound.beep() }
                linkText = ""
            }
            Button("Cancel", role: .cancel) { linkText = "" }
        } message: {
            Text("A page that helps with \u{201C}\(linkTarget?.title ?? "")\u{201D}. It shows under the task as its next step.")
        }
        .sheet(item: $deadlineTarget) { task in
            DeadlinePicker(task: task) { store.setDeadline($0, for: task.id) }
        }
        .sheet(item: $snoozeTarget) { task in
            DeadlinePicker(task: task, purpose: .snooze) { day in
                if let day { snooze([task.id], until: day) }
            }
        }
        .sheet(item: $noteTarget) { task in
            NoteEditor(title: task.title, text: $noteText) { store.setNotes(noteText, for: task.id) }
        }
    }

    private var content: some View {
        withDialogs
        .onReceive(NotificationCenter.default.publisher(for: .findTasks)) { _ in
            guard isActive, !showingArchive else { return }
            withAnimation(motion) { searching = true }
            DispatchQueue.main.async { listSearchFocused = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: .planDay)) { _ in
            openURL(NextStep.planURL(for: store.tasks))
        }
        .onAppear { inputFocused = true }
        .onReceive(NotificationCenter.default.publisher(for: .newTask)) { _ in
            showingArchive = false
            inputFocused = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .setPriority)) { note in
            guard isActive, !showingArchive, let priority = note.object as? Priority else { return }
            guard !selection.isEmpty else { return NSSound.beep() }
            store.setPriority(priority, for: selection)
        }
        .onReceive(NotificationCenter.default.publisher(for: .archiveSelection)) { _ in
            guard isActive else { return }
            if showingArchive {
                guard !archiveSelection.isEmpty else { return NSSound.beep() }
                restore(archiveSelection)
            } else {
                guard !selection.isEmpty else { return NSSound.beep() }
                archive(selection)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .toggleArchive)) { _ in
            setArchiveShowing(!isActive || !showingArchive)
        }
        .onChange(of: visibleTasks.map(\.id)) { old, new in
            selection = ListNavigation.reconcile(selection, old: old, new: new)
        }
        .onChange(of: archiveResults.map(\.id)) { old, new in
            archiveSelection = ListNavigation.reconcile(archiveSelection, old: old, new: new)
            // The list disappears with its last result; keep the keyboard working from the search field.
            if showingArchive, new.isEmpty, !searchFocused { searchFocused = true }
        }
        .onChange(of: store.tags) { tagFilter.keepOnly(knownTags: store.tags) }
        .alert("New Tag", isPresented: Binding(get: { tagTarget != nil }, set: { if !$0 { tagTarget = nil } })) {
            TextField("Name", text: $newTagName)
            Button("Add") {
                if let task = tagTarget { store.toggleTag(newTagName, for: task.id) }
                newTagName = ""
            }
            Button("Cancel", role: .cancel) { newTagName = "" }
        } message: {
            Text("Adds a tag to \u{201C}\(tagTarget?.title ?? "")\u{201D}.")
        }
    }

    // MARK: The list

    @ViewBuilder
    private var listScreen: some View {
        EditorialHeader(done: store.doneCount, total: store.activeTasks.count, onSearch: {
            NotificationCenter.default.post(name: .findTasks, object: nil)
        })
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 8)

        let urgent = needsYou
        let stale = untouched(besides: urgent)
        if !urgent.isEmpty || !stale.isEmpty, briefClosedDay != Brief.dayKey() || focusNeedsYou {
            MorningBrief(tasks: urgent, untouched: stale, canReview: !ReviewSession.candidates(in: store.tasks).isEmpty,
                         focused: focusNeedsYou, onFocus: {
                withAnimation(motion) { focusNeedsYou.toggle() }
            }, onReview: startReview, onPlan: {
                openURL(NextStep.planURL(for: store.tasks))
            }, onClose: {
                withAnimation(motion) {
                    briefClosedDay = Brief.dayKey()
                    focusNeedsYou = false
                }
            })
            .padding(.horizontal, 20)
            .padding(.bottom, 10)
            .transition(.opacity.combined(with: .move(edge: .top)))
        }

        if searching {
            SearchField(text: $searchText, focused: $listSearchFocused, prompt: "Search tasks, tags and notes",
                        onDown: { move(.down) }, onEscape: { _ = clearOneFilter(); inputFocused = true })
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
                .transition(.opacity.combined(with: .move(edge: .top)))
        }

        AddTaskField(text: $newTitle, focused: $inputFocused, tags: store.tags, tasks: store.activeTasks,
                     archived: store.archivedTasks, onSubmit: {
            store.add(newTitle)
            newTitle = ""
        }, onMoveDown: { move(.down) }, onEscape: { _ = clearOneFilter() }, onRestore: { task in
            restore([task.id])
            newTitle = ""
        })
        .padding(.horizontal, 20)
        .padding(.bottom, 6)
        .zIndex(1)   // the suggestions float over the list below

        if let tag = tagFilter.tag {
            HStack(spacing: 6) {
                Text("Showing")
                FilterToken(tag: tag) { tagFilter.clear() }
                Spacer()
            }
            .font(.callout)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 18)
            .padding(.bottom, 4)
        }

        if visibleTasks.isEmpty {
            emptyState
        } else {
            list
        }
    }

    private var footer: some View {
        HStack {
            Button {
                setArchiveShowing(!showingArchive)
            } label: {
                if showingArchive {
                    Label("Back to Tasks", systemImage: "chevron.left")
                } else {
                    Label("Archived \(store.archivedTasks.count)", systemImage: "archivebox")
                }
            }
            .buttonStyle(.borderless)
            .help(showingArchive ? "Back to your list (⇧⌘A or Esc)" : "Tasks you've parked or finished, ready to bring back (⇧⌘A)")
            Spacer()
            if let problem = store.saveProblem {
                Button { store.retrySave() } label: {
                    Label("Not saved", systemImage: "exclamationmark.triangle")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(Theme.terracotta)
                .help("Your latest changes aren't on disk yet: \(problem) Click to try again.")
            }
            if !showingArchive {
                Button {
                    withAnimation(motion) { store.archiveDone() }
                } label: {
                    Label("Archive Done", systemImage: "checkmark.rectangle.stack")
                }
                .buttonStyle(.borderless)
                .disabled(store.doneCount == 0)
                .help("Move finished tasks to the archive (⇧⌘⌫). Nothing is deleted.")
            }
            SettingsLink {
                Image(systemName: "gearshape")
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Settings")
            .help("Settings (⌘,)")
        }
        .font(.callout)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private func setArchiveShowing(_ show: Bool) {
        withAnimation(motion) { showingArchive = show }
        if show {
            archiveSelection = []
            DispatchQueue.main.async { searchFocused = true }
        } else {
            archiveQuery = ""
            DispatchQueue.main.async { inputFocused = true }
        }
    }

    private func archive(_ ids: Set<UUID>, actionName: String? = nil) {
        withAnimation(motion) { store.archive(ids, actionName: actionName) }
    }

    private func restore(_ ids: Set<UUID>) {
        withAnimation(motion) { store.restore(ids) }
    }

    // MARK: The archive

    @ViewBuilder
    private var archiveScreen: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Archive")
                .font(.system(.title, design: .serif))
            Text("Parked and finished tasks wait here. Restore one and it's back on your list, open.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 10)

        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Search the archive by words or tag", text: $archiveQuery)
                .textFieldStyle(.plain)
                .focused($searchFocused)
                .onKeyPress(.downArrow) {
                    moveInArchive(.down)
                    return .handled
                }
                .onKeyPress(.escape) {
                    if archiveQuery.isEmpty { setArchiveShowing(false) } else { archiveQuery = "" }
                    return .handled
                }
                .onSubmit {
                    // Return in the search field brings back the top result.
                    if let first = archiveResults.first { restore([first.id]) }
                }
            if !archiveQuery.isEmpty {
                Button { archiveQuery = "" } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.plain)
                    .foregroundStyle(.tertiary)
                    .accessibilityLabel("Clear search")
            }
        }
        .padding(.vertical, 7)
        .overlay(alignment: .bottom) {
            Rectangle().fill(searchFocused ? Theme.accent.opacity(0.7) : Theme.hairline).frame(height: 1)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 8)

        if archiveResults.isEmpty {
            if store.archivedTasks.isEmpty {
                EmptyState(symbol: "archivebox", title: "Nothing archived yet",
                           message: "Right-click a task \u{25B8} Archive (or \u{2303}\u{2318}A) to park it here until it's relevant.\nArchive Done moves finished tasks here too.")
            } else {
                EmptyState(symbol: "magnifyingglass", title: "No matches",
                           message: "Nothing archived starts with \u{201C}\(archiveQuery)\u{201D}. Try fewer letters or a tag name.")
            }
        } else {
            archiveList
        }
    }

    private var archiveList: some View {
        List(selection: $archiveSelection) {
            ForEach(archiveResults) { task in
                ArchiveRow(task: task, onRestore: { restore([task.id]) })
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
                    .listRowBackground(RowBackground(selected: archiveSelection.contains(task.id)))
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .focused($archiveListFocused)
        .contextMenu(forSelectionType: UUID.self) { ids in
            if !ids.isEmpty {
                Button(ids.count == 1 ? "Restore" : "Restore \(ids.count) Tasks") { restore(ids) }
                Divider()
                Button(ids.count == 1 ? "Delete for Good" : "Delete \(ids.count) Tasks for Good", role: .destructive) {
                    store.delete(ids)
                }
            }
        } primaryAction: { ids in
            restore(ids)
        }
        .onDeleteCommand { store.delete(archiveSelection) }
        .onKeyPress(.return) {
            guard !archiveSelection.isEmpty else { return .ignored }
            restore(archiveSelection)
            return .handled
        }
        .onKeyPress(.upArrow) {
            moveInArchive(.up)
            return .handled
        }
        .onKeyPress(.downArrow) {
            moveInArchive(.down)
            return .handled
        }
        .onKeyPress(.escape) {
            setArchiveShowing(false)
            return .handled
        }
    }

    /// ↑ / ↓ in the archive; ↑ from the top goes back to the search field.
    private func moveInArchive(_ direction: ListNavigation.Direction) {
        switch ListNavigation.move(direction, from: archiveSelection, in: archiveResults.map(\.id)) {
        case .select(let id):
            archiveSelection = [id]
            archiveListFocused = true
        case .addField:
            archiveSelection = []
            searchFocused = true
        case .none:
            break
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        if store.activeTasks.isEmpty {
            EmptyState(symbol: "leaf", title: "A fresh start",
                       message: store.archivedTasks.isEmpty
                           ? "Type a task above and press Return.\nTry \u{201C}Water the plants #daily !\u{201D}"
                           : "Type a task above and press Return.\nParked tasks wait in Archived, below.")
        } else if tagFilter.isActive {
            EmptyState(symbol: "tag", title: "Nothing here yet",
                       message: "No open tasks with this tag.")
        } else {
            EmptyState(symbol: "sun.max", title: "All clear",
                       message: "Everything's done. Enjoy the rest of your day.")
        }
    }

    /// Ticks with a gentle spring, so the row eases into the done area instead of jumping.
    private func toggle(_ ids: Set<UUID>) {
        withAnimation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0.2)) { store.toggle(ids) }
    }

    /// ↑ / ↓ from the list or the add field.
    private func move(_ direction: ListNavigation.Direction) {
        switch ListNavigation.move(direction, from: selection, in: visibleTasks.map(\.id)) {
        case .select(let id):
            selection = [id]
            listFocused = true
        case .addField:
            selection = []
            inputFocused = true
        case .none:
            break
        }
    }

    private var list: some View {
        List(selection: $selection) {
            ForEach(visibleTasks) { task in
                TaskRow(task: task,
                        isSelected: selection.contains(task.id),
                        onToggle: { toggle([task.id]) },
                        onRename: { beginEdit(task.id) },
                        onTagTap: { tag in tagFilter.toggle(tag) },
                        onArchive: { archive([task.id]) },
                        onEditNote: { beginNote(task) },
                        onMoveDeadline: { (day: Date?) in moveDeadline(task.id, to: day) },
                        onPickDeadline: { deadlineTarget = task },
                        editor: editingID == task.id ? AnyView(editor) : nil)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
                    .listRowBackground(RowBackground(selected: selection.contains(task.id)))
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .focused($listFocused)
        .contextMenu(forSelectionType: UUID.self) { ids in
            if ids.count == 1, let task = store.tasks.first(where: { $0.id == ids.first }) {
                menu(for: task)
            } else if !ids.isEmpty {
                Button("Tick or Untick \(ids.count) Tasks") { toggle(ids) }
                Button("Archive \(ids.count) Tasks") { archive(ids) }
                Menu("Snooze \(ids.count) Tasks") { snoozeMenu(ids) }
                Menu("Category for \(ids.count) Tasks") {
                    Button("None") { store.setCategory(nil, for: ids) }
                    Divider()
                    ForEach(store.categoryNames, id: \.self) { name in
                        Button(name) { store.setCategory(name, for: ids) }
                    }
                }
                Button("Delete \(ids.count) Tasks", role: .destructive) { store.delete(ids) }
            }
        } primaryAction: { ids in
            if ids.count == 1, let id = ids.first { beginEdit(id) }
        }
        .onDeleteCommand { store.delete(selection) }
        .onKeyPress(.space) {
            guard editingID == nil, !selection.isEmpty else { return .ignored }
            toggle(selection)
            return .handled
        }
        .onKeyPress(.return) {
            guard editingID == nil else { return .ignored }
            if selection.isEmpty {
                inputFocused = true
            } else if selection.count == 1, let id = selection.first {
                beginEdit(id)
            } else {
                return .ignored
            }
            return .handled
        }
        .onKeyPress(.upArrow) {
            guard editingID == nil else { return .ignored }
            move(.up)
            return .handled
        }
        .onKeyPress(.downArrow) {
            guard editingID == nil else { return .ignored }
            move(.down)
            return .handled
        }
        .onKeyPress(.escape) {
            guard editingID == nil, clearOneFilter() else { return .ignored }
            return .handled
        }
    }

    private var editor: some View {
        TextField("Title", text: $editText)
            .textFieldStyle(.plain)
            .focused($editFocused)
            .onSubmit { commitEdit(); listFocused = true }
            .onExitCommand { editingID = nil; listFocused = true }
            .onChange(of: editFocused) { if !editFocused { commitEdit() } }
    }

    private func beginEdit(_ id: UUID) {
        guard let task = store.tasks.first(where: { $0.id == id }) else { return }
        editText = task.title
        editingID = id
        DispatchQueue.main.async { editFocused = true }
    }

    private func moveDeadline(_ id: UUID, to day: Date?) {
        withAnimation(motion) { store.setDeadline(day, for: id) }
    }

    private func beginNote(_ task: TaskItem) {
        noteText = task.notes ?? ""
        noteTarget = task
    }

    private func snooze(_ ids: Set<UUID>, until day: Date) {
        withAnimation(motion) { store.snooze(ids, until: day) }
    }

    /// Tomorrow, next Monday, the 1st of next month, or a picked day.
    @ViewBuilder
    private func snoozeMenu(_ ids: Set<UUID>) -> some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let tomorrow = cal.date(byAdding: .day, value: 1, to: today)!
        let monday = ReviewSession.nextWeek(after: today, calendar: cal)
        let month = cal.date(from: cal.dateComponents([.year, .month], from: cal.date(byAdding: .month, value: 1, to: today)!))!
        Button("Tomorrow") { snooze(ids, until: tomorrow) }
        Button("Next Week (\(monday.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))))") { snooze(ids, until: monday) }
        Button("Next Month (\(month.formatted(.dateTime.day().month(.abbreviated))))") { snooze(ids, until: month) }
        if ids.count == 1, let task = store.tasks.first(where: { $0.id == ids.first }) {
            Button("Pick a Date…") { snoozeTarget = task }
        }
    }

    private func commitEdit() {
        guard let id = editingID else { return }
        editingID = nil
        store.rename(id, to: editText)
    }

    @ViewBuilder
    private func menu(for task: TaskItem) -> some View {
        Button("Rename") { beginEdit(task.id) }
        Button(task.link == nil ? "Add Link…" : "Edit Link…") {
            linkText = task.link?.absoluteString ?? ""
            linkTarget = task
        }
        if task.link != nil {
            Button("Remove Link") { store.setLink(nil, for: task.id) }
        }
        Button("Ask Claude How to Start") { openURL(NextStep.claudeURL(for: task)) }
        Divider()
        Picker("Priority", selection: Binding(
            get: { task.priority },
            set: { store.setPriority($0, for: task.id) }
        )) {
            ForEach(Priority.allCases.reversed()) { p in
                Text(p.name).tag(p)
            }
        }
        Menu("Deadline") {
            let today = Calendar.current.startOfDay(for: Date())
            Button("Today") { store.setDeadline(today, for: task.id) }
            Button("Tomorrow") { store.setDeadline(Calendar.current.date(byAdding: .day, value: 1, to: today), for: task.id) }
            Button("In a Week") { store.setDeadline(Calendar.current.date(byAdding: .day, value: 7, to: today), for: task.id) }
            Button("Pick a Date…") { deadlineTarget = task }
            if task.deadline != nil {
                Divider()
                Button("Remove Deadline") { store.setDeadline(nil, for: task.id) }
            }
        }
        Menu("Repeat") {
            Picker("Repeat", selection: Binding(
                get: { task.repeatRule },
                set: { store.setRepeat($0, for: task.id) }
            )) {
                Text("Never").tag(Repeat?.none)
                ForEach(Repeat.allCases) { rule in Text(rule.name).tag(Repeat?.some(rule)) }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        }
        Menu("Category") {
            Picker("Category", selection: Binding(
                get: { store.category(of: task) },
                set: { store.setCategory($0, for: [task.id]) }
            )) {
                Text("None").tag(String?.none)
                ForEach(store.categoryNames, id: \.self) { name in Text(name).tag(String?.some(name)) }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        }
        Menu("Tags") {
            ForEach(store.plainTags, id: \.self) { name in
                Toggle(name, isOn: Binding(
                    get: { task.tags.contains(name) },
                    set: { _ in store.toggleTag(name, for: task.id) }
                ))
            }
            Divider()
            Button("New Tag…") { tagTarget = task }
        }
        Button(task.notes == nil ? "Add Note…" : "Edit Note…") { beginNote(task) }
        Divider()
        if !task.isDone {
            Menu("Snooze") { snoozeMenu([task.id]) }
        }
        Button("Archive") { archive([task.id]) }
        Button("Delete", role: .destructive) { store.delete(task.id) }
    }
}

/// A task's tags as small labels, clickable when `onTap` is given: its category first, tinted in its
/// colour, then the other tags in grey.
struct TagChips: View {
    let tags: [String]
    var onTap: ((String) -> Void)?
    @Environment(\.categoryColors) private var colors

    private var ordered: [String] {
        tags.filter { colors[$0] != nil } + tags.filter { colors[$0] == nil }
    }

    var body: some View {
        HStack(spacing: 6) {
            ForEach(ordered, id: \.self) { tag in
                if let onTap {
                    Button { onTap(tag) } label: { chip(tag) }
                        .buttonStyle(.plain)
                        .help("Show only \(tag) tasks")
                } else {
                    chip(tag)
                }
            }
        }
        .accessibilityElement(children: onTap == nil ? .combine : .contain)
        .accessibilityLabel(TagChips.spokenText(tags, colors: colors))
    }

    @ViewBuilder
    private func chip(_ tag: String) -> some View {
        if let color = colors[tag]?.color {
            Text(tag)
                .font(.caption.weight(.medium))
                .foregroundStyle(color)
                .lineLimit(1)
                // A category is the one label that never shrinks; plain tags give way first.
                .fixedSize()
                .padding(.horizontal, 6)
                .padding(.vertical, 1)
                // The tint sits on a solid card-coloured capsule, so it reads the same on a selected
                // (blue) row as on the plain background.
                .background(color.opacity(0.16), in: Capsule())
                .background(Theme.card, in: Capsule())
        } else {
            Text(tag)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    /// "Category: Health. Tags: Fitness, Sam" (either part left out when empty).
    static func spokenText(_ tags: [String], colors: [String: CategoryColor]) -> String {
        let categories = tags.filter { colors[$0] != nil }, plain = tags.filter { colors[$0] == nil }
        var parts: [String] = []
        if !categories.isEmpty { parts.append("Category: \(categories.joined(separator: ", "))") }
        if !plain.isEmpty { parts.append("Tags: \(plain.joined(separator: ", "))") }
        return parts.joined(separator: ". ")
    }
}

/// The tag the list is filtered to, as a removable token.
struct FilterToken: View {
    let tag: String
    let onRemove: () -> Void
    @Environment(\.categoryColors) private var colors
    /// A category's own colour, otherwise the accent.
    private var tint: Color { colors[tag]?.color ?? Theme.accent }

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: colors[tag] == nil ? "tag.fill" : "circle.fill").imageScale(.small)
            Text(tag).lineLimit(1)
            Button(action: onRemove) {
                Image(systemName: "xmark.circle.fill")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help("Show all tasks (Esc)")
            .accessibilityLabel("Remove \(tag) filter")
        }
        .font(.callout.weight(.medium))
        .foregroundStyle(tint)
        .padding(.leading, 8)
        .padding(.trailing, 4)
        .padding(.vertical, 2)
        .background(tint.opacity(0.12), in: Capsule())
        .overlay(Capsule().stroke(tint.opacity(0.35)))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Showing only \(tag) tasks")
        .accessibilityAction(named: "Show All Tasks", onRemove)
    }
}

struct TaskRow: View {
    let task: TaskItem
    var isSelected = false
    let onToggle: () -> Void
    var onRename: (() -> Void)?
    var onTagTap: ((String) -> Void)?
    var onArchive: (() -> Void)?
    var onEditNote: (() -> Void)?
    /// Moving an overdue deadline from its label (nil removes it), and opening the date picker.
    var onMoveDeadline: ((Date?) -> Void)?
    var onPickDeadline: (() -> Void)?
    /// Shown instead of the title while renaming.
    var editor: AnyView?
    /// True once the pointer has rested on the row briefly (so sweeping past doesn't flicker).
    @State private var hoverSettled = false
    @State private var hoverTask: Task<Void, Never>?
    /// Whether the note shows in full or as its first line.
    @State private var noteOpen = false
    @Environment(\.categoryColors) private var categoryColors

    private var showsClaude: Bool {
        !task.isDone && task.link == nil && editor == nil && (isSelected || hoverSettled)
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            PriorityBar(priority: task.isDone ? .none : task.priority)
                .frame(height: 16)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 3 }
            Button(action: onToggle) {
                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(task.isDone ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.secondary))
                    .imageScale(.large)
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.bounce, value: task.isDone)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(task.isDone ? "Mark not done" : "Mark done")
            .help(task.repeatRule == nil ? "Tick it off" : "Tick it off; it comes back \(task.repeatRule!.name.lowercased())")

            VStack(alignment: .leading, spacing: 3) {
                if let editor {
                    editor
                } else {
                    title
                }
                if let notes = task.notes, editor == nil {
                    Button { noteOpen.toggle() } label: {
                        Text(noteOpen ? notes : notes.components(separatedBy: .newlines).first ?? notes)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(noteOpen ? nil : 1)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .help(noteOpen ? "Fold the note (right-click \u{25B8} Edit Note\u{2026} to change it)" : "Show the whole note")
                    .contextMenu { if let onEditNote { Button("Edit Note…", action: onEditNote) } }
                }
                if let link = task.link {
                    Link(destination: link) {
                        Label(NextStep.linkLabel(link), systemImage: "arrow.up.right")
                    }
                    .help(link.absoluteString)
                    .nextStepStyle()
                } else if showsClaude {
                    Link(destination: NextStep.claudeURL(for: task)) {
                        Label("Ask Claude how to start", systemImage: "sparkle")
                    }
                    .help(NextStep.claudeAppInstalled ? "Opens a new chat about this task in the Claude app"
                                                      : "Opens a new Claude chat about this task in your browser")
                    .nextStepStyle()
                    .transition(.opacity)
                }
            }
            Spacer(minLength: 8)
            HStack(spacing: 8) {
                if !task.tags.isEmpty {
                    TagChips(tags: task.tags, onTap: onTagTap)
                }
                if let rule = task.repeatRule {
                    Image(systemName: "repeat")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .help("Repeats \(rule.name.lowercased())")
                        .accessibilityLabel("Repeats \(rule.name.lowercased())")
                }
                if let deadline = task.deadline {
                    DeadlineLabel(deadline: deadline, isDone: task.isDone, onMove: onMoveDeadline,
                                  onPick: onPickDeadline)
                }
            }
            // Labels and the date take their full width first; a long title wraps instead.
            .layoutPriority(1)
        }
        .padding(.vertical, 9)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.hairline).frame(height: 1) }
        // VoiceOver reads one row as "Title, Not done. High priority. Tags: …", with the
        // circle, rename, link and tag clicks as actions. While renaming, the field stays reachable.
        .accessibilityElement(children: editor == nil ? .ignore : .contain)
        .accessibilityLabel(task.title)
        .accessibilityValue(Self.accessibilityValue(for: task, categories: categoryColors))
        .accessibilityAction { onToggle() }
        .accessibilityAction(named: task.isDone ? "Mark Not Done" : "Mark Done") { onToggle() }
        .accessibilityActions {
            if let onRename { Button("Rename", action: onRename) }
            if let onEditNote { Button(task.notes == nil ? "Add Note" : "Edit Note", action: onEditNote) }
            if let onArchive { Button("Archive", action: onArchive) }
            if let onMoveDeadline, !task.isDone, let deadline = task.deadline,
               deadline < Calendar.current.startOfDay(for: Date()) {
                // The red Overdue label's menu, for VoiceOver (the row reads as one element).
                Button("Move Deadline to Today") { onMoveDeadline(Calendar.current.startOfDay(for: Date())) }
                Button("Move Deadline to Tomorrow") {
                    onMoveDeadline(Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Date())))
                }
                Button("Remove Deadline") { onMoveDeadline(nil) }
            }
            if let link = task.link {
                Button(NextStep.linkLabel(link)) { NSWorkspace.shared.open(link) }
            } else if !task.isDone {
                Button("Ask Claude How to Start") { NSWorkspace.shared.open(NextStep.claudeURL(for: task)) }
            }
            if let onTagTap {
                ForEach(task.tags, id: \.self) { tag in
                    Button("Show Only \(tag) Tasks") { onTagTap(tag) }
                }
            }
        }
        .animation(.easeOut(duration: 0.2), value: showsClaude)
        .animation(.easeOut(duration: 0.2), value: noteOpen)
        .onHover { inside in
            hoverTask?.cancel()
            if inside {
                hoverTask = Task {
                    try? await Task.sleep(for: .milliseconds(450))
                    if !Task.isCancelled { hoverSettled = true }
                }
            } else {
                hoverSettled = false
            }
        }
    }

    /// What VoiceOver says after the title: done state, priority, tags, deadline, repeat, note and next step.
    static func accessibilityValue(for task: TaskItem, categories: [String: CategoryColor] = [:],
                                   now: Date = Date(), calendar: Calendar = .current) -> String {
        var parts = [task.isDone ? "Done" : "Not done",
                     task.priority == .none ? "No priority" : "\(task.priority.name) priority"]
        if !task.tags.isEmpty { parts.append(TagChips.spokenText(task.tags, colors: categories)) }
        if let deadline = task.deadline {
            parts.append(DeadlineLabel.spokenText(for: deadline, isDone: task.isDone, now: now, calendar: calendar))
        }
        if let rule = task.repeatRule { parts.append("Repeats \(rule.name.lowercased())") }
        if let notes = task.notes { parts.append("Note: \(notes)") }
        if let link = task.link { parts.append("Next step: \(NextStep.linkLabel(link))") }
        return parts.joined(separator: ". ")
    }

    private var title: some View {
        Text(task.title)
            .strikethrough(task.isDone)
            .foregroundStyle(task.isDone ? .secondary : .primary)
    }
}

extension Priority {
    /// Colour only where it means something: terracotta for High, the accent blue for Medium,
    /// a pale blue for Low, and nothing for None.
    var color: Color {
        switch self {
        case .high: Theme.terracotta
        case .medium: Theme.accent
        case .low: Theme.accent.opacity(0.35)
        case .none: .secondary
        }
    }
}

/// A thin bar at a row's left edge showing its priority (empty for None), with a hover label.
struct PriorityBar: View {
    let priority: Priority

    var body: some View {
        RoundedRectangle(cornerRadius: 1.5)
            .fill(priority == .none ? Color.clear : priority.color)
            .frame(width: 3)
            .help(priority == .none ? "" : "\(priority.name) priority")
            .accessibilityHidden(true)
    }
}

/// A row's background: clear, or a soft accent wash when selected.
struct RowBackground: View {
    let selected: Bool

    var body: some View {
        Rectangle().fill(selected ? Theme.accent.opacity(0.10) : Color.clear)
    }
}

/// The list's heading: today's date in the serif, then "Good morning · 2 of 9 done", and a search button.
struct EditorialHeader: View {
    let done: Int
    let total: Int
    var onSearch: () -> Void = {}

    private var greeting: String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 5..<12: "Good morning"
        case 12..<17: "Good afternoon"
        case 17..<22: "Good evening"
        default: "Hello, night owl"
        }
    }

    private var progressLine: String {
        switch (done, total) {
        case (_, 0): "nothing on your list yet"
        case (0, _): "\(total) to go"
        case let (d, t) where d == t: "all \(t) done"
        case let (d, t): "\(d) of \(t) done"
        }
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Date().formatted(.dateTime.weekday(.wide).day().month(.wide)))
                    .font(.system(size: 24, weight: .regular, design: .serif))
                Text("\(greeting) · \(progressLine)")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button(action: onSearch) { Image(systemName: "magnifyingglass") }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .help("Search the list (⌘F)")
                .accessibilityLabel("Search")
        }
        .accessibilityElement(children: .contain)
    }
}

/// What needs you today: a quiet block with counts, the first few titles, "Show just these",
/// "Plan my day" and ×. Closing it hides it until tomorrow.
struct MorningBrief: View {
    /// Overdue, due today or High priority.
    let tasks: [TaskItem]
    /// Untouched for 30+ days and not already in `tasks`.
    let untouched: [TaskItem]
    /// Something is overdue or untouched, so Review has tasks to go through.
    let canReview: Bool
    let focused: Bool
    let onFocus: () -> Void
    let onReview: () -> Void
    let onPlan: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text("Needs you today").font(.system(.headline, design: .serif))
                Text(Brief.summary(tasks, untouched: untouched.count)).font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button(action: onClose) { Image(systemName: "xmark") }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.tertiary)
                    .help("Hide until tomorrow")
                    .accessibilityLabel("Hide the brief until tomorrow")
            }
            Text(StaleTasks.summary((tasks + untouched).map(\.title), shown: 3))
                .font(.callout)
                .lineLimit(2)
            HStack(spacing: 14) {
                if !tasks.isEmpty {
                    Button(focused ? "Show everything" : "Show just these", action: onFocus)
                        .help(focused ? "Back to the whole list (Esc)" : "Only overdue, due today and High priority tasks")
                }
                if canReview {
                    Button("Review", action: onReview)
                        .fontWeight(.medium)
                        .help("Go through overdue and untouched tasks one at a time: today, keep, snooze, done or archive")
                }
                Button(action: onPlan) { Label("Plan my day with Claude", systemImage: "sparkle") }
                    .help("Opens a new Claude chat with your open tasks typed in (no notes). Nothing is sent until you press send (⇧⌘P).")
            }
            .buttonStyle(.borderless)
            .font(.callout)
            .foregroundStyle(Theme.accent)
        }
        .padding(12)
        .background(Theme.accent.opacity(0.07), in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .contain)
    }
}

/// The ⌘F field above the list: ↓ goes into the results, Esc clears and closes it.
struct SearchField: View {
    @Binding var text: String
    var focused: FocusState<Bool>.Binding
    let prompt: String
    var onDown: () -> Void = {}
    var onEscape: () -> Void = {}

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField(prompt, text: $text)
                .textFieldStyle(.plain)
                .focused(focused)
                .onKeyPress(.downArrow) { onDown(); return .handled }
                .onKeyPress(.escape) { onEscape(); return .handled }
            Button(action: onEscape) { Image(systemName: "xmark.circle.fill") }
                .buttonStyle(.plain)
                .foregroundStyle(.tertiary)
                .accessibilityLabel("Close search")
                .help("Close search (Esc)")
        }
        .padding(.vertical, 6)
        .overlay(alignment: .bottom) {
            Rectangle().fill(focused.wrappedValue ? Theme.accent.opacity(0.7) : Theme.hairline).frame(height: 1)
        }
    }
}

/// A sheet for writing a task's note. Blank removes it.
struct NoteEditor: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    @Binding var text: String
    let onSave: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Note for \u{201C}\(title)\u{201D}").font(.system(.headline, design: .serif))
            TextEditor(text: $text)
                .font(.body)
                .scrollContentBackground(.hidden)
                .padding(6)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.hairline))
                .frame(minHeight: 120)
            Text("Shows as one grey line under the task; click it to read the rest. Stays on this Mac.")
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Save") { onSave(); dismiss() }
                    .keyboardShortcut(.return, modifiers: .command)
            }
        }
        .padding(20)
        .frame(width: 360)
    }
}

/// The rounded "Add a task" field with a plus icon. Typing "#" offers known tags below it, and
/// typing words that match an archived task offers to bring that task back instead.
struct AddTaskField: View {
    @Binding var text: String
    var focused: FocusState<Bool>.Binding
    /// Known tags and the tasks that use them, for the "#" suggestions.
    var tags: [String] = []
    var tasks: [TaskItem] = []
    /// Archived tasks, offered back while you type.
    var archived: [TaskItem] = []
    let onSubmit: () -> Void
    /// ↓ in the field moves into the list.
    var onMoveDown: () -> Void = {}
    /// Esc with no suggestions showing.
    var onEscape: () -> Void = {}
    /// Bring back an archived task the field offered.
    var onRestore: (TaskItem) -> Void = { _ in }
    @State private var highlighted = 0
    /// The archived task picked with ↓, or nil: Return adds the typed task unless you picked one.
    @State private var restoreHighlight: Int?
    /// The text when Esc closed the suggestions; they stay closed until it changes.
    @State private var dismissedText: String?
    @Environment(\.categoryColors) private var colors

    private var query: String? {
        guard focused.wrappedValue, dismissedText != text else { return nil }
        return TagAutocomplete.activeQuery(in: text)?.query
    }

    private var suggestions: [String] {
        query.map { TagAutocomplete.suggestions(for: $0, tags: tags, tasks: tasks) } ?? []
    }

    private var current: String? {
        let list = suggestions
        return list.isEmpty ? nil : list[min(highlighted, list.count - 1)]
    }

    /// Archived tasks matching the words typed so far (only while no tag suggestions show).
    private var restoreMatches: [TaskItem] {
        guard focused.wrappedValue, dismissedText != text, suggestions.isEmpty else { return [] }
        return ArchiveSearch.restoreSuggestions(for: text, in: archived)
    }

    /// A category the typed words point to, offered as a chip (Tab adds it), while nothing else is open.
    private var categorySuggestion: String? {
        guard focused.wrappedValue, dismissedText != text, suggestions.isEmpty, restoreMatches.isEmpty else { return nil }
        return CategorySuggest.suggest(for: text, tasks: tasks + archived, categories: Array(colors.keys))
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "plus")
                .foregroundStyle(Theme.accent)
                .frame(width: 13)
            TextField("Add a task  (#tag  !priority  @day  @daily  link)", text: $text)
                .textFieldStyle(.plain)
                .focused(focused)
                .onSubmit(onSubmit)
                .onKeyPress(.downArrow) {
                    let matches = restoreMatches
                    if !suggestions.isEmpty {
                        highlighted = min(highlighted + 1, suggestions.count - 1)
                    } else if !matches.isEmpty {
                        restoreHighlight = min((restoreHighlight ?? -1) + 1, matches.count - 1)
                    } else {
                        onMoveDown()
                    }
                    return .handled
                }
                .onKeyPress(.upArrow) {
                    if !suggestions.isEmpty {
                        highlighted = max(highlighted - 1, 0)
                    } else if let index = restoreHighlight {
                        restoreHighlight = index == 0 ? nil : index - 1
                    } else {
                        return .ignored
                    }
                    return .handled
                }
                .onKeyPress(.tab) {
                    if let current {
                        accept(current)
                    } else if let category = categorySuggestion {
                        text = CategorySuggest.accept(category, in: text)
                    } else {
                        return .ignored
                    }
                    return .handled
                }
                .onKeyPress(.return) {
                    let matches = restoreMatches
                    if let index = restoreHighlight, index < matches.count {
                        restoreHighlight = nil
                        onRestore(matches[index])
                        return .handled
                    }
                    // A tag already typed in full leaves Return to add the task.
                    guard let current, let query, !TagAutocomplete.isTyped(current, as: query) else { return .ignored }
                    accept(current)
                    return .handled
                }
                .onKeyPress(.escape) {
                    if suggestions.isEmpty && restoreMatches.isEmpty && categorySuggestion == nil {
                        onEscape()
                    } else {
                        dismissedText = text
                    }
                    return .handled
                }
                .onChange(of: text) {
                    highlighted = 0
                    restoreHighlight = nil
                }
            if let category = categorySuggestion {
                CategoryChip(name: category, color: colors[category]) {
                    text = CategorySuggest.accept(category, in: text)
                }
                .transition(.opacity)
            }
        }
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) {
            Rectangle().fill(focused.wrappedValue ? Theme.accent.opacity(0.7) : Theme.hairline).frame(height: 1)
        }
        .help("#tag tags it (a new #name makes a new tag). !, !! or !!! set Low, Medium or High priority, shown as a pale blue, blue or terracotta bar. @today, @fri or @oct30 set a deadline; @daily, @weekdays, @weekly or @monthly make it repeat. A pasted link becomes the next step.")
        .overlay(alignment: .bottomLeading) {
            // A zero-height anchor on the field's bottom edge, so the list hangs below it.
            Color.clear.frame(height: 0).overlay(alignment: .topLeading) {
                if !suggestions.isEmpty {
                    TagSuggestions(tags: suggestions, counts: TagAutocomplete.useCounts(in: tasks),
                                   highlighted: min(highlighted, suggestions.count - 1), onPick: accept)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.leading, 21)
                        .padding(.top, 4)
                } else if !restoreMatches.isEmpty {
                    RestoreSuggestions(tasks: restoreMatches, highlighted: restoreHighlight) { task in
                        restoreHighlight = nil
                        onRestore(task)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 21)
                    .padding(.top, 4)
                }
            }
        }
    }

    private func accept(_ tag: String) {
        text = TagAutocomplete.accept(tag, in: text)
        dismissedText = nil
    }
}

/// The add field's suggested category: its colour dot, its name and ⇥. Click or Tab adds it.
private struct CategoryChip: View {
    let name: String
    let color: CategoryColor?
    let onAccept: () -> Void

    var body: some View {
        Button(action: onAccept) {
            HStack(spacing: 4) {
                Circle().fill(color?.color ?? Theme.accent).frame(width: 7, height: 7)
                Text(name)
                Text("⇥").foregroundStyle(.tertiary)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .overlay(Capsule().stroke(Theme.hairline))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .fixedSize()
        .help("Add the \(name) category (Tab). Suggested from the words you typed and how you've sorted similar tasks before; Esc hides it.")
        .accessibilityLabel("Suggested category: \(name)")
        .accessibilityHint("Press Tab to add it")
    }
}

/// The "#" autocomplete: matching tags, most used first, with how many tasks use each.
struct TagSuggestions: View {
    let tags: [String]
    let counts: [String: Int]
    let highlighted: Int
    let onPick: (String) -> Void
    @Environment(\.categoryColors) private var colors

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(tags.enumerated()), id: \.element) { index, tag in
                Button { onPick(tag) } label: {
                    HStack(spacing: 6) {
                        // A category shows its colour dot; a plain tag shows "#".
                        if let color = colors[tag]?.color {
                            Circle().fill(color).frame(width: 7, height: 7).frame(width: 14)
                        } else {
                            Image(systemName: "number").imageScale(.small).foregroundStyle(.secondary)
                                .frame(width: 14)
                        }
                        Text(tag).lineLimit(1)
                        Spacer(minLength: 16)
                        Text("\(counts[tag] ?? 0)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                    .background(index == highlighted ? Theme.accent.opacity(0.18) : .clear,
                                in: RoundedRectangle(cornerRadius: 5))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tag)
                .accessibilityValue("\(colors[tag] == nil ? "" : "Category, ")\(counts[tag] ?? 0) tasks")
                .accessibilityAddTraits(index == highlighted ? .isSelected : [])
            }
            Text("Tab or Return to add · Esc to close")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .padding(.horizontal, 8)
                .padding(.top, 4)
        }
        .font(.callout)
        .padding(5)
        .frame(minWidth: 180, maxWidth: 240, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.cardStroke))
        .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Tag suggestions")
    }
}

/// A calm, friendly message for an empty list.
struct EmptyState: View {
    let symbol: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 8) {
            Spacer()
            Image(systemName: symbol)
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(Theme.terracotta.opacity(0.75))
                .symbolEffect(.pulse, options: .nonRepeating)
            Text(title).font(.system(.title3, design: .serif))
            Text(message)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
    }
}

/// "Overdue", "Today", "Tomorrow", a weekday within the next week, or a short date.
struct DeadlineLabel: View {
    let deadline: Date
    let isDone: Bool
    /// When given, an overdue label is a menu that moves the deadline in place (nil removes it),
    /// so a missed day takes one click to fix instead of a right-click and a submenu.
    var onMove: ((Date?) -> Void)?
    /// Opens the Pick a Date… sheet.
    var onPick: (() -> Void)?

    static func text(for deadline: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        let today = calendar.startOfDay(for: now)
        let days = calendar.dateComponents([.day], from: today, to: calendar.startOfDay(for: deadline)).day ?? 0
        switch days {
        case ..<0: return "Overdue"
        case 0: return "Today"
        case 1: return "Tomorrow"
        case 2...6: return deadline.formatted(.dateTime.weekday(.abbreviated))
        default: return deadline.formatted(.dateTime.month(.abbreviated).day())
        }
    }

    /// "Due October 30, 2026", or "Overdue, was due …" for an open task past its day.
    static func spokenText(for deadline: Date, isDone: Bool, now: Date = Date(), calendar: Calendar = .current) -> String {
        let date = deadline.formatted(date: .long, time: .omitted)
        return !isDone && deadline < calendar.startOfDay(for: now) ? "Overdue, was due \(date)" : "Due \(date)"
    }

    private var isOverdue: Bool { !isDone && deadline < Calendar.current.startOfDay(for: Date()) }
    private var isToday: Bool { Calendar.current.isDateInToday(deadline) }

    var body: some View {
        if isOverdue, let onMove {
            OverdueMenu(deadline: deadline, onMove: onMove, onPick: onPick) { label }
        } else {
            label
                .help("Due \(deadline.formatted(date: .complete, time: .omitted))")
                .accessibilityLabel(Self.spokenText(for: deadline, isDone: isDone))
        }
    }

    private var label: some View {
        Label(Self.text(for: deadline), systemImage: isOverdue ? "exclamationmark.circle" : "calendar")
            .labelStyle(DeadlineLabelStyle())
            .font(.caption.weight(isOverdue || isToday ? .semibold : .regular))
            .foregroundStyle(isDone ? AnyShapeStyle(.tertiary) : isOverdue ? AnyShapeStyle(Theme.terracotta) : AnyShapeStyle(.secondary))
    }
}

/// The overdue label as a menu: Today, Tomorrow, In a Week, Pick a Date…, Remove Deadline.
private struct OverdueMenu<Content: View>: View {
    let deadline: Date
    let onMove: (Date?) -> Void
    let onPick: (() -> Void)?
    @ViewBuilder let content: () -> Content

    private var today: Date { Calendar.current.startOfDay(for: Date()) }
    private func days(_ n: Int) -> Date? { Calendar.current.date(byAdding: .day, value: n, to: today) }

    var body: some View {
        Menu {
            Button("Today") { onMove(today) }
            Button("Tomorrow") { onMove(days(1)) }
            Button("In a Week") { onMove(days(7)) }
            if let onPick { Button("Pick a Date…", action: onPick) }
            Divider()
            Button("Remove Deadline") { onMove(nil) }
        } label: {
            content()
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(helpText)
        .accessibilityLabel(DeadlineLabel.spokenText(for: deadline, isDone: false))
        .accessibilityHint("Opens a menu to move or remove the deadline")
    }

    private var helpText: String {
        "Was due " + deadline.formatted(date: .complete, time: .omitted) + ". Click to move it."
    }
}

private struct DeadlineLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 3) { configuration.icon; configuration.title }
    }
}

/// A small sheet with a calendar for choosing a deadline.
struct DeadlinePicker: View {
    enum Purpose { case deadline, snooze }
    @Environment(\.dismiss) private var dismiss
    let task: TaskItem
    var purpose = Purpose.deadline
    let onSave: (Date?) -> Void
    @State private var date: Date

    init(task: TaskItem, purpose: Purpose = .deadline, onSave: @escaping (Date?) -> Void) {
        self.task = task
        self.purpose = purpose
        self.onSave = onSave
        let today = Calendar.current.startOfDay(for: Date())
        _date = State(initialValue: purpose == .snooze ? Calendar.current.date(byAdding: .day, value: 1, to: today)!
                                                         : task.deadline ?? today)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(purpose == .snooze ? "Snooze \u{201C}\(task.title)\u{201D} until" : "Deadline for \u{201C}\(task.title)\u{201D}")
                .font(.system(.headline, design: .serif))
            if purpose == .snooze {
                Text("It waits in the archive and comes back onto your list that morning.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            DatePicker("Day", selection: $date,
                       in: (purpose == .snooze ? Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Date()))! : .distantPast)...,
                       displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
            HStack {
                if purpose == .deadline, task.deadline != nil {
                    Button("Remove Deadline") { onSave(nil); dismiss() }
                }
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(purpose == .snooze ? "Snooze" : "Set Deadline") { onSave(date); dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 320)
    }
}

/// A task's next step: its own link, or a new Claude chat about it.
enum NextStep {
    /// "Open toyotafinancial.com"
    static func linkLabel(_ url: URL) -> String {
        var host = url.host() ?? url.absoluteString
        if host.hasPrefix("www.") { host.removeFirst(4) }
        return "Open \(host)"
    }

    /// True when the Claude desktop app is installed to handle claude:// links.
    static var claudeAppInstalled: Bool {
        NSWorkspace.shared.urlForApplication(toOpen: URL(string: "claude://claude.ai/new")!) != nil
    }

    /// A link that starts a new Claude chat with a message about the task already typed in. It opens
    /// in the Claude app when installed (claude://claude.ai/new?q=…), otherwise claude.ai in the
    /// browser. Nothing is sent until you press send.
    static func claudeURL(for task: TaskItem, inApp: Bool = claudeAppInstalled) -> URL {
        var prompt = "I want to get this done: \u{201C}\(task.title)\u{201D}."
        if let deadline = task.deadline {
            prompt += " It's due \(deadline.formatted(date: .long, time: .omitted))."
        }
        prompt += " What's the first concrete step, and can you guide me through it?"
        var parts = URLComponents(string: inApp ? "claude://claude.ai/new" : "https://claude.ai/new")!
        parts.queryItems = [URLQueryItem(name: "q", value: prompt)]
        return parts.url!
    }

    /// A new Claude chat with today's plan request (see `Brief.planPrompt`) typed in, not sent.
    static func planURL(for tasks: [TaskItem], inApp: Bool = claudeAppInstalled, now: Date = Date()) -> URL {
        var parts = URLComponents(string: inApp ? "claude://claude.ai/new" : "https://claude.ai/new")!
        parts.queryItems = [URLQueryItem(name: "q", value: Brief.planPrompt(tasks, now: now))]
        return parts.url!
    }
}

/// The once-per-launch reveal: the app icon springs in, then the window's content eases up into place.
/// About 0.7 s, never blocks clicks or typing, and a plain fade when Reduce Motion is on.
private struct OpeningAnimation: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @MainActor static var played = false
    @State private var phase = OpeningAnimation.played ? 2 : 0

    func body(content: Content) -> some View {
        content
            .opacity(phase >= 1 ? 1 : 0)
            .offset(y: phase >= 1 || reduceMotion ? 0 : 10)
            .overlay {
                if phase < 2 {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .frame(width: 72, height: 72)
                        .scaleEffect(phase == 0 && !reduceMotion ? 0.6 : 1)
                        .opacity(phase == 0 ? 0 : 1)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .onAppear {
                guard !Self.played else { return }
                Self.played = true
                // Icon in (spring), then content up while the icon fades out.
                withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.35, bounce: 0.35)) { phase = 1 }
                DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0.2 : 0.4)) {
                    withAnimation(.easeOut(duration: 0.3)) { phase = 2 }
                }
            }
    }
}

extension View {
    func openingAnimation() -> some View { modifier(OpeningAnimation()) }
}

private extension View {
    func nextStepStyle() -> some View {
        font(.caption)
            .labelStyle(NextStepLabelStyle())
            .foregroundStyle(Theme.accent)
            .buttonStyle(.plain)
    }
}

private struct NextStepLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 3) { configuration.icon.imageScale(.small); configuration.title }
    }
}

import AppKit
import Carbon.HIToolbox
import Combine
import SwiftUI

/// Owns the one `TaskStore` and the jobs that run whether or not the window is open: bringing back
/// snoozed tasks when their day comes, keeping deadline notifications current, and the ⌃⌥Space hot key.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let store = TaskStore()
    /// Settings ▸ Calendar: deadlines mirrored into a calendar of the app's own.
    let calendarSyncer = CalendarSyncer()
    /// The desktop widget's snapshot and the ticks it hands back.
    private lazy var widget = WidgetBridge(folder: store.widgetFolder)
    private var cancellables = Set<AnyCancellable>()
    private var hotKey: GlobalHotKey?
    private lazy var quickAdd = QuickAddPanel(store: store)

    override init() {
        super.init()
        IntentsBridge.store = store   // Siri, Shortcuts and Spotlight actions work on this store
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // For screenshots and checks: `--args -Appearance dark` (or light) overrides the system look.
        switch UserDefaults.standard.string(forKey: "Appearance") {
        case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        default: break
        }
        // While hosting the unit tests, run none of the background jobs: they would reschedule (and so
        // clear) your real deadline reminders, which share this app's ID, and take the ⌃⌥Space hot key.
        guard !TaskStore.isTestHost else { return }
        store.wakeSnoozed()
        store.backUpIfNeeded()
        // Once a minute and whenever you come back to the app: a snoozed task's day may have come,
        // and a new day needs its backup.
        Timer.publish(every: 60, on: .main, in: .common).autoconnect()
            .merge(with: NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification).map { _ in Date() })
            .sink { [weak self] _ in
                guard let self else { return }
                store.wakeSnoozed()
                store.backUpIfNeeded()
                widget.update(from: store)   // a new day can bring tasks within the widget's week
            }
            .store(in: &cancellables)
        // A save that fails (disk full, folder locked) is said out loud once, instead of only in the log.
        store.$saveProblem.removeDuplicates().compactMap { $0 }
            .receive(on: RunLoop.main)
            .sink { [weak self] problem in self?.showSaveProblem(problem) }
            .store(in: &cancellables)
        // Reschedule deadline notifications after changes settle (and when the settings change).
        // An hourly pass keeps the 7 days ahead filled while the app stays open.
        store.$tasks.map { _ in () }
            .merge(with: NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification).map { _ in () })
            .merge(with: Timer.publish(every: 3600, on: .main, in: .common).autoconnect().map { _ in () })
            .debounce(for: .milliseconds(500), scheduler: RunLoop.main)
            .sink { [weak self] in self?.rescheduleReminders() }
            .store(in: &cancellables)
        NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.updateHotKey() }
            .store(in: &cancellables)
        // Calendar follows the tasks a second after changes settle (Settings syncs straight away when
        // you turn it on or choose another account).
        store.$tasks
            .debounce(for: .seconds(1), scheduler: RunLoop.main)
            .sink { [weak self] tasks in self?.calendarSyncer.sync(tasks) }
            .store(in: &cancellables)
        // The desktop widget: its snapshot follows the tasks, and its ticks come back within seconds.
        widget.update(from: store)
        widget.watch { [weak self] in
            guard let self else { return }
            widget.applyTicks(to: store)
        }
        store.$tasks
            .debounce(for: .milliseconds(500), scheduler: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                widget.update(from: store)
            }
            .store(in: &cancellables)
        updateHotKey()
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.flush()   // the last change is on disk before the app goes
    }

    private func showSaveProblem(_ problem: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Your changes couldn't be saved"
        alert.informativeText = problem + "\n\nThey're still here while the app stays open, and each new change "
            + "tries again. Free some disk space or check the folder (Settings ▸ Your Data ▸ Show in Finder), "
            + "then Try Again. Export… keeps a copy somewhere else now."
        alert.addButton(withTitle: "Try Again")
        alert.addButton(withTitle: "Export…")
        alert.addButton(withTitle: "Later")
        switch alert.runModal() {
        case .alertFirstButtonReturn: store.retrySave()
        case .alertSecondButtonReturn: BackupPanels.export(store)
        default: break
        }
    }

    private func rescheduleReminders() {
        let defaults = UserDefaults.standard
        let enabled = defaults.bool(forKey: Prefs.remindersOn)
        let minutes = defaults.object(forKey: Prefs.reminderMinutes) as? Int ?? Prefs.defaultReminderMinutes
        Reminders.reschedule(tasks: store.tasks, enabled: enabled, minutes: minutes)
    }

    private func updateHotKey() {
        let wanted = UserDefaults.standard.object(forKey: Prefs.quickAddHotKey) as? Bool ?? true
        if wanted, hotKey == nil {
            hotKey = GlobalHotKey(keyCode: UInt32(kVK_Space), modifiers: UInt32(controlKey | optionKey)) { [weak self] in
                self?.quickAdd.toggle()
            }
        } else if !wanted {
            hotKey = nil
        }
    }
}

/// Names of the preferences, in one place.
enum Prefs {
    static let remindersOn = "remindersOn"
    static let reminderMinutes = "reminderMinutes"
    static let defaultReminderMinutes = 9 * 60
    static let showMenuBar = "showMenuBar"
    static let quickAddHotKey = "quickAddHotKey"
    static let briefClosedDay = "briefClosedDay"
}

/// A system-wide shortcut via Carbon's RegisterEventHotKey, which needs no Accessibility permission.
final class GlobalHotKey {
    private var ref: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private let action: () -> Void

    init?(keyCode: UInt32, modifiers: UInt32, action: @escaping () -> Void) {
        self.action = action
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let me = Unmanaged.passUnretained(self).toOpaque()
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, _, data in
            guard let data else { return noErr }
            let key = Unmanaged<GlobalHotKey>.fromOpaque(data).takeUnretainedValue()
            DispatchQueue.main.async { key.action() }
            return noErr
        }, 1, &spec, me, &handler)
        guard status == noErr else { return nil }
        let id = EventHotKeyID(signature: OSType(0x5353_5444), id: 1)   // "SSTD"
        guard RegisterEventHotKey(keyCode, modifiers, id, GetApplicationEventTarget(), 0, &ref) == noErr else {
            NSLog("Super Simple Todo: the Quick Add shortcut is taken by another app")
            return nil
        }
    }

    deinit {
        if let ref { UnregisterEventHotKey(ref) }
        if let handler { RemoveEventHandler(handler) }
    }
}

/// A small floating "Add a task" panel that opens over any app (⌃⌥Space) without switching to this one.
@MainActor
final class QuickAddPanel {
    private let store: TaskStore
    private var panel: KeyPanel?

    init(store: TaskStore) { self.store = store }

    func toggle() {
        if let panel, panel.isVisible { close() } else { show() }
    }

    private func show() {
        let panel = self.panel ?? makePanel()
        self.panel = panel
        panel.contentView = NSHostingView(rootView: QuickAddView(store: store, onDone: { [weak self] in self?.close() }))
        if let screen = NSScreen.main {
            let f = screen.visibleFrame
            panel.setFrameOrigin(NSPoint(x: f.midX - panel.frame.width / 2, y: f.minY + f.height * 0.68))
        }
        panel.makeKeyAndOrderFront(nil)
    }

    private func close() { panel?.orderOut(nil) }

    private func makePanel() -> KeyPanel {
        let panel = KeyPanel(contentRect: NSRect(x: 0, y: 0, width: 460, height: 56),
                             styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView],
                             backing: .buffered, defer: false)
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.onResign = { [weak self] in self?.close() }
        [.closeButton, .miniaturizeButton, .zoomButton].forEach { panel.standardWindowButton($0)?.isHidden = true }
        return panel
    }
}

/// A panel that can take typing while another app stays in front, and closes when you click away.
final class KeyPanel: NSPanel {
    var onResign: (() -> Void)?
    override var canBecomeKey: Bool { true }
    override func resignKey() {
        super.resignKey()
        onResign?()
    }
}

/// The Quick Add panel's field: Return adds the task (same #tag, !, @day rules), Esc closes.
struct QuickAddView: View {
    let store: TaskStore
    let onDone: () -> Void
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "plus").foregroundStyle(Theme.accent).font(.title3)
            TextField("Add a task  (#tag  !priority  @day)", text: $text)
                .textFieldStyle(.plain)
                .font(.title3)
                .focused($focused)
                .onSubmit {
                    store.add(text)
                    text = ""
                    onDone()
                }
                .onExitCommand(perform: onDone)
        }
        .padding(.horizontal, 16)
        .frame(width: 460, height: 56)
        .background(Theme.background)
        .onAppear { focused = true }
    }
}

/// The menu bar panel: add a task, and tick off what needs you today.
struct MenuBarPanel: View {
    @EnvironmentObject private var store: TaskStore
    @Environment(\.openWindow) private var openWindow
    @State private var text = ""

    var body: some View {
        let urgent = Brief.needsYou(store.tasks)
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "plus").foregroundStyle(Theme.accent)
                TextField("Add a task", text: $text)
                    .textFieldStyle(.plain)
                    .onSubmit { store.add(text); text = "" }
            }
            .padding(.bottom, 6)
            .overlay(alignment: .bottom) { Rectangle().fill(Theme.hairline).frame(height: 1) }

            Text(urgent.isEmpty ? "Nothing due or urgent today" : "Needs you · \(Brief.summary(urgent))")
                .font(.caption)
                .foregroundStyle(.secondary)
            ForEach(urgent.prefix(6)) { task in
                HStack(spacing: 8) {
                    Button { store.toggle(task.id) } label: { Image(systemName: "circle") }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Mark \(task.title) done")
                    PriorityBar(priority: task.priority).frame(height: 14)
                    Text(task.title).lineLimit(1)
                    Spacer()
                    if let d = task.deadline { DeadlineLabel(deadline: d, isDone: false) }
                }
            }
            Divider()
            HStack {
                Button("Open Super Simple Todo") {
                    NSApp.activate(ignoringOtherApps: true)
                    openWindow(id: "main")
                }
                Spacer()
                Text("⌃⌥Space adds from anywhere").font(.caption).foregroundStyle(.tertiary)
            }
            .buttonStyle(.borderless)
        }
        .padding(14)
        .frame(width: 320)
    }
}

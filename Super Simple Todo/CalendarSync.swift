import EventKit
import Foundation

/// One deadline as an all-day event: which task, its title and its day.
struct CalendarEntry: Equatable {
    let taskID: UUID
    let title: String
    let day: Date
}

/// What the sync needs from a calendar, so the matching logic is tested without EventKit.
protocol CalendarWriter {
    /// The title and day of an event this app made earlier, or nil if it's gone (deleted in Calendar).
    func event(_ id: String) -> (title: String, day: Date)?
    func create(_ entry: CalendarEntry) throws -> String
    func update(_ id: String, to entry: CalendarEntry) throws
    func delete(_ id: String) throws
}

/// Settings ▸ Calendar: open tasks with a deadline mirrored, one way, as all-day events in a calendar of
/// their own ("Super Simple Todo"). The app is the source of truth: an event edited in Calendar is put
/// back at the next sync, and finished, archived or undated tasks leave the calendar. Only titles and
/// days go there, never notes, tags or links.
enum CalendarSync {
    static let calendarTitle = "Super Simple Todo"
    /// Written into every event's notes, so it's clear where it came from and where to change it.
    static let eventNote = "A deadline from Super Simple Todo. Change it there; edits made here are replaced."

    /// The events there should be: one per open task on the list that has a deadline.
    static func entries(for tasks: [TaskItem]) -> [CalendarEntry] {
        tasks.compactMap { t in
            guard !t.isDone, !t.isArchived, let day = t.deadline else { return nil }
            return CalendarEntry(taskID: t.id, title: t.title, day: day)
        }
    }

    /// Brings the calendar in line with `entries`. `known` maps each task to the event made for it
    /// earlier; the result is the new map to keep. An event deleted in Calendar is made again while its
    /// task still has a deadline. Returns the first error too, for Settings to show; the rest still run.
    static func sync(_ entries: [CalendarEntry], known: [UUID: String], writer: CalendarWriter,
                     calendar: Calendar = .current) -> (map: [UUID: String], error: Error?) {
        var map: [UUID: String] = [:]
        var firstError: Error?
        let wanted = Set(entries.map(\.taskID))
        for entry in entries {
            do {
                if let id = known[entry.taskID], let existing = writer.event(id) {
                    if existing.title != entry.title || !calendar.isDate(existing.day, inSameDayAs: entry.day) {
                        try writer.update(id, to: entry)
                    }
                    map[entry.taskID] = id
                } else {
                    map[entry.taskID] = try writer.create(entry)
                }
            } catch {
                firstError = firstError ?? error
                if let id = known[entry.taskID] { map[entry.taskID] = id }   // try again next time
            }
        }
        for (taskID, id) in known where !wanted.contains(taskID) {
            do { if writer.event(id) != nil { try writer.delete(id) } } catch { firstError = firstError ?? error }
        }
        return (map, firstError)
    }

    /// "2 deadlines in Calendar (On My Mac)" for Settings.
    static func status(count: Int, place: String) -> String {
        (count == 1 ? "1 deadline" : "\(count) deadlines") + " in Calendar (\(place))"
    }
}

/// An account the app's calendar can live in ("On My Mac", "iCloud"…), by EventKit's source ID.
struct CalendarPlace: Identifiable, Hashable {
    let id: String
    let name: String
    var isOnThisMac: Bool { name == CalendarPlace.onMyMac }
    static let onMyMac = "On My Mac"
}

/// The EventKit side: the app's own calendar in the account you chose, and writing its events.
final class EventKitCalendar: CalendarWriter {
    let store: EKEventStore
    let calendar: EKCalendar

    init(store: EKEventStore, calendar: EKCalendar) {
        self.store = store
        self.calendar = calendar
    }

    /// Accounts the calendar can live in: On My Mac first (when macOS offers it; it's hidden while iCloud
    /// calendars are on), then each account by name. `id` is what Settings stores.
    static func places(in store: EKEventStore) -> [CalendarPlace] {
        let usable = store.sources.filter { source in
            [.local, .calDAV, .exchange].contains(source.sourceType)
                && source.calendars(for: .event).contains { $0.allowsContentModifications }
                || source.sourceType == .local
        }
        let local = usable.filter { $0.sourceType == .local }.map { CalendarPlace(id: $0.sourceIdentifier, name: CalendarPlace.onMyMac) }
        let others = usable.filter { $0.sourceType != .local }
            .sorted { $0.title < $1.title }
            .map { CalendarPlace(id: $0.sourceIdentifier, name: $0.title) }
        return local + others
    }

    /// The app's calendar in the chosen account: the one made earlier, or a new one.
    static func ownCalendar(in store: EKEventStore, placeID: String, knownID: String?) throws -> EKCalendar {
        if let knownID, let existing = store.calendar(withIdentifier: knownID), existing.source.sourceIdentifier == placeID {
            return existing
        }
        guard let source = store.sources.first(where: { $0.sourceIdentifier == placeID }) else {
            throw CalendarSyncError.placeGone
        }
        let made = EKCalendar(for: .event, eventStore: store)
        made.title = CalendarSync.calendarTitle
        made.source = source
        made.cgColor = CGColor(srgbRed: 0x3F / 255, green: 0x6E / 255, blue: 0x96 / 255, alpha: 1)   // the app's muted blue
        try store.saveCalendar(made, commit: true)
        return made
    }

    func event(_ id: String) -> (title: String, day: Date)? {
        guard let e = store.event(withIdentifier: id), e.calendar.calendarIdentifier == calendar.calendarIdentifier else { return nil }
        return (e.title ?? "", e.startDate)
    }

    func create(_ entry: CalendarEntry) throws -> String {
        let e = EKEvent(eventStore: store)
        e.calendar = calendar
        fill(e, with: entry)
        e.notes = CalendarSync.eventNote
        try store.save(e, span: .thisEvent, commit: true)
        return e.eventIdentifier
    }

    func update(_ id: String, to entry: CalendarEntry) throws {
        guard let e = store.event(withIdentifier: id) else { return }
        fill(e, with: entry)
        try store.save(e, span: .thisEvent, commit: true)
    }

    func delete(_ id: String) throws {
        guard let e = store.event(withIdentifier: id) else { return }
        try store.remove(e, span: .thisEvent, commit: true)
    }

    private func fill(_ e: EKEvent, with entry: CalendarEntry) {
        e.title = entry.title
        e.isAllDay = true
        e.startDate = entry.day
        e.endDate = entry.day
    }
}

enum CalendarSyncError: LocalizedError {
    case placeGone
    var errorDescription: String? { "The calendar account chosen in Settings isn't on this Mac any more. Choose another." }
}

/// Runs the sync after changes settle and keeps what Settings shows. Owned by the app delegate; never
/// started while hosting the unit tests.
@MainActor
final class CalendarSyncer: ObservableObject {
    static let onKey = "calendarSyncOn"
    static let placeKey = "calendarPlace"
    static let calendarIDKey = "calendarID"
    static let eventsKey = "calendarEvents"

    @Published private(set) var status = ""
    @Published private(set) var problem: String?
    let eventStore = EKEventStore()
    private let defaults = UserDefaults.standard

    var isOn: Bool { defaults.bool(forKey: Self.onKey) }
    var hasAccess: Bool { EKEventStore.authorizationStatus(for: .event) == .fullAccess }

    /// Asks macOS for calendar access (the first time only; after that it answers from System Settings).
    func requestAccess() async -> Bool {
        if hasAccess { return true }
        return (try? await eventStore.requestFullAccessToEvents()) ?? false
    }

    func places() -> [CalendarPlace] {
        hasAccess ? EventKitCalendar.places(in: eventStore) : []
    }

    /// Makes Calendar match the tasks, when it's turned on, a place is chosen and access is granted.
    func sync(_ tasks: [TaskItem]) {
        guard isOn, hasAccess, let place = defaults.string(forKey: Self.placeKey) else {
            status = ""
            return
        }
        do {
            let cal = try EventKitCalendar.ownCalendar(in: eventStore, placeID: place,
                                                       knownID: defaults.string(forKey: Self.calendarIDKey))
            if cal.calendarIdentifier != defaults.string(forKey: Self.calendarIDKey) {
                defaults.set(cal.calendarIdentifier, forKey: Self.calendarIDKey)
                defaults.removeObject(forKey: Self.eventsKey)   // a new calendar starts empty
            }
            let known = (defaults.dictionary(forKey: Self.eventsKey) as? [String: String] ?? [:])
                .reduce(into: [UUID: String]()) { map, pair in UUID(uuidString: pair.key).map { map[$0] = pair.value } }
            let entries = CalendarSync.entries(for: tasks)
            let result = CalendarSync.sync(entries, known: known, writer: EventKitCalendar(store: eventStore, calendar: cal))
            if result.map != known {   // only write when it changed, so a sync doesn't set off another
                defaults.set(Dictionary(uniqueKeysWithValues: result.map.map { ($0.key.uuidString, $0.value) }), forKey: Self.eventsKey)
            }
            let placeName = places().first { $0.id == place }?.name ?? cal.source.title
            status = CalendarSync.status(count: result.map.count, place: placeName)
            problem = result.error.map { "Couldn't update Calendar: \($0.localizedDescription)" }
        } catch {
            problem = "Couldn't update Calendar: \(error.localizedDescription)"
        }
    }

    /// Turning it off (or Delete All Data): removes the app's calendar and everything in it. Your other
    /// calendars are never touched.
    func removeCalendar() {
        if hasAccess, let id = defaults.string(forKey: Self.calendarIDKey), let cal = eventStore.calendar(withIdentifier: id),
           cal.title == CalendarSync.calendarTitle {
            try? eventStore.removeCalendar(cal, commit: true)
        }
        defaults.removeObject(forKey: Self.calendarIDKey)
        defaults.removeObject(forKey: Self.eventsKey)
        status = ""
        problem = nil
    }
}

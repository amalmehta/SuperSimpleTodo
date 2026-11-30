import Foundation

enum Priority: Int, Codable, CaseIterable, Identifiable, Comparable {
    case none = 0, low, medium, high

    var id: Int { rawValue }

    var name: String {
        switch self {
        case .none: "None"
        case .low: "Low"
        case .medium: "Medium"
        case .high: "High"
        }
    }

    static func < (a: Priority, b: Priority) -> Bool { a.rawValue < b.rawValue }
}

/// How often a repeating task comes back. Ticking it moves its deadline on by one step.
enum Repeat: String, Codable, CaseIterable, Identifiable {
    case daily, weekdays, weekly, monthly

    var id: String { rawValue }

    var name: String {
        switch self {
        case .daily: "Every Day"
        case .weekdays: "Every Weekday"
        case .weekly: "Every Week"
        case .monthly: "Every Month"
        }
    }

    /// The next due day strictly after `day`.
    func next(after day: Date, calendar: Calendar = .current) -> Date {
        let start = calendar.startOfDay(for: day)
        switch self {
        case .daily: return calendar.date(byAdding: .day, value: 1, to: start)!
        case .weekly: return calendar.date(byAdding: .day, value: 7, to: start)!
        case .monthly: return calendar.date(byAdding: .month, value: 1, to: start)!
        case .weekdays:
            var d = calendar.date(byAdding: .day, value: 1, to: start)!
            while calendar.isDateInWeekend(d) { d = calendar.date(byAdding: .day, value: 1, to: d)! }
            return d
        }
    }

    /// The deadline after ticking: one step after the old deadline (or today without one), moved
    /// forward until it is today or later, so a task ticked late doesn't come back already overdue.
    func nextDeadline(from deadline: Date?, now: Date = Date(), calendar: Calendar = .current) -> Date {
        let today = calendar.startOfDay(for: now)
        var d = next(after: deadline ?? today, calendar: calendar)
        while d < today { d = next(after: d, calendar: calendar) }
        return d
    }
}

struct TaskItem: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var isDone: Bool
    var priority: Priority
    var tags: [String]
    /// The day the task is due (local start of day), or nil. Saved as a plain "yyyy-MM-dd" date.
    var deadline: Date?
    /// A web page that helps with the task, shown as its next step.
    var link: URL?
    var createdAt: Date
    /// When the task was put in the archive, or nil while it's on the list.
    var archivedAt: Date?
    /// The last time it was renamed, re-prioritised, tagged, given a deadline or link, ticked or
    /// restored; nil if never. With `createdAt`, it decides when a task counts as untouched.
    var touchedAt: Date?
    /// How often it comes back once ticked, or nil for a one-off task.
    var repeatRule: Repeat?
    /// While snoozed (archived with a return day): the day it comes back onto the list.
    var snoozedUntil: Date?
    /// Longer detail, shown folded under the title. Never sent anywhere.
    var notes: String?

    init(id: UUID = UUID(), title: String, isDone: Bool = false,
         priority: Priority = .none, tags: [String] = [], deadline: Date? = nil, link: URL? = nil,
         createdAt: Date = Date(), archivedAt: Date? = nil, touchedAt: Date? = nil,
         repeatRule: Repeat? = nil, snoozedUntil: Date? = nil, notes: String? = nil) {
        self.id = id
        self.title = title
        self.isDone = isDone
        self.priority = priority
        self.tags = tags
        self.deadline = deadline
        self.link = link
        self.createdAt = createdAt
        self.archivedAt = archivedAt
        self.touchedAt = touchedAt
        self.repeatRule = repeatRule
        self.snoozedUntil = snoozedUntil
        self.notes = notes
    }

    var isArchived: Bool { archivedAt != nil }

    /// When the task was last added, edited or restored.
    var lastActive: Date { max(createdAt, touchedAt ?? createdAt) }

    private enum CodingKeys: String, CodingKey {
        case id, title, isDone, priority, tags, deadline, link, createdAt, archivedAt, touchedAt
        case repeatRule = "repeat", snoozedUntil, notes
    }

    // Older files may lack "priority", "tags", "archivedAt", "touchedAt", "repeat", "snoozedUntil" and "notes" (sections-version files are migrated by `TaskStore`).
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        isDone = try c.decode(Bool.self, forKey: .isDone)
        priority = try c.decodeIfPresent(Priority.self, forKey: .priority) ?? .none
        tags = try c.decodeIfPresent([String].self, forKey: .tags) ?? []
        deadline = try c.decodeIfPresent(String.self, forKey: .deadline).flatMap(Self.dayFormatter.date(from:))
        link = try c.decodeIfPresent(String.self, forKey: .link).flatMap(URL.init(string:))
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        archivedAt = try c.decodeIfPresent(Date.self, forKey: .archivedAt)
        touchedAt = try c.decodeIfPresent(Date.self, forKey: .touchedAt)
        repeatRule = try c.decodeIfPresent(Repeat.self, forKey: .repeatRule)
        snoozedUntil = try c.decodeIfPresent(String.self, forKey: .snoozedUntil).flatMap(Self.dayFormatter.date(from:))
        notes = try c.decodeIfPresent(String.self, forKey: .notes)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(title, forKey: .title)
        try c.encode(isDone, forKey: .isDone)
        try c.encode(priority, forKey: .priority)
        try c.encode(tags, forKey: .tags)
        try c.encodeIfPresent(deadline.map(Self.dayFormatter.string(from:)), forKey: .deadline)
        try c.encodeIfPresent(link?.absoluteString, forKey: .link)
        try c.encode(createdAt, forKey: .createdAt)
        try c.encodeIfPresent(archivedAt, forKey: .archivedAt)
        try c.encodeIfPresent(touchedAt, forKey: .touchedAt)
        try c.encodeIfPresent(repeatRule, forKey: .repeatRule)
        try c.encodeIfPresent(snoozedUntil.map(Self.dayFormatter.string(from:)), forKey: .snoozedUntil)
        try c.encodeIfPresent(notes, forKey: .notes)
    }

    /// A calendar date in the user's time zone, so a deadline stays on the same day.
    static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()
}

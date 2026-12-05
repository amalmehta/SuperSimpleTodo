import Foundation

/// What the desktop widget can show, written by the app into `Widget/Snapshot.json` beside your tasks,
/// and the ticks the widget hands back in `Widget/Ticks.json`. The widget runs sandboxed and may only
/// touch that one folder. Built into both the app and the widget, so it uses no app types.
struct WidgetSnapshot: Codable, Equatable {
    struct Item: Codable, Equatable, Identifiable {
        let id: UUID
        let title: String
        /// 0 None, 1 Low, 2 Medium, 3 High.
        let priority: Int
        /// The deadline as "yyyy-MM-dd", or nil.
        let due: String?
        let category: String?
        /// The category's colour as sRGB hex, light and dark.
        let colorLight: UInt32?
        let colorDark: UInt32?
    }

    var written: Date
    /// Open tasks that could need you within the next week: overdue, due within 7 days, or High.
    var items: [Item]

    static let fileName = "Snapshot.json"
    static let ticksName = "Ticks.json"

    /// Your real home folder, also from inside the widget's sandbox (where NSHomeDirectory() is the
    /// sandbox container instead).
    static var realHome: URL {
        if let pw = getpwuid(getuid()), let dir = pw.pointee.pw_dir { return URL(fileURLWithPath: String(cString: dir)) }
        return URL(fileURLWithPath: NSHomeDirectory())
    }

    /// Where the installed app writes and the widget reads.
    static var defaultFolder: URL {
        realHome.appendingPathComponent("Library/Application Support/Super Simple Todo/Widget", isDirectory: true)
    }

    static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    enum Urgency: Int, Comparable {
        case overdue, today, high
        static func < (a: Urgency, b: Urgency) -> Bool { a.rawValue < b.rawValue }
        var label: String {
            switch self {
            case .overdue: "Overdue"
            case .today: "Today"
            case .high: "High"
            }
        }
    }

    /// Why an item needs you on `now`'s day, or nil if it doesn't (yet).
    static func urgency(of item: Item, now: Date, calendar: Calendar = .current) -> Urgency? {
        let today = calendar.startOfDay(for: now)
        if let due = item.due.flatMap(dayFormatter.date(from:)).map({ calendar.startOfDay(for: $0) }) {
            if due < today { return .overdue }
            if due == today { return .today }
        }
        return item.priority == 3 ? .high : nil
    }

    /// What needs you on `now`'s day, in the brief's order: overdue, due today, then High; within each,
    /// highest priority first, then the order written.
    func needsYou(now: Date, calendar: Calendar = .current) -> [(item: Item, urgency: Urgency)] {
        items.enumerated()
            .compactMap { pair in Self.urgency(of: pair.element, now: now, calendar: calendar).map { (pair.offset, pair.element, $0) } }
            .sorted { ($0.2, -$0.1.priority, $0.0) < ($1.2, -$1.1.priority, $1.0) }
            .map { ($0.1, $0.2) }
    }

    /// "2 overdue · 1 due today · 1 high priority", as the brief says it.
    static func summary(_ list: [(item: Item, urgency: Urgency)]) -> String {
        let overdue = list.filter { $0.urgency == .overdue }.count
        let today = list.filter { $0.urgency == .today }.count
        let high = list.filter { $0.urgency == .high }.count
        var parts: [String] = []
        if overdue > 0 { parts.append("\(overdue) overdue") }
        if today > 0 { parts.append("\(today) due today") }
        if high > 0 { parts.append("\(high) high priority") }
        return parts.joined(separator: " · ")
    }

    static func read(from folder: URL) -> WidgetSnapshot? {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent(fileName)) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(WidgetSnapshot.self, from: data)
    }

    func write(to folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: folder.appendingPathComponent(Self.fileName), options: .atomic)
    }
}

/// Ticks made in the widget, waiting for the app to apply them (it does within seconds while running,
/// or the next time it opens).
enum WidgetTicks {
    static func read(from folder: URL) -> [UUID] {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent(WidgetSnapshot.ticksName)),
              let ids = try? JSONDecoder().decode([String].self, from: data) else { return [] }
        return ids.compactMap(UUID.init(uuidString:))
    }

    /// Adds a tick, and takes the task off the snapshot so the widget shows it gone straight away.
    static func add(_ id: UUID, in folder: URL) throws {
        let ids = read(from: folder) + [id]
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(ids.map(\.uuidString))
            .write(to: folder.appendingPathComponent(WidgetSnapshot.ticksName), options: .atomic)
        if var snapshot = WidgetSnapshot.read(from: folder) {
            snapshot.items.removeAll { $0.id == id }
            try snapshot.write(to: folder)
        }
    }

    static func clear(in folder: URL) {
        try? FileManager.default.removeItem(at: folder.appendingPathComponent(WidgetSnapshot.ticksName))
    }
}

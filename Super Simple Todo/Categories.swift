import SwiftUI

/// A category's colour. A tag with a colour is a category: a task has at most one, it shows as a
/// tinted label, and Activity shows how finished tasks split across them.
///
/// Related areas share a hue family, so the colours group the way the areas do: blues for things
/// you owe (Work, Learning, Home), green for Health, olive for errands and money (Purchases), warm
/// tones for free time (Fun, Hobbies, People). Each text colour reads at 4.5:1 or better on its own
/// tinted chip in light and dark mode, and the closest pairs (blue and indigo, olive and green) are
/// about 10 CIEDE2000 apart, which is easy to tell apart at a glance.
enum CategoryColor: String, Codable, CaseIterable, Identifiable {
    case blue, indigo, teal, green, olive, amber, rose, plum

    var id: String { rawValue }

    var name: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }

    /// A filled 10 pt dot in this colour that follows light and dark mode, for places that would
    /// otherwise draw a symbol in one colour (menu button labels).
    var dot: NSImage {
        let nsColor = NSColor(color)
        let image = NSImage(size: NSSize(width: 10, height: 10), flipped: false) { rect in
            nsColor.setFill()
            NSBezierPath(ovalIn: rect).fill()
            return true
        }
        image.isTemplate = false
        image.accessibilityDescription = name
        return image
    }

    var color: Color {
        switch self {
        case .blue: .dynamic(light: 0x355E85, dark: 0x8AB4D8)
        case .indigo: .dynamic(light: 0x4E4FA0, dark: 0xA3A6F0)
        case .teal: .dynamic(light: 0x22675F, dark: 0x77C2BA)
        case .green: .dynamic(light: 0x3D672C, dark: 0x9DCB85)
        case .olive: .dynamic(light: 0x5E6420, dark: 0xBFC27A)
        case .amber: .dynamic(light: 0x7A580A, dark: 0xE0B65A)
        case .rose: .dynamic(light: 0x9C3A55, dark: 0xF0919F)
        case .plum: .dynamic(light: 0x7C3D88, dark: 0xD69ADB)
        }
    }
}

enum Categories {
    /// The categories a first launch of this version starts with, in order.
    static let starter: [(name: String, color: CategoryColor)] = [
        ("Work", .blue), ("Learning", .indigo), ("Home", .teal), ("Health", .green),
        ("Purchases", .olive), ("Fun", .amber), ("Hobbies", .rose), ("People", .plum),
    ]
    /// Starter categories added after the first set, which existing data gets once (per data folder):
    /// coloured if the tag exists, added after the other categories if not. Never re-added once offered,
    /// so deleting one keeps it gone. Purchases came on 2026-12-02.
    static let addedLater: [(name: String, color: CategoryColor)] = [("Purchases", .olive)]
    /// Earlier starter tags that become a starter category (renamed on tasks and in history).
    static let folds = ["Fitness": "Health", "Study": "Learning"]
}

/// Tag name → colour for every category, so any view can tint a category's label.
private struct CategoryColorsKey: EnvironmentKey {
    static let defaultValue: [String: CategoryColor] = [:]
}

extension EnvironmentValues {
    var categoryColors: [String: CategoryColor] {
        get { self[CategoryColorsKey.self] }
        set { self[CategoryColorsKey.self] = newValue }
    }
}

/// How many tasks were ticked off in one category (nil: no category) over a range of days.
struct CategoryShare: Identifiable, Equatable {
    let name: String?
    let color: CategoryColor?
    let count: Int
    var id: String { name ?? "" }
    var label: String { name ?? "No category" }
}

/// Completions in the `days` days ending on `end`'s day, split by the category each task had when it
/// was ticked. Each tick counts, so a repeating task counts every time; a later untick doesn't
/// subtract. Shares follow `order` (the tag order), with "No category" last; empty ones are left out.
func categoryBalance(_ events: [ActivityEvent], categories: [String: CategoryColor], order: [String],
                     days: Int, endingAt end: Date = Date(), calendar: Calendar = .current) -> [CategoryShare] {
    let lastDay = calendar.startOfDay(for: end)
    guard let firstDay = calendar.date(byAdding: .day, value: -(days - 1), to: lastDay),
          let after = calendar.date(byAdding: .day, value: 1, to: lastDay) else { return [] }
    var counts: [String: Int] = [:]
    var uncategorised = 0
    for event in events where event.kind == .completed && event.date >= firstDay && event.date < after {
        if let name = event.tags.first(where: { categories[$0] != nil }) {
            counts[name, default: 0] += 1
        } else {
            uncategorised += 1
        }
    }
    var shares = order.compactMap { name in
        counts[name].map { CategoryShare(name: name, color: categories[name], count: $0) }
    }
    if uncategorised > 0 { shares.append(CategoryShare(name: nil, color: nil, count: uncategorised)) }
    return shares
}

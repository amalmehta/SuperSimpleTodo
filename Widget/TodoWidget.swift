import SwiftUI
import WidgetKit

@main
struct TodoWidgets: WidgetBundle {
    var body: some Widget { NeedsYouWidget() }
}

struct NeedsYouEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

/// Reads the app's snapshot now, and again at midnight, when "due today" and "overdue" move on.
/// The app also asks for a refresh whenever your tasks change.
struct NeedsYouProvider: TimelineProvider {
    func placeholder(in context: Context) -> NeedsYouEntry {
        NeedsYouEntry(date: Date(), snapshot: Self.sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (NeedsYouEntry) -> Void) {
        let real = WidgetSnapshot.read(from: WidgetSnapshot.defaultFolder)
        completion(NeedsYouEntry(date: Date(), snapshot: context.isPreview ? (real ?? Self.sample) : real))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NeedsYouEntry>) -> Void) {
        let now = Date()
        let snapshot = WidgetSnapshot.read(from: WidgetSnapshot.defaultFolder)
        let midnight = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: now))!
        completion(Timeline(entries: [NeedsYouEntry(date: now, snapshot: snapshot),
                                      NeedsYouEntry(date: midnight, snapshot: snapshot)],
                            policy: .after(midnight.addingTimeInterval(60))))
    }

    /// Shown in the widget gallery before any real data is read. Made-up example tasks.
    static let sample = WidgetSnapshot(written: Date(), items: [
        .init(id: UUID(), title: "Pay rent", priority: 2, due: WidgetSnapshot.dayFormatter.string(from: Date().addingTimeInterval(-86_400)),
              category: "Home", colorLight: 0x22675F, colorDark: 0x77C2BA),
        .init(id: UUID(), title: "Finish quarterly report", priority: 3, due: WidgetSnapshot.dayFormatter.string(from: Date()),
              category: "Work", colorLight: 0x355E85, colorDark: 0x8AB4D8),
        .init(id: UUID(), title: "Buy printer ink", priority: 0, due: WidgetSnapshot.dayFormatter.string(from: Date()),
              category: "Purchases", colorLight: 0x5E6420, colorDark: 0xBFC27A),
    ])
}

struct NeedsYouWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NeedsYouToday", provider: NeedsYouProvider()) { entry in
            NeedsYouEntryView(entry: entry)
        }
        .configurationDisplayName("Needs You Today")
        .description("What's overdue, due today or High priority. Tick things off right here.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

private struct NeedsYouEntryView: View {
    let entry: NeedsYouEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        NeedsYouWidgetView(date: entry.date, snapshot: entry.snapshot, family: family)
            .containerBackground(for: .widget) { WidgetPalette.background(scheme) }
    }
}

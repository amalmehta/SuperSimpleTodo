import AppIntents
import SwiftUI
import WidgetKit

/// The widget's tick button: records the tick for the app to apply and takes the task off the widget
/// at once. Not offered in Shortcuts.
struct TickTaskIntent: AppIntent {
    static let title: LocalizedStringResource = "Tick Off a Task"
    static let isDiscoverable = false

    @Parameter(title: "Task ID")
    var taskID: String

    init() {}
    init(id: UUID) { taskID = id.uuidString }

    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: taskID) { try WidgetTicks.add(id, in: WidgetSnapshot.defaultFolder) }
        return .result()
    }
}

/// The widget's own copy of the app's calm palette (the widget can't use the app's Theme).
enum WidgetPalette {
    static func color(_ light: UInt32, _ dark: UInt32, _ scheme: ColorScheme) -> Color {
        let hex = scheme == .dark ? dark : light
        return Color(.sRGB, red: Double((hex >> 16) & 0xff) / 255, green: Double((hex >> 8) & 0xff) / 255,
                     blue: Double(hex & 0xff) / 255)
    }
    static func background(_ s: ColorScheme) -> Color { color(0xFAF7F2, 0x1E1C1A, s) }
    static func accent(_ s: ColorScheme) -> Color { color(0x3F6E96, 0x8AB4D8, s) }
    static func terracotta(_ s: ColorScheme) -> Color { color(0xB85C3C, 0xE08A68, s) }
    static func hairline(_ s: ColorScheme) -> Color { color(0xE8E1D6, 0x34312E, s) }
}

/// "Needs you today" for the desktop: what's overdue, due today or High priority, with a tick button
/// on each (medium and large). Small shows the count and the first three titles.
struct NeedsYouWidgetView: View {
    let date: Date
    let snapshot: WidgetSnapshot?
    let family: WidgetFamily
    @Environment(\.colorScheme) private var scheme

    private var list: [(item: WidgetSnapshot.Item, urgency: WidgetSnapshot.Urgency)] {
        snapshot?.needsYou(now: date) ?? []
    }

    private var rowLimit: Int {
        switch family {
        case .systemSmall: 3
        case .systemLarge: 9
        default: 4
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: family == .systemSmall ? 4 : 6) {
            header
            if snapshot == nil {
                Spacer(minLength: 0)
                Text("Open Super Simple Todo once to fill this in.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            } else if list.isEmpty {
                Spacer(minLength: 0)
                Label("Nothing needs you today", systemImage: "checkmark.circle")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            } else {
                ForEach(list.prefix(rowLimit), id: \.item.id) { entry in
                    row(entry.item, entry.urgency)
                }
                if list.count > rowLimit {
                    Text("and \(list.count - rowLimit) more")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("Needs you today")
                .font(.system(family == .systemSmall ? .subheadline : .headline, design: .serif).weight(.semibold))
            if !list.isEmpty {
                Text(family == .systemSmall ? (list.count == 1 ? "1 task" : "\(list.count) tasks")
                                            : WidgetSnapshot.summary(list))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.bottom, 2)
    }

    @ViewBuilder
    private func row(_ item: WidgetSnapshot.Item, _ urgency: WidgetSnapshot.Urgency) -> some View {
        HStack(spacing: 6) {
            if family != .systemSmall {
                Button(intent: TickTaskIntent(id: item.id)) {
                    Image(systemName: "circle")
                        .foregroundStyle(item.priority == 3 ? WidgetPalette.terracotta(scheme) : WidgetPalette.accent(scheme))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Tick off \(item.title)")
            }
            if let light = item.colorLight, let dark = item.colorDark {
                Circle().fill(WidgetPalette.color(light, dark, scheme)).frame(width: 6, height: 6)
                    .accessibilityHidden(true)
            }
            Text(item.title)
                .font(family == .systemSmall ? .caption : .callout)
                .lineLimit(1)
            Spacer(minLength: 4)
            if family != .systemSmall {
                Text(urgency.label)
                    .font(.caption2.weight(urgency == .overdue ? .medium : .regular))
                    .foregroundStyle(urgency == .overdue ? WidgetPalette.terracotta(scheme) : .secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

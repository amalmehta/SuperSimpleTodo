import SwiftUI

/// An archived task: a restore button, the title (struck through if it was finished), when it was
/// archived, and its tags.
struct ArchiveRow: View {
    let task: TaskItem
    let onRestore: () -> Void

    private var archivedText: String {
        if let back = task.snoozedUntil {
            return "Snoozed · back \(back.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))"
        }
        let when = task.archivedAt.map { $0.formatted(.relative(presentation: .named)) } ?? ""
        return task.isDone ? "Done · archived \(when)" : "Archived \(when)"
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Button(action: onRestore) {
                Image(systemName: "arrow.uturn.backward.circle")
                    .foregroundStyle(Theme.accent)
                    .imageScale(.large)
            }
            .buttonStyle(.plain)
            .help("Restore: back on your list, open")
            .accessibilityLabel("Restore")

            VStack(alignment: .leading, spacing: 3) {
                Text(task.title)
                    .strikethrough(task.isDone)
                    .foregroundStyle(task.isDone ? .secondary : .primary)
                Text(archivedText)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            if !task.tags.isEmpty {
                Spacer(minLength: 8)
                TagChips(tags: task.tags)
            }
        }
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.hairline).frame(height: 1) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(task.title)
        .accessibilityValue([archivedText, task.tags.isEmpty ? nil : "Tags: \(task.tags.joined(separator: ", "))"]
            .compactMap { $0 }.joined(separator: ". "))
        .accessibilityAction(named: "Restore", onRestore)
    }
}

/// Under the add field: archived tasks that match what you're typing, to bring back instead of
/// adding a duplicate. ↓ picks one and Return restores it; without ↓, Return adds the new task as usual.
struct RestoreSuggestions: View {
    let tasks: [TaskItem]
    let highlighted: Int?
    let onPick: (TaskItem) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("In your archive")
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .padding(.bottom, 2)
            ForEach(Array(tasks.enumerated()), id: \.element.id) { index, task in
                Button { onPick(task) } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.uturn.backward").imageScale(.small).foregroundStyle(.secondary)
                        Text(task.title).lineLimit(1)
                        Spacer(minLength: 16)
                        if let date = task.archivedAt {
                            Text(date.formatted(.dateTime.month(.abbreviated).day()))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                    .background(index == highlighted ? Theme.accent.opacity(0.18) : .clear,
                                in: RoundedRectangle(cornerRadius: 5))
                }
                .buttonStyle(.plain)
                .help("Bring \u{201C}\(task.title)\u{201D} back to your list, open")
                .accessibilityLabel("Restore \(task.title)")
                .accessibilityAddTraits(index == highlighted ? .isSelected : [])
            }
            Text(highlighted == nil ? "↓ then Return to bring one back · Return adds a new task"
                                    : "Return to bring it back · Esc to close")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .padding(.horizontal, 8)
                .padding(.top, 4)
        }
        .font(.callout)
        .padding(5)
        .frame(minWidth: 220, maxWidth: 300, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.cardStroke))
        .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Archived tasks you could bring back")
    }
}

/// Review (the brief's Review, or Tasks ▸ Review Tasks…): one overdue or untouched task at a time, with
/// one key per decision, so each gets a real answer instead of all-or-nothing, and an overdue date gets
/// fixed instead of staying red. 1/2/3/0 set the priority on the way. Every change is its own undo step.
struct ReviewSheet: View {
    @EnvironmentObject private var store: TaskStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State var session: ReviewSession
    /// Keep was chosen on an overdue task, so the sheet asks for its new date.
    @State private var askingDate = false
    /// Pick… was chosen: a date field instead of the date buttons.
    @State private var picking = false
    @State private var pickedDate = ReviewSession.tomorrow()

    private static let decisions: [ReviewChoice] = [.today, .keep, .snooze, .done, .archive]
    private static let priorities: [Priority] = [.none, .low, .medium, .high]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            if let task = session.current(in: store.tasks) {
                ReviewCard(task: task, reason: ReviewSession.reason(for: task))
                    .id(task.id)
                    .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                                      removal: .move(edge: .leading).combined(with: .opacity)))
                if askingDate {
                    dateChoices(for: task)
                } else {
                    priorityRow(for: task)
                    buttons(for: task)
                }
            } else {
                finished
            }
        }
        .padding(20)
        // Narrower than the window's minimum (340 + margins), so the sheet is never clipped.
        .frame(width: 360)
        .onAppear { session.skipGone(in: store.tasks) }
        .onChange(of: session.position) { _, _ in
            askingDate = false
            picking = false
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Review")
                .font(.system(.title3, design: .serif).weight(.semibold))
            Spacer()
            if !session.isFinished {
                Text("\(session.position + 1) of \(session.count)")
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func isOverdue(_ task: TaskItem) -> Bool {
        task.deadline.map { $0 < Calendar.current.startOfDay(for: Date()) } ?? false
    }

    /// "Priority  None 0 · Low 1 · Medium 2 · High 3", the current one highlighted. Changing it doesn't
    /// move on: decide after.
    private func priorityRow(for task: TaskItem) -> some View {
        HStack(spacing: 6) {
            Text("Priority").foregroundStyle(.secondary)
            ForEach(Self.priorities) { p in
                Button { store.setPriority(p, for: task.id) } label: {
                    HStack(spacing: 3) {
                        Text(p == .none ? "None" : p.name)
                        Text("\(p.rawValue)").font(.caption2.monospaced()).foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(task.priority == p ? Theme.accent.opacity(0.16) : .clear, in: Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(KeyEquivalent(Character("\(p.rawValue)")), modifiers: [])
                .help("\(p == .none ? "No" : p.name) priority (\(p.rawValue))")
                .accessibilityLabel(p == .none ? "No priority" : "\(p.name) priority")
                .accessibilityAddTraits(task.priority == p ? .isSelected : [])
            }
        }
        .font(.caption)
    }

    private func buttons(for task: TaskItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 4) {
                ForEach(Self.decisions) { choice in decisionButton(choice, task) }
            }
            Text(footnote(for: task))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button("Skip") { choose(.skip, task) }
                    .keyboardShortcut(.rightArrow, modifiers: [])
                    .buttonStyle(.borderless)
                    .help("Decide later (→). It comes up again next time.")
                Button("Stop") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                    .buttonStyle(.borderless)
                    .help("End the review (Esc). What you decided stays decided.")
            }
        }
    }

    private func footnote(for task: TaskItem) -> String {
        let monday = ReviewSession.nextWeek().formatted(.dateTime.weekday(.wide).day().month(.abbreviated))
        return isOverdue(task)
            ? "Keep asks for a new date. Snooze brings it back \(monday), due that day."
            : "Keep leaves it as it is and asks again in \(StaleTasks.days) days. Snooze brings it back \(monday)."
    }

    /// Keep on an overdue task: Tomorrow, Next Week, Pick… or No Date, each recorded as a new date.
    private func dateChoices(for task: TaskItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("It's overdue. When is it due now?")
                .font(.callout)
            if picking {
                HStack {
                    DatePicker("New date", selection: $pickedDate, in: ReviewSession.tomorrow()...,
                               displayedComponents: .date)
                        .labelsHidden()
                        .datePickerStyle(.field)
                    Button("Set") { redate(task, to: pickedDate) }
                        .keyboardShortcut(.defaultAction)
                    Spacer()
                }
            } else {
                HStack(spacing: 4) {
                    dateButton("Tomorrow", key: "t") { redate(task, to: ReviewSession.tomorrow()) }
                    dateButton("Next Week", key: "w") { redate(task, to: ReviewSession.nextWeek()) }
                    dateButton("Pick…", key: "p") { picking = true }
                    dateButton("No Date", key: "n") { redate(task, to: nil) }
                }
            }
            HStack {
                Spacer()
                Button("Back") {
                    if picking { picking = false } else { askingDate = false }
                }
                .keyboardShortcut(.cancelAction)
                .buttonStyle(.borderless)
                .help("Back to the choices (Esc)")
            }
        }
    }

    private func dateButton(_ title: String, key: Character, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text(title)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(String(key).uppercased())
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 3)
        }
        .keyboardShortcut(KeyEquivalent(key), modifiers: [])
        .accessibilityLabel(title)
        .accessibilityHint("Key \(String(key).uppercased())")
    }

    /// "Today" over its key "T"; VoiceOver reads "Today, key T".
    private func decisionButton(_ choice: ReviewChoice, _ task: TaskItem) -> some View {
        Button { choose(choice, task) } label: {
            VStack(spacing: 2) {
                Text(choice.title)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(String(choice.key).uppercased())
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 3)
        }
        .keyboardShortcut(KeyEquivalent(choice.key), modifiers: [])
        .help(help(for: choice, overdue: isOverdue(task)))
        .accessibilityLabel(choice.title)
        .accessibilityHint(help(for: choice, overdue: isOverdue(task)))
    }

    private var finished: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(session.count == 1 ? "Reviewed the task" : "Reviewed all \(session.count)",
                  systemImage: "checkmark.circle")
                .font(.headline)
            Text(session.summary)
                .foregroundStyle(.secondary)
            Text("Each change is its own step, so \u{2318}Z in the list undoes them one at a time.")
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
        }
    }

    private func help(for choice: ReviewChoice, overdue: Bool) -> String {
        switch choice {
        case .today: "Make it due today (T)"
        case .keep: overdue ? "Keep it, with a new date (K)" : "Leave it on your list as it is; ask again in \(StaleTasks.days) days (K)"
        case .redate: "Give it a new date"
        case .snooze: overdue ? "Put it away until next Monday, when it comes back due that day (S)"
                              : "Put it away until next Monday, when it comes back by itself (S)"
        case .done: "Tick it off (D)"
        case .archive: "Park it in the archive; Restore brings it back (A)"
        case .skip: "Decide later (→)"
        }
    }

    private func choose(_ choice: ReviewChoice, _ task: TaskItem) {
        switch choice {
        case .today: store.dueToday(task.id)
        case .keep:
            if isOverdue(task) {
                pickedDate = ReviewSession.tomorrow()
                askingDate = true
                return
            }
            store.keep([task.id])
        case .redate: return
        case .snooze: store.snooze([task.id], until: ReviewSession.nextWeek())
        case .done: store.toggle([task.id])
        case .archive: store.archive([task.id])
        case .skip: break
        }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
            session.record(choice, tasks: store.tasks)
        }
    }

    private func redate(_ task: TaskItem, to day: Date?) {
        store.setDeadline(day, for: task.id)
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
            session.record(.redate, tasks: store.tasks)
        }
    }
}

/// One task in the review: its priority, title, category and tags, deadline, age and note.
private struct ReviewCard: View {
    let task: TaskItem
    /// "Overdue since Oct 23 (41 days)": why it's in the review.
    let reason: String

    private var ageText: String {
        var text = "Added " + task.createdAt.formatted(.relative(presentation: .named))
        if let touched = task.touchedAt, touched > task.createdAt {
            text += " · last changed " + touched.formatted(.relative(presentation: .named))
        }
        return text
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            PriorityBar(priority: task.priority)
                .frame(height: 22)
            VStack(alignment: .leading, spacing: 6) {
                Text(task.title)
                    .font(.title3)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    if !task.tags.isEmpty { TagChips(tags: task.tags) }
                    if let deadline = task.deadline { DeadlineLabel(deadline: deadline, isDone: false) }
                    if task.priority != .none {
                        Text("\(task.priority.name) priority")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Text(reason)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Theme.terracotta)
                Text(ageText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let notes = task.notes {
                    Text(notes)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.cardRadius))
        .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius).stroke(Theme.cardStroke))
        .accessibilityElement(children: .combine)
    }
}

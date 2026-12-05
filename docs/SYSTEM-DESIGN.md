# Super Simple Todo — System Design

A friendly single-window Mac checklist: one list, sorted by priority, with optional tags and deadlines on each task, and at most one category per task (a tag with a colour: Work, Learning, Home, Health, Purchases, Fun, Hobbies, People, or your own). You add tasks, tick them off, and archive the finished ones or any that aren't for now, bringing them back when they're relevant again. A Calendar tab shows deadlines by month, and an Activity tab charts what you've done over time.

## Architecture

```mermaid
flowchart LR
    User((You)) -->|type, tick, rename, filter, delete| TV[Tasks tab<br/>TasksView]
    User -->|browse, edit, delete history| AV[Activity tab<br/>ActivityView]
    User -->|pick a day, tick| CV[Calendar tab<br/>CalendarView]
    CV -->|toggle| TS
    TS -->|"tasks(dueOn:) + completions(on:)"| CV
    User -->|"menu shortcuts ⌘N ⌘0–⌘3 ⌥⌘1–⌥⌘3 ⇧⌘⌫"| App[SuperSimpleTodoApp<br/>commands]
    App -->|notifications| TV
    User -->|⌘,| SV[SettingsView<br/>Settings window]
    TV -->|add / rename / toggle / setPriority / setDeadline / toggleTag / delete / archiveDone| TS[TaskStore<br/>ObservableObject]
    TV -->|"archive / restore (archive screen, nudge, add-field offer)"| TS
    TV -->|"ArchiveSearch / StaleTasks"| AR[Archive.swift]
    AV -->|updateEvent / deleteEvents| TS
    SV -->|"tags, setCategoryColor, clearHistory"| TS
    App -->|"File ▸ Export… / Import…"| BP[BackupPanels<br/>NSSavePanel / NSOpenPanel]
    BP -->|"backup() / importBackup(_:mode:)"| TS
    BP <-->|"Backup.encoded() / Backup.decode"| BF[(export .json)]
    TS <-->|"snapshot per change (⌘Z / ⇧⌘Z)"| UM[Window UndoManager]
    TS -->|"@Published tasks (sorted) + tags"| TV
    TS -->|"@Published events"| AV
    TS -->|"save after every change (snapshot)"| FS[FileSaver<br/>background queue]
    FS -->|write| TJ[(Tasks.json)]
    FS -->|write| AJ[(Activity.json)]
    FS -->|write| SJ[(Tags.json)]
    FS -->|write| CJ[(Categories.json)]
    FS -->|"failed → saveProblem"| AD
    AD -->|"backUpIfNeeded (once a day)"| FS
    FS -->|"DailyBackup (newest 14)"| BK[(Backups/*.json)]
    TV -->|"Review (ReviewSession)"| RS[Review.swift / ReviewSheet]
    RS -->|"dueToday / keep / snooze / toggle / archive"| TS
    TJ & AJ & SJ & CJ -->|load on launch| TS
    TS -->|"categories → environment(categoryColors)"| TV
    AV -->|"categoryBalance (Categories.swift)"| CB[CategoryBalanceBar]
    SV -->|hideDoneTasks| UD[(UserDefaults)]
    AV -->|activityDays| UD
    UD -->|"@AppStorage"| TV
    AD[AppDelegate<br/>QuickAdd.swift] -->|owns| TS
    AD -->|"wakeSnoozed (launch, each minute, on activate)"| TS
    AD -->|"Reminders.reschedule (after changes, hourly)"| UN[(macOS notifications)]
    AD -->|"⌃⌥Space"| QA[QuickAddPanel] -->|add| TS
    MB[MenuBarPanel] -->|add / toggle| TS
    TV -->|"Brief.needsYou / planPrompt"| BR[Brief.swift]
    TV -->|"Plan my day / Ask Claude (opened only on click)"| CL[(Claude app or claude.ai)]
    AD -->|"CalendarSyncer.sync (1 s after changes, if on)"| EK[(Apple Calendar: own calendar)]
    AD -->|"WidgetBridge.update (after changes, each minute)"| WF[(Widget/Snapshot.json)]
    WF --> WG[Todo Widget.appex] -->|"tick"| WT[(Widget/Ticks.json)] -->|"folder watcher: applyTicks"| AD
    SI[Siri / Shortcuts / Spotlight] -->|"AddTaskIntent / DueTodayIntent (IntentsBridge.store)"| TS
```

## Components

| Component | File | Job |
|---|---|---|
| `SuperSimpleTodoApp` | `Super Simple Todo/SuperSimpleTodoApp.swift` | App entry point. Owns the one `TaskStore`, declares the main window, the Settings scene (⌘,) and the menu commands: File ▸ New Task (⌘N), Export… and Import…, View ▸ Tasks/Calendar/Activity (⌥⌘1/⌥⌘2/⌥⌘3), View ▸ Archive (⇧⌘A), Tasks ▸ Priority (⌘0–⌘3, for the selected tasks), Archive Selected (⌃⌘A) and Archive Done (⇧⌘⌫). The commands reach the views through notifications. |
| `ContentView` | `Super Simple Todo/ContentView.swift` | The "Tasks \| Calendar \| Activity" tab switcher. It hands the window's `UndoManager` to the store. |
| `TasksView`, `GreetingHeader`, `ProgressRing`, `AddTaskField`, `TaskRow`, `DeadlineLabel`, `DeadlinePicker`, `TagChips`, `PriorityKey`, `EmptyState` | `Super Simple Todo/ContentView.swift` | The list screen: a time-of-day greeting with a friendly progress line and a ring; a rounded add field; a quiet color key; `#` tag suggestions under the add field (`TagSuggestions`); an optional "Showing [tag ×]" bar with a removable `FilterToken`; and selectable card rows (colored tick circle that springs into a check, title or rename field, deadline label, clickable tags). Kind empty states cover a new list, all done, and an empty filter. A brief "All done — nice work!" appears when the last task is ticked. Right-click ▸ Deadline offers Today, Tomorrow, In a Week, Pick a Date… (a calendar sheet) and Remove. Keys: ⌫ deletes, Space ticks, Return renames (or goes to the add field with nothing selected), ↑↓ move (↓ from the add field enters the list, ↑ from the top leaves it). The selection follows the list: when the selected tasks are deleted or hidden, the next task is selected (`ListNavigation` in `KeyboardControl.swift`). Each card is one VoiceOver element: title, then done state, priority, tags, deadline and link, with tick, rename, next-step and tag actions. Right-click works on one task (Rename, Priority ▸, Tags ▸, Archive, Delete) or several (Tick or Untick, Archive, Delete). Double-click renames. Footer: **Archived N** (switches the tab to the archive screen and back), Archive Done, Settings gear. The archive screen has a title, a search field and the archived tasks as cards; Return restores, ⌫ deletes for good, Esc clears the search then goes back. |
| `ArchiveSearch`, `StaleTasks` | `Super Simple Todo/Archive.swift` | Finding archived tasks (word-start matching over title and tags, ignoring case and accents; the archive's order; the add field's offer after three letters, skipping `#`, `!`, `@` words and links) and the untouched-task rule (open, on the list, last active 30+ days ago; its one-line title summary). No SwiftUI, so it is unit-tested directly. |
| `ArchiveRow`, `RestoreSuggestions` | `Super Simple Todo/ArchiveViews.swift` | An archived task's card (↺ restore button, title, "Archived 2 weeks ago" or "Done · archived …", tags); and the "In your archive" list under the add field. |
| `TagFilter`, `TagAutocomplete` | `Super Simple Todo/TagFilter.swift` | The list's tag filter (toggle, clear, forget a deleted tag, apply with Hide done) and the add field's autocomplete: finding the `#word` being typed, counting each tag's uses, ranking (most used first, then tag order), matching (name starts first, then a later word) and replacing the `#word` with the chosen tag. No SwiftUI, so it is unit-tested directly. |
| `CalendarView`, `MonthGrid`, `DayCell` | `Super Simple Todo/CalendarView.swift` | Month header with Today and ‹ › (or a sideways swipe). A 7-column grid starting on the system's first weekday; each day shows up to three dots in the due tasks' priority colors (grey when done) and a green check if something was finished. Clicking a day lists its due tasks (tickable) and its completions from the activity log. |
| `Theme` | `Super Simple Todo/Theme.swift` | The warm background, hairline, the one muted blue accent and the terracotta (High priority, Overdue), each with its own light and dark shade. |
| `EditorialHeader`, `MorningBrief`, `SearchField`, `PriorityBar`, `RowBackground`, `NoteEditor`, `OpeningAnimation` | `Super Simple Todo/ContentView.swift` | The serif date heading with "Good morning · 2 of 9 done" and a search button; the "Needs you today" brief (summary with the untouched count, Show just these, Review, Plan my day, ×); the ⌘F field; the thin priority bar at a row's left; the row's selection wash; the note sheet; the once-per-launch reveal. |
| `Brief` | `Super Simple Todo/Brief.swift` | What needs you today (overdue, due today, High), its one-line summary, and the Plan my day message. No SwiftUI, so it is unit-tested directly. |
| `Reminders` | `Super Simple Todo/Reminders.swift` | Deadline notifications: what each day's says (`digest`), when they fire (`fireDates`), asking permission, and replacing the scheduled ones (`UNUserNotificationCenter`). |
| `AppDelegate`, `Prefs`, `GlobalHotKey`, `QuickAddPanel`, `QuickAddView`, `MenuBarPanel` | `Super Simple Todo/QuickAdd.swift` | Owns the store and the jobs that run with the window closed: waking snoozed tasks, rescheduling reminders, syncing Calendar, feeding the widget and applying its ticks, the ⌃⌥Space hot key (Carbon `RegisterEventHotKey`, no Accessibility permission) and its floating panel, and the menu bar panel. `Prefs` names every preference key. |
| `ActivityView`, `EventRow`, `EventEditor`, `ActivityLegend` | `Super Simple Todo/ActivityView.swift` | A "Completed today · this week" line, a stacked bar chart of actions per day (7, 14 or 30 days), a legend, a hover tooltip per day, and a selectable timeline of every action, newest first, under plain day-header rows. ⌫ deletes selected entries; right-click or double-click opens `EventEditor` (task title, action, new priority, date and time, tags). |
| `SettingsView` | `Super Simple Todo/SettingsView.swift` | All preferences in one place: **Hide done tasks**, **Calendar** (on/off with confirmation, Where, status), the **Tags and Categories** list (add, rename, delete, drag to reorder, and a colour dot per tag that makes it a category, changes its colour or makes it plain) and **History** (entry count, Clear History… with a confirmation). |
| `CategorySuggest`, `CategoryChip` | `Super Simple Todo/CategorySuggest.swift`, `ContentView.swift` | The add field's quiet category suggestion: learned word→category counts from your own tasks (weight 3) plus starter prefix hints (weight 1); a tie, no telling word or an already-typed category gives none. The chip after the field shows it; Tab accepts, Esc hides it for that text. No SwiftUI in the rules, so they're unit-tested directly. |
| `CalendarSync`, `CalendarWriter`, `EventKitCalendar`, `CalendarSyncer`, `CalendarSettingsSection` | `Super Simple Todo/CalendarSync.swift`, `SettingsView.swift` | Deadlines in Apple Calendar. `CalendarSync` works out the events there should be (open tasks on the list with a deadline) and syncs them against the stored task→event map through the `CalendarWriter` protocol (a fake one in tests). `EventKitCalendar` is the real one: the app's own calendar "Super Simple Todo" (made in On My Mac or the chosen account), all-day events. `CalendarSyncer` holds the on/off, place and map in UserDefaults, asks for access, reports status and problems, and removes the calendar. |
| `AddTaskIntent`, `DueTodayIntent`, `TodoShortcuts`, `IntentText`, `IntentsBridge` | `Super Simple Todo/TaskIntents.swift` | Siri / Shortcuts / Spotlight. The intents run in the app (started in the background if needed) on the app delegate's store (`IntentsBridge.store`, set at launch). `IntentText` works out what they say, so it's unit-tested without the system. |
| `WidgetBridge`, `WidgetSnapshot`, `WidgetTicks` | `Super Simple Todo/WidgetBridge.swift`, `Shared/WidgetSnapshot.swift` | The app side of the widget: writes `Widget/Snapshot.json` when what it holds changes and asks WidgetKit to reload; applies `Widget/Ticks.json` (open tasks only, one undo step) from a folder watcher, the minute timer and launch. `WidgetSnapshot` (built into both) holds the items, what needs you on a day and the summary. |
| `TodoWidgets`, `NeedsYouProvider`, `NeedsYouWidgetView`, `TickTaskIntent` | `Widget/TodoWidget.swift`, `Shared/WidgetViews.swift` | The widget extension: reads the snapshot (from the real home folder; its own sandbox home differs), a timeline of now and midnight, the small/medium/large views, and the tick button's intent, which writes the tick and drops the item from the snapshot at once. |
| `CategoryColor`, `Categories`, `categoryBalance`, `CategoryShare` | `Super Simple Todo/Categories.swift` | The seven category colours (light and dark shades, plus a ready-coloured dot for menu labels), the starter set and the old-tag folds, the `categoryColors` environment value that lets any `TagChips` tint a category, and the per-category count of completions in a range that Activity draws. |
| `CategoryBalanceBar`, `FlowLayout` | `Super Simple Todo/ActivityView.swift` | Activity's "Ticked off by category" bar: one capsule split by count, then a wrapping legend naming each category and its count, so colour is never the only cue. Clicking a segment or name shows that category's tasks (also a VoiceOver action). |
| `TaskStore` | `Super Simple Todo/TaskStore.swift` | The only place tasks, tags and history change. Every change runs through `change(_:_:)`, which snapshots the state, applies the change, registers an undo step and hands a copy to `FileSaver`. It also parses `#tag` and `!` markers, sorts and filters, records one event per action, publishes `saveProblem` when a write fails, writes the daily backup (`backUpIfNeeded`) and gives existing data the starter categories added later (`addLaterCategories`, once per data folder). |
| `FileSaver`, `DailyBackup` | `Super Simple Todo/Saving.swift` | One serial background queue for every file write. Saves coalesce: a write still waiting its turn is replaced by the newer state. `flush()` waits for the queue (before quitting, before a store reads the files, in tests). `DailyBackup` names the daily copies (`Super Simple Todo yyyy-MM-dd.json`), recognises only that exact pattern, writes one per day and keeps the newest 14. No SwiftUI, so it is unit-tested directly. |
| `ReviewChoice`, `ReviewSession` | `Super Simple Todo/Review.swift` | Reviewing overdue and untouched tasks one at a time: the decisions (incl. New Date) with their keys and words, the candidates (overdue first, longest overdue first, then untouched, oldest first) and each one's reason, the session (the tasks fixed at the start; position; tally; skipping tasks that left the list meanwhile), its summary line, and next Monday for Snooze (shared with right-click ▸ Snooze). No SwiftUI, so it is unit-tested directly. |
| `ReviewSheet`, `ReviewCard` | `Super Simple Todo/ArchiveViews.swift` | The review sheet: "3 of 8", the task as a card with why it's there ("Overdue since Oct 23 (41 days)" or "Untouched since …"), priority bar, title, category and tags, deadline and note; a priority row (None 0, Low 1, Medium 2, High 3); five decision buttons with their keys (T, K, S, D, A), Skip (→) and Stop (Esc); on an overdue task, Keep swaps them for date choices (Tomorrow T, Next Week W, Pick… P, No Date N, Back Esc); and a summary at the end. |
| `Backup`, `BackupError`, `ImportMode`, `ImportSummary` | `Super Simple Todo/Backup.swift` | The export file: its format name and version, encoding (dates with milliseconds) and checked decoding, which refuses invalid JSON, other JSON, files from a newer version and damaged files with a message naming the problem (e.g. "tasks[0].title is missing."). No AppKit, so it is unit-tested directly. |
| `BackupPanels` | `Super Simple Todo/BackupPanels.swift` | File ▸ Export… (an `NSSavePanel`, default name "Super Simple Todo <date>.json") and File ▸ Import… (an `NSOpenPanel` for JSON, then a Merge / Replace / Cancel alert, then a summary of what was added and skipped). Errors appear as alerts and import nothing. |
| `TaskItem`, `Priority`, `Repeat` | `Super Simple Todo/TaskItem.swift` | One task (id, title, done flag, priority, tags, deadline, link, created date, `archivedAt`, `touchedAt`, `repeat`, `snoozedUntil` and `notes`), the four priority levels, and the repeat rules with their next-day arithmetic. Files from the sections version are upgraded by `TaskStore` (see **Upgrading from sections**). |
| App icon | `Super Simple Todo/Assets.xcassets/AppIcon.appiconset`, drawn by `tools/MakeIcon.swift` | A white checklist tile with a ticked red task, then orange and blue ones, echoing the priority colors. The script draws the 1024 px master with Core Graphics; the 16–512 pt sizes are scaled from it with `sips`. |
| `ActivityEvent`, `dailyCounts`, `completedCounts` | `Super Simple Todo/ActivityEvent.swift` | One logged action (date, kind, task title, optional detail, tags at the time; all editable except the id), the per-day counts the chart draws, and the today and this-week completion counts. |
| Scripts | `tools/install.sh`, `tools/screenshots.sh` | `install.sh` builds a Release copy and puts it in /Applications. `screenshots.sh` retakes the README images from a separate test copy (its own app ID) running on generated sample data. |

## Tags

- **Starting tags:** Daily, Fitness, Work, Study, offered in the right-click menu. They're created the first time the app runs without a `Tags.json`. When upgrading from the sections version, the old section names are used instead.
- **Tagging while typing:** add one or more `#name` words anywhere, e.g. `Run 5k #fitness #daily !!`. A tag matches an existing one ignoring case. An unknown tag is created on the spot: `#deep-work` becomes "Deep work". A tag must start with a letter, so "#1" and "C#" stay part of the title.
- **Tagging later:** right-click ▸ Tags ▸ tick or untick any tag, or choose **New Tag…** to type a new one. Renaming a task and typing `#name` also adds that tag.
- **Suggestions:** typing `#` in the add field opens a small list of known tags under it, most used first (with each tag's task count), narrowed as you type. ↑↓ pick, Tab or Return accepts (it types `#deep-work ` for "Deep work"), Esc closes it, and clicking a row accepts it. Return adds the task as usual once the tag is typed in full. It reads the `#word` at the end of the text, since a SwiftUI text field doesn't expose the cursor.
- **Filtering:** click any tag chip on a task to show only tasks with that tag. A "Showing [tag ×]" token appears above the list; click its ×, click the same tag again, or press Esc (in the list or the add field) to show everything. The filter clears itself if that tag is deleted.
- **Managing tags:** Settings (⌘,) ▸ Tags lets you add, rename (every task updates), delete (removed from every task) and drag to reorder.
- **The list:** one flat list (open tasks first, then by priority), with no grouping. Each task shows its tags as small grey labels after the title.
- **Activity:** each timeline row shows the task's tags at the time of the action.

## Categories (2026-11-30)

- **What one is:** a tag with a colour. Nothing else changes about it: `#health` still types it, clicking its label filters by it, and Settings renames, reorders or deletes it like any tag. Colours live in `Categories.json` (tag name → colour key); `Tags.json` keeps the order.
- **One per task:** the first category typed in a new task wins and later ones are dropped (`Run with Sam #health #people` → Health). Renaming with a category, right-click ▸ Category, or ticking a category in a menu replaces the one the task had. The category is kept first in the task's `tags`, and `TagChips` shows categories first, tinted; plain tags stay grey.
- **Starter set and folds:** the first launch with no `Categories.json` adds Work (blue), Learning (indigo), Home (teal), Health (green), Fun (amber), Hobbies (rose) and People (plum) ahead of the other tags. The old starter tags fold in: Fitness becomes Health and Study becomes Learning, on tasks and in history, unless that name is already a tag. A same-name tag (Work) simply gains its colour. Daily stays plain. This runs once: the file is saved straight away, and an empty `{}` (after Delete All) doesn't bring the starters back.
- **Labels:** a category label is tinted over a solid card-coloured capsule, so its contrast doesn't depend on the row behind it (selected rows are blue), and it never truncates. In a row, the labels and date take their full width before the title; a long title wraps.
- **Colours by similarity:** blues for obligations (Work, Learning, Home), green for Health, warm tones for free time (Fun, Hobbies, People). Checked with a script: every label's text reads at 4.5:1 or better on its own tinted chip in light and dark mode, and the closest pair (blue and indigo, the same family on purpose) is about 10 CIEDE2000 apart. No category uses terracotta, which stays for High priority and Overdue.
- **Acting on several, picking, jumping (2026-11-30, second pass):** right-click on several selected tasks ▸ **Category for N Tasks** sets one category (or None) on all of them as one undo step. The `#` suggestions show a category's colour dot instead of `#`. Clicking a segment or legend entry in Activity's balance bar posts `showCategory`; the window switches to Tasks, leaves the archive and search, and `TagFilter.show` filters to that category (unlike `toggle`, a second click keeps it). "No category" isn't clickable, since the filter is by tag.
- **Purchases (2026-12-02):** an eighth starter category in its own olive family (errands and money: neither a duty like the blues nor free time like the warm tones), between Health and Fun. Light #5E6420 and dark #BFC27A read at 5.0:1 and 5.5:1 on the chip; it is 10.1 CIEDE2000 from green and 13.4 from amber, as far apart as the closest existing pair (blue and indigo, 10.2). Existing data gets it once through `Categories.addedLater`: a plain tag of that name is coloured, otherwise the tag is added after the other categories. The store remembers per data folder (`offeredCategories:<folder>` in its preferences) that it was offered, so deleting Purchases keeps it gone, and data with no categories (after Delete All) is left alone.
- **Balance:** Activity counts `completed` events in the chosen 7/14/30 days, under the first tag on the event that is a category now; the rest are "No category". Each tick counts, so a repeating task counts every time; a later untick doesn't subtract (the same rule as "Completed today · this week").
- **Renaming a tag now renames it in history too,** so the balance keeps counting old completions under the renamed category. Deleting a tag still leaves history alone.

## Deadlines

- **What a deadline is:** a calendar day (no time) on a task, or none. Any time on that day counts as the day.
- **Setting one:** type `@today`, `@tomorrow`, `@fri`, `@oct30`, `@30oct`, `@10/30` or `@2026-10-30` while adding or renaming a task, or use right-click ▸ Deadline. A weekday means the next one, today included. A month and day that have already passed this year mean next year. Impossible dates like `@feb30`, and other `@` words like email addresses, stay in the title.
- **In the list:** a small label reads "Today", "Tomorrow", a weekday within the next week, or a short date. Open tasks past their day show a red "Overdue". Deadlines don't change the sort.
- **Calendar:** dots per day, and the selected day's due and finished tasks.
- **Not logged in Activity:** setting or clearing a deadline isn't one of the five recorded actions, so the chart's colors stay the same.

## Next steps

- **A task's link:** a task can carry one web address. It comes from typing or pasting `https://…` or `www.…` into a task (the first address is taken out of the title), or from right-click ▸ Add Link… / Edit Link… (where a bare `site.com/page` also works). It shows under the title as "↗ Open site.com" and is saved as the `link` field.
- **Ask Claude:** tasks without a link, while open, show "✦ Ask Claude how to start" under the title once the pointer has rested on them for about half a second, or while they're selected. The delay stops rows flickering as the pointer sweeps past. The link carries a short prompt: the task's title, its deadline if any, and a request for the first concrete step. When the Claude desktop app is installed (it registers `claude://`), the link is `claude://claude.ai/new?q=…`, which the app opens as a new chat with the prompt in the message box. Otherwise it's `https://claude.ai/new?q=…` in the browser. Nothing leaves the Mac until it's clicked, and the message isn't sent until you press send there.
- **Kept simple on purpose:** no API key, no network calls from the app, no AI-written suggestions stored in the list.

## Archive

- **What it is:** a place for tasks that aren't for now, and for finished ones. An archived task is the same task with an `archivedAt` date. It keeps its tags, priority, deadline and link, and it stays in `Tasks.json`. It isn't on the list, in the calendar, in the greeting's count or in the tag suggestions' counts.
- **Getting in:** right-click ▸ Archive or ⌃⌘A on selected tasks; **Archive Done** (⇧⌘⌫, which replaced Clear Done on 2026-11-14) for every finished task; or Review's Archive (A).
- **Untouched (stale), defined:** an open task on the list whose last activity was 30 or more calendar days ago (`StaleTasks.days`). Last activity is the later of `createdAt` and `touchedAt`. `touchedAt` is set by a rename, priority change, deadline or link change, a tag change, a tick or untick, and a restore. Done and archived tasks never count.
- **Where untouched tasks show:** in the morning brief's count ("· 2 untouched") and in Review. The separate untouched bar, its Archive Them and Not Now, and the `dismissedStaleTasks` preference were removed on 2026-12-04. Nothing is archived automatically.
- **Getting out:** the archive screen (Archived N, or ⇧⌘A), with search; or the add field's offer. A restored task comes back open (a finished one is unticked, logged as **Unticked**), with `touchedAt` set to now so it isn't flagged as untouched straight away.
- **Search, defined:** every typed word must be the start of a word in the title or a tag, ignoring case and accents, so `ren pass` finds "Renew passport" but `assport` doesn't. The add field only offers matches once the title words total three letters or more, shows at most three, newest archived first, and only while no `#` tag suggestions are showing.
- **Deleting:** ⌫ in the archive deletes for good, logged as **Deleted** and undoable with ⌘Z.

## Look and feel

Revamped on 2026-11-30 to the "Editorial list" direction (mockup B), because the card look was too colourful, too dense and generic.
- **Editorial:** today's date as a serif heading (New York, the system serif; Newsreader would need bundling), a quiet line under it ("Good morning · 2 of 9 done"), hairline rows instead of cards, an underlined add field, and tags as plain grey words.
- **Colour only where it means something:** one muted blue accent (links, selection, focus, Medium priority) and terracotta for High priority and Overdue. The tick circle is grey; done is a blue check. The colour key line and the progress ring are gone.
- **Motion:** a once-per-launch reveal (the icon springs in, then the content eases up; about 0.7 s, clicks and typing work throughout), the tick circle springs into a check, rows ease into place, and "All done" appears briefly when the last task is ticked. With Reduce Motion on, the reveal is a plain fade and the rest happen without animation.

## Priorities and colors

| Bar at the row's left | Priority | How to set it |
|---|---|---|
| Terracotta | High | End a new task with ` !!!`, or right-click ▸ Priority ▸ High |
| Blue | Medium | ` !!` or right-click |
| Pale blue | Low | ` !` or right-click |
| None | None | The default; right-click ▸ Priority ▸ None |

The exclamation marks must be a separate word, so "Wow!" stays a plain task. Typing only markers (e.g. "!!!") keeps the text as the title. The list puts open tasks first and done ones at the bottom. Within each group it sorts High → None, then by the order tasks were added. Hovering the bar names its priority, and the add field's tooltip spells out the colours. VoiceOver reads the priority too, so color is never the only cue.

The Activity chart uses a separate, validated palette, one color per action: Added (blue), Completed (orange), Deleted (aqua), Unticked (yellow), Priority changed (pink). It was checked for color-blind separation in light and dark mode. Each color has its own light and dark shade. Its own legend and the text timeline carry the labels, because three of the light-mode colors are low-contrast against the background.

## Needs you today, reminders and Plan my day

These follow Claude Duet's ideas (it comes to you first, sends a morning brief, and shows what needs you), but by fixed rules on this Mac, with no AI and no network.
- **Needs you, defined:** open tasks on the list that are overdue, due today, or High priority, in that order (`Brief.needsYou`).
- **The brief:** a quiet block under the heading on the first open each day. **Show just these** narrows the list to those tasks (Esc or Show everything clears it). × hides it until tomorrow (`briefClosedDay`). With nothing needing you, there's no brief.
- **Reminders:** off until Settings ▸ Reminders is turned on, which is when macOS asks for permission. One notification a day at the chosen time (default 9:00), only on days with something due or overdue, e.g. "2 due today · 1 overdue" / "Pay rent, Run 5k and 1 more". The next 7 days are rescheduled 0.5 s after any change, when settings change, and hourly.
- **Plan my day:** the brief's button or ⇧⌘P opens a new Claude chat (the app, else claude.ai) with up to 15 open tasks, needs-you first, each with priority, deadline and tags, and a request for an order and a first step. Notes are left out. Nothing is sent until you press send.

## Repeating, snoozing, notes and search

- **Repeating:** `@daily`, `@weekdays`, `@weekly`, `@monthly` or right-click ▸ Repeat. A repeating task always has a day (today if none was given). Ticking it logs **Completed** and puts it straight back, open, due one step after its old day, moved forward until it's today or later (`Repeat.nextDeadline`). ⌘Z puts the old day back.
- **Snoozing:** right-click ▸ Snooze ▸ Tomorrow / Next Week (next Monday) / Next Month (the 1st) / Pick a Date…. The task is archived with `snoozedUntil`. `wakeSnoozed` brings it back open (with `touchedAt` set) on that day: at launch, every minute, and when the app becomes active. Waking isn't an undo step and isn't logged. Restoring or archiving by hand clears the date.
- **Notes:** right-click ▸ Add Note… opens a sheet. The note shows as one grey line under the title, and a click opens the rest. Blank removes it.
- **Search (⌘F):** a field above the list that narrows it by the archive's word-start rule over title, tags and notes. Esc clears it, then the focus, then the tag filter.

## Review, overdue dates, backups and saving (2026-12-02)

Chosen from the owner's own data: all 8 tasks untouched for 30+ days had been dismissed with Not Now (nothing was ever archived), 5 of 14 open tasks were overdue, nothing backed the data up, and every change was written on the main thread.
- **Review** (as built on 12-02; see 2026-12-04 below for overdue tasks, priority keys and the brief): Review on the untouched bar, or Tasks ▸ Review Untouched Tasks…, opened a sheet over every untouched task (`StaleTasks.find`, including ones Not Now hid), oldest first. One key decides each: **T** Today (due today and touched, `dueToday`), **K** Keep (touched only, so the 30-day clock restarts, `keep`), **S** Snooze (until next Monday), **D** Done, **A** Archive; **→** skips and **Esc** stops. Each decision is its own undo step (⌘Z in the list). A task that leaves the list meanwhile is skipped. The end shows a tally, e.g. "2 for today · 3 kept · 1 snoozed".
- **Overdue, in place:** an open task's red "Overdue" label is a menu: Today, Tomorrow, In a Week, Pick a Date…, Remove Deadline (the right-click Deadline items, one undo step each). Other date labels stay plain text. A row is one VoiceOver element, so an overdue row also offers Move Deadline to Today, Move Deadline to Tomorrow and Remove Deadline as VoiceOver actions.
- **Saving in the background:** `change` copies the four arrays (cheap: Swift arrays are copy-on-write) and hands them to `FileSaver`, which encodes and writes them on a serial queue. If writes pile up, only the newest state is written. The app waits for the queue when it quits and before a store reads the files. Measured in two test runs with the old and new paths side by side (31 priority changes each, median main-thread time): at the owner's size, 22 tasks, 9.1–16.6 ms before and 0.63–0.89 ms after; at 1,000 tasks and 5,114 events, 191–230 ms before (a visible stutter) and 6.8–7.3 ms after. The Mac was heavily loaded during both runs (load average near 300 on 16 cores), which inflates every figure; the ratio, about 15–30 times less main-thread work, is what carries over.
- **When a save fails** (disk full, folder locked): the change stays in the window, an alert says so once with Try Again, Export… and Later, and the footer shows a terracotta **Not saved** (click to retry) until a save succeeds. Each new change tries again. Before, the failure went only to the system log.
- **Daily backups:** once per calendar day the app runs (at launch, then checked each minute and on becoming active), the Export file goes to `Backups/Super Simple Todo yyyy-MM-dd.json` next to the data, on the same queue as saves. The newest 14 are kept; only files with exactly that name are ever deleted. An empty store isn't backed up, so Delete All can't push good copies out. Settings ▸ Your Data shows the latest, with **Show Backups** and **Restore…** (File ▸ Import…'s panel opened on Backups, then Merge or Replace, undoable). Delete All Data also deletes the backups, and its confirmation says so.

## Review dates, category suggestion, Calendar, Siri and the widget (2026-12-04)

Chosen from the owner's own data: 3 overdue tasks (18, 39 and 41 days) were all kept in Review without a new date; 9 of 10 completions had no category; activity on only 14 of 58 days (so the list should reach them where they already look: the desktop, Calendar, Siri); priority changes come in bursts.
- **One place for what needs you:** the untouched bar folded into the morning brief. The brief shows when anything is urgent or untouched; Review sits in its row; Tasks ▸ Review Tasks… is disabled when there's nothing to review.
- **Review handles dates:** overdue tasks come first. Keep on one asks for a new date (Tomorrow, Next Week, Pick…, No Date), recorded as "New Date" in the tally. 1/2/3/0 set priority on the card without moving on. Snoozing moves a deadline earlier than the wake day to the wake day, so a snoozed task can't wake up overdue.
- **Category suggestion:** fixed rules, no AI and no network (see Components). It only offers; the hints are a guess at common wording and lose to your own habits as soon as they disagree.
- **Calendar:** one-way. The app owns one calendar and only ever writes, updates or deletes events it made (tracked by event ID), so nothing else in Calendar is touched. The map is written to UserDefaults only when it changes, and Settings triggers a sync directly instead of observing defaults, so there's no feedback loop. An event deleted in Calendar comes back while its task still has a deadline. Sync runs 1 s after the last change.
- **Siri / Shortcuts / Spotlight:** App Intents with ready phrases; no setup and no extension. Add a Task goes through the add field's parser and answers with what the task became.
- **Widget:** a WidgetKit extension (required to be sandboxed). It can't read the app's data, so the app writes a small snapshot for it (titles, priority, deadline day, category and colour; never notes or links) in `Widget/` beside the data, and the extension gets one temporary-exception entitlement: read-write to that folder only. Ticks travel back the same way. The snapshot holds the next 7 days so the midnight timeline entry can move tasks to "Overdue" and "Today" without the app running.

## Menu bar and Quick Add

- **Menu bar:** a checklist icon (Settings can hide it) opens a panel with an add field and the needs-you tasks, which you can tick there.
- **Quick Add (⌃⌥Space):** a floating, non-activating panel over whatever app is in front. Return adds the task (same `#`, `!`, `@` rules) and closes it; Esc or clicking away closes it. It uses Carbon's `RegisterEventHotKey`, so it needs no Accessibility permission. If another app already owns the shortcut, registration fails quietly (logged).

## Privacy and threat model

- **What's stored:** tasks (with notes), tags, categories and history in four JSON files in `~/Library/Application Support/Super Simple Todo/`, plus up to 14 daily copies of them in its `Backups` folder, readable by your user account only (normal file permissions). Preferences in UserDefaults. Nothing is encrypted at rest beyond FileVault; notes may hold personal detail, so Settings says where they live.
- **What leaves the Mac:** nothing, unless you click Ask Claude or Plan my day, which open Claude with task titles, priorities, deadlines and tags in the message box (never notes). You choose whether to send. Notifications are scheduled with macOS on this Mac. If you turn on Calendar and choose an iCloud (or other) account under Where, the titles and days of open tasks with deadlines sync through that account like any calendar event; On My Mac, the default, stays local.
- **Calendar:** only with your consent (macOS's Calendar prompt, after you turn it on). The app has full Calendar access once granted (macOS offers no narrower "own calendar only" level for a sync that updates and deletes), but it only touches the calendar it made, by ID, and its events. Turning sync off or Delete All Data removes that calendar.
- **Widget snapshot:** a second, smaller copy of open task titles, in `Widget/` beside the data, readable by your user account like the rest. The widget extension is sandboxed and can touch only that folder. A tick file is just task IDs; the app applies a tick only to an open task it has, so a stray file can at most tick tasks off (undoable).
- **Siri:** what you say is handled by macOS's speech services as for any app's Siri action; the app gets the text, adds the task on this Mac and replies. What's Due Today reads titles aloud, so mind who's listening.
- **Who could read or change it:** anything running as your user can read the files; that is the same trust as any local app. Import treats the file as untrusted: it is validated before anything changes. The hot key can only open the add panel; it can't read anything.
- **Export and delete:** Settings ▸ Your Data has Show in Finder, Export…, Show Backups, Restore… and Delete All Data… (confirmed; it also deletes the daily backups, which can't be undone; ⌘Z brings the rest back until quit).
- **Permissions asked:** notifications, only when you turn reminders on; Calendar, only when you turn Calendar on. No network, contacts or Accessibility access.

## Main flows

- **Add:** type in "Add a task" and press Return. `TaskStore.add` flattens line breaks, trims spaces, reads any `!`/`!!`/`!!!` word as a priority and every `#name` as a tag (creating new ones), ignores blanks, and logs **Added**.
- **Tick / untick:** click the circle, or select rows and press Space. This logs **Completed** or **Unticked**. Done tasks are struck through and move to the bottom. With several selected, if any is open they all become done; otherwise they all reopen.
- **Rename:** double-click, press Return on a selected row, or right-click ▸ Rename. Return saves and Esc cancels. `#name` words add tags, and `!` markers change the priority (logged as **Priority**). A plain rename isn't logged.
- **Change priority:** right-click ▸ Priority. Logs **Priority** with the new level (choosing the current level logs nothing).
- **Delete:** select one or more rows and press ⌫, or right-click ▸ Delete. Logs **Deleted** per task.
- **Archive Done:** the button or ⇧⌘⌫ moves every finished task to the archive. It isn't logged.
- **Archive / restore:** see **Archive** above. Each is one undo step ("Archive Task", "Archive Untouched Tasks", "Restore Task"…).
- **Undo / redo:** ⌘Z and ⇧⌘Z in the main window undo any change above, plus tag and history changes. The Edit menu names the step, e.g. "Undo Archive Done".
- **Activity tab:** `dailyCounts` buckets events by local calendar day for the chosen range, and `completedCounts` gives the summary line (the week starts on your system's first weekday). Hovering a bar shows that day's counts. The timeline below lists every event.
- **Editing history:** select timeline entries and press ⌫ to delete them, or right-click or double-click one to edit it. Settings ▸ History ▸ Clear History… deletes the whole log. History edits never touch tasks, and new tags typed in an entry are added to the tag list.
- **Hide done tasks:** a Settings toggle. It only filters the view.
- **Export:** File ▸ Export… writes `TaskStore.backup()` (tasks, tags, history) to the chosen file. Nothing in the store changes.
- **Import:** File ▸ Import… reads the chosen file with `Backup.decode`; any error stops here with an alert. Then it asks **Merge** or **Replace**. `TaskStore.importBackup` applies it as one undo step ("Undo Import") and saves:
  - **Replace** swaps all tasks, tags and history for the file's, in the file's order.
  - **Merge** keeps everything here. A task or history entry whose `id` is already here is skipped, so your version wins and importing the same file twice adds nothing. New tasks go after the current ones, history is re-sorted by date, and the file's tags are added after yours, matched ignoring case (a task's `fitness` becomes your `Fitness`).
- **Launch:** `TaskStore` reads both files. If `Activity.json` doesn't exist yet, it fills in one **Added** event per task from its saved creation date. That's the only history available from before tracking started.

## Upgrading from sections

The sections version (2026-10-11) saved an optional `"section"` on each task and logged action, and the section names, in order, in `Sections.json`. On the first launch after upgrading, `TaskStore.migrateSections` turns that into tags once:
- Each task's section becomes one tag of the same name, matched to the known tags ignoring case and spaces; a task in "Other" (no section) or with a blank section gets no tag. Task order is unchanged.
- `Sections.json`'s names, in order, become the tag list (empty sections included, the starter tags not added).
- Each logged action's section becomes its tag, even for a section deleted since; such a name isn't added to the tag list.
- The result is saved straight away, so `Tasks.json` and `Activity.json` no longer contain `section` and a `Tags.json` exists. `Sections.json` is renamed `Sections.migrated.json` (kept, not deleted; dated if that name is already taken), and the old `collapsedSections` preference is removed.
- Later launches find nothing to migrate and don't rewrite the files.

## Where data lives

- Tasks: `~/Library/Application Support/Super Simple Todo/Tasks.json`
- Activity log: `~/Library/Application Support/Super Simple Todo/Activity.json`
- Known tags and their order: `~/Library/Application Support/Super Simple Todo/Tags.json` (a `Sections.json` from the sections version is migrated once and then kept as `Sections.migrated.json`)
- Which tags are categories, and their colours: `~/Library/Application Support/Super Simple Todo/Categories.json`, e.g. `{ "Health" : "green", "Purchases" : "olive", "Work" : "blue" }`
- Daily copies: `~/Library/Application Support/Super Simple Todo/Backups/Super Simple Todo yyyy-MM-dd.json`, in the export format, newest 14 kept
- Widget: `~/Library/Application Support/Super Simple Todo/Widget/Snapshot.json` (what the widget shows) and `Ticks.json` (task IDs ticked in the widget, cleared once applied)
- Calendar sync state in UserDefaults: `calendarSyncOn`, `calendarPlace`, `calendarID`, `calendarEvents` (task ID → event ID)
- All four are pretty-printed JSON with ISO 8601 dates, written atomically. A file that exists but can't be read is renamed to `<name>.unreadable-<date>.json` before the app starts fresh, so the next save can't overwrite it.
- Preferences: UserDefaults for `com.amalmehta.SuperSimpleTodo`: `hideDoneTasks`, `activityDays`.
- Sample data for trying the app: launch with `--args -TasksFile /path/Tasks.json`. `Activity.json`, `Tags.json` and `Categories.json` are then read from the same folder, and your real data is never touched. Add `-StartTab activity` to open on the Activity tab. Both options were used for the README screenshots.
- Nothing leaves the Mac, except calendar events if you choose an iCloud or other account for Calendar sync. No network calls from the app.

## Export file format

File ▸ Export… writes one pretty-printed UTF-8 JSON object with sorted keys:

```json
{
  "activity" : [
    { "date" : "2026-10-21T08:30:00.250Z", "id" : "7F96…", "kind" : "completed",
      "tags" : [ "Work" ], "taskTitle" : "Write report" }
  ],
  "categories" : { "Health" : "green", "Work" : "blue" },
  "exportedAt" : "2026-10-21T09:00:00.000Z",
  "format" : "super-simple-todo",
  "tags" : [ "Daily", "Fitness", "Work", "Study" ],
  "tasks" : [
    { "createdAt" : "2026-10-20T08:00:00.000Z", "deadline" : "2026-10-24", "id" : "6F96…", "isDone" : true,
      "link" : "https://example.com", "priority" : 2, "tags" : [ "Work" ], "title" : "Write report" }
  ],
  "version" : 1
}
```

| Key | Meaning |
|---|---|
| `format` | Always `"super-simple-todo"`. Anything else (including a bare `Tasks.json` array) is refused as "isn't a Super Simple Todo export". |
| `version` | The format version, a whole number. This build writes and reads `1` (`Backup.currentVersion`). A higher number is refused as "exported by a newer version", before the rest of the file is read, so a future format can change anything else. |
| `exportedAt` | When the file was written. Informational; import ignores it. |
| `tags` | Known tag names in display order, the same as `Tags.json`. |
| `categories` | Optional. Which tags are categories: tag name → `blue`, `indigo`, `teal`, `green`, `olive` (added 2026-12-02), `amber`, `rose` or `plum`, the same as `Categories.json`. A file without it (from before 2026-11-30) imports with this Mac's colours kept for the tags it brings. |
| `tasks` | Tasks in the order added, archived ones included, each as in `Tasks.json`: `id` (UUID), `title`, `isDone`, `priority` (0 none, 1 low, 2 medium, 3 high), `tags`, `deadline` (a plain `yyyy-MM-dd` day, omitted when unset), `link` (omitted when unset), `createdAt`, `archivedAt` (when it was archived; omitted while it's on the list) `touchedAt` (its last edit, tick or restore; omitted if never), `repeat` (`daily`, `weekdays`, `weekly` or `monthly`; omitted for one-off tasks), `snoozedUntil` (a plain `yyyy-MM-dd` day while snoozed) and `notes` (omitted when empty). IDs must be unique. |
| `activity` | The Activity tab's history, as in `Activity.json`: `id`, `date`, `kind` (`added`, `completed`, `deleted`, `uncompleted`, `priorityChanged`), `taskTitle`, `detail` (the new priority's name, for `priorityChanged`) and `tags` at the time. IDs must be unique. |

- **Completion timestamps** are the `date` of `completed` entries in `activity`; a task itself only stores `isDone`. This is what the Activity chart, the "Completed today · this week" line and the calendar's finished list are drawn from.
- **Dates** are ISO 8601 in UTC with milliseconds. Import also accepts them without milliseconds, so a hand-written file works. The app's own files keep dates to the second, so an export of a relaunched app round-trips exactly.
- **Damaged files** (invalid JSON, a missing or non-numeric `version`, a missing or wrongly typed field, an unknown `kind` or `priority`, a bad date, a repeated ID) are refused with an alert naming the first problem, such as "tasks[0].title is missing." Nothing is imported.
- **Categories (added 2026-11-30) kept version 1:** `categories` is optional, and an older build ignores it, showing categories as plain grey tags.
- **Repeat, snooze and note fields (added 2026-11-30) kept version 1** for the same reason: they're optional. In an older build a snoozed task looks archived for good and a repeating task looks one-off.
- **Archive fields (added 2026-11-14) kept version 1:** `archivedAt` and `touchedAt` are optional and omitted when unset, so files without them still import, and an older build reading a newer file simply ignores them. The cost: in an older build, archived tasks would show up on the list. Raising the version would have made older builds refuse the file outright, which seemed worse.
- **Changing the format:** raise `Backup.currentVersion`, keep reading every older version (convert it on import), and note the change here.

## Key decisions and trade-offs

- **SwiftUI with JSON files instead of SwiftData or Core Data.** The data is small, the files are readable, and backup is easy. The cost is rewriting both files on every change, which is fine at this size.
- **An event log, separate from the tasks.** Deleted tasks still appear in history, and the chart is just a count over events. The log grows forever (see limits).
- **Tags instead of sections (changed 2026-10-21).** The owner wanted one list rather than separate groups. A task can carry any number of tags, so nothing has to be filed in exactly one place. The trade-off is that you can't collapse or hide a group; filtering by tag covers most of that.
- **Sections are migrated once, in one place.** `TaskItem` and `ActivityEvent` know nothing about sections; `TaskStore.migrateSections` reads the old keys, converts them and saves, so the old format is gone after one launch. The old `Sections.json` is renamed rather than deleted, in case anything needs recovering.
- **Tags are stored on each task by name, not by id.** The files stay readable, and there's no lookup table. A rename has to update every task, which `renameTag` does. Names are unique, ignoring case.
- **A separate list of known tags,** so the right-click menu can offer tags no task uses yet. Tag management lives in Settings with the other preferences.
- **Events store the task's title, not a link to the task.** History stays readable after a task is deleted. Renaming a task doesn't rewrite old events; they keep the title it had at the time.
- **Next steps are a link, not generated text.** A prefilled claude.ai chat gives guidance without an API key, costs or background network use. The trade-off is that the app can't judge which tasks most need a nudge, so Ask Claude appears on hover or selection rather than always.
- **Deadlines are days, saved as "yyyy-MM-dd".** Storing a date-time would shift a deadline to another day if you changed time zones. A plain date can't. Times weren't needed.
- **Deadlines don't reorder the list.** The list stays priority-first so tasks don't jump around as days pass; the label and the red "Overdue" do the signalling.
- **Undo by snapshots.** Before each change the store copies its three arrays; undo swaps them back and registers the reverse for redo. One generic mechanism covers every action, with no per-action undo code. Copying is cheap at this size. Undo lives in the main window's `UndoManager`, so ⌘Z in the Settings window doesn't undo tag changes; ⌘Z in the main window does.
- **History is editable.** The log is a personal record, not an audit trail, so you can fix, delete or clear entries. Edits are undoable and never change tasks.
- **Day headers in the timeline are plain rows.** macOS pins `List` section headers while scrolling, and a pinned header could cover the row beneath it so a day looked empty.
- **Priority is a sort plus a color, not manual ordering.** There's nothing to drag. The trade-off is that you can't hand-order tasks within a level.
- **Swift Charts** (macOS 14's `chartXSelection` for hover). No dependencies.
- **Old files still load.** Tasks without a `priority` key load as None, and a missing `Activity.json` is filled in from creation dates.
- **Save on every change, written atomically, in the background (2026-12-02).** Every change is saved, and a crash can't leave a half-written file. The write runs on a serial queue so typing and clicking never wait for the disk; the cost is that a crash in the few milliseconds before the write lands loses that one change (quitting normally waits for it). Writes coalesce rather than queue up, so a burst of changes is one write.
- **Failures are said, not just logged (2026-12-02).** A save that silently fails looks fine until the app quits and the change is gone, which is worse than an interruption. The alert shows once per failure; the footer label stays until it's fixed.
- **Daily backups are the export file, kept locally (2026-12-02).** No Time Machine was set up on this Mac, so the live files were the only copy. Reusing the export format means restoring is the import the app already has, and the files are readable. They stay on this Mac (nothing leaves it), so they protect against mistakes and damaged files, not a lost Mac; Export… to another disk covers that. Delete All removes them too, because "delete all my data" should mean it.
- **Review instead of only Archive Them (2026-12-02).** The owner dismissed archive-everything for all eight untouched tasks and said they still mean to do them, so the bar's main button now walks through them with Keep and Today first. Archive Them stays for when it fits.
- **Store preferences apart in tests (2026-12-02).** The test host runs as the real app ID, so `TaskStore.defaults` is a separate domain there; otherwise a test run could record that this Mac's real data was already offered Purchases.
- **The store takes a file URL.** Tests use temporary files, and `-TasksFile` points the app at sample data.
- **Test runs never touch your data (fixed 2026-11-30).** The tests run inside a launched copy of the app (the test host). Until this fix, that copy opened the real Application Support folder, so a test run could migrate or save your real files, and its reminder job could have cleared your real deadline notifications (both copies share one app ID). Now, when `XCTestConfigurationFilePath` is set, `TaskStore.defaultFileURL` is a fresh temporary folder and `AppDelegate` skips the snooze, reminder and hot-key jobs. Found when the categories setup had already run on the owner's data during a test run; it left the data as the install would have.
- **The icon is drawn in code, not a design file.** It can be regenerated and diffed, needs no design app, and stays in step with the priority colors. The trade-off is that tweaking it means editing the script. It uses the classic rounded-square asset catalog icon rather than a macOS 26 Icon Composer (`.icon`) file, so it doesn't pick up the new glass and tinted styles.
- **XcodeGen (`project.yml`) generates the Xcode project.** Run `xcodegen generate` after adding a file. The generated `.xcodeproj` is committed.
- **Export is one versioned file, separate from the live files.** One file is easier to move and email than three, and the `format`/`version` header lets the app refuse what it can't read instead of guessing. Merge dedupes by ID and keeps the local copy, so local edits are never overwritten by an older export; use Replace to restore a backup exactly.
- **Archive is a date on the task, not a separate file (2026-11-14).** Tag renames and deletes, export, import and undo all keep working on archived tasks with no extra code, because they're still in `tasks`. Every list view filters them out instead.
- **Clear Done archives instead of deleting (owner's choice, 2026-11-14).** Nothing finished is lost. The archive fills with done tasks, so it shows parked open ones first, and search does the rest.
- **Untouched tasks are offered, not moved.** An automatic archive would make tasks vanish unexpectedly, which is the likeliest way this feature backfires. The nudge costs one click.
- **"Untouched" uses a saved `touchedAt`, not the activity log.** Events record a task's title, not its ID, so they can't reliably say when a given task was last edited. One optional date per task is simpler and survives renames.
- **Archiving isn't logged in Activity,** like deadlines, so the chart keeps its five validated colours. Restoring a finished task is logged as Unticked, because that's what happens to it.
- **The add field offers archived tasks only after ↓.** Return still adds what you typed unless you picked a match, so typing a new task that happens to resemble an old one never restores it by surprise.
- **Categories are coloured tags, not a second field (owner's choice, 2026-11-30).** Typing, filtering, suggestions, renaming, export and undo already work for tags, so a category reuses all of it, and you don't have to learn a second marker. The cost is that "one per task" is a rule the store enforces on edits rather than something the data shape guarantees: a task can still hold two categories if you colour a tag it already has alongside another, and it keeps both until you change it. Nothing is dropped silently from existing tasks.
- **A fixed starter set you can change.** Colouring is deliberate (Settings), so typing a new `#word` makes a plain tag, never a new category; the set doesn't drift into near-duplicates.
- **Balance counts completions, not time.** The app doesn't know how long a task took, so "balance" means how many things you finished in each area. Ten five-minute chores outweigh one long climb.
- **No feedback tab.** Left out at the owner's request (2026-10-06).

## Testing

158 XCTest unit tests in all. New on 2026-12-04: `Tests/CategorySuggestTests.swift` (5: starter hints, your own tasks outweighing them, nothing when a category is typed or no word tells, the stored spelling, accepting adds the tag at the end); `Tests/CalendarSyncTests.swift` (5, against a fake calendar: only open tasks on the list with a deadline become events; create, then update only what changed, then remove what left; an event deleted in Calendar comes back; one failure reported while the rest sync; the status line); `Tests/WidgetAndIntentsTests.swift` (6: the snapshot holds the week ahead and High only, with category colours and no notes; what needs you follows the brief and moves on at midnight; a widget tick ticks once, never unticks, and leaves the snapshot at once; what Add a Task and What's Due Today say; and sample renders of all three sizes in light and dark, looked at by eye); and 5 more in `ReviewTests` (overdue first by how overdue, the reason line, the New Date tally, snooze moving an earlier deadline, the brief's untouched count). Two older tests were made independent of timing and location: a merge test that could fail when two adds landed in the same millisecond (backups keep milliseconds), and the upgrade tests, which now read their fixtures from the test bundle instead of the project folder (on the Desktop, where a fresh ad-hoc build can wait on macOS's folder-access check and hang the run). `Tests/ReviewTests.swift` has 13; the first 8: the review takes untouched tasks oldest first; each decision (Today, Keep, Snooze to next Monday, Done, Archive, Skip) does what it says and moves on; Today counts even when the task is already due today; each decision is its own undo step; tasks that left the list meanwhile are skipped; "Nothing changed" when nothing was decided; next week is next Monday; and moving an overdue deadline (today, tomorrow, removed) is one undoable step. `Tests/SavingTests.swift` has 9: a change reaches disk once writes finish; reopening the files waits for pending writes; writes waiting their turn collapse into the newest; a failed save (read-only folder) is reported and cleared by the next good one, with the change kept in the window; backup file names are recognised exactly; one backup a day that imports back as the same data; only the newest 14 are kept and other files in Backups are left alone; an empty store isn't backed up, so good copies stay; and removing the backups. `Tests/CategoriesTests.swift` has 17: a fresh install's eight categories then Daily; existing data getting Purchases once, after the other categories; a plain Purchases tag becoming the category with its spelling kept; Purchases not returning after Delete All; `#purchases` typing as a category; Fitness and Study folding into Health and Learning on tasks and in history, once; skipping a fold when the new name exists (keeping its spelling); Delete All not reseeding; two typed categories keeping the first; rename replacing the category while plain tags only add; toggling a category tag replacing the other; Set Category on several tasks as one undo step, None, and ignoring a non-category; colouring a tag, renaming it (colour and history follow) and deleting it; colour changes undoable; export carrying `categories` and an older file keeping this Mac's colours; the balance's range, order, "No category" and ignoring other kinds; and the spoken "Category: … Tags: …" text. Seven older tests now expect the starter categories in the tag list. `TaskStoreTests` also checks that a test run's data path is a throwaway folder, never Application Support. `Tests/ImprovementsTests.swift` has 16: repeat words and their next days (weekends skipped, catching up when ticked late, month ends), ticking and undoing a repeating task, snoozing and waking (not before its day, saved, not an undo step, not for finished tasks or past days), notes and note search, the new fields surviving export with format version 1 and older files loading, Delete All with undo, the needs-you order and summary, the Plan my day message (order, 15-task limit, no notes, no done or archived tasks), and the reminder text and fire times. `Tests/TaskStoreTests.swift` has 39:
- Adding: trims spaces, ignores blanks, flattens line breaks, and turns a trailing `!`/`!!`/`!!!` into a priority.
- Tick/untick and the done count; delete and Archive Done.
- Priority sorting, done tasks sinking below open ones, filtering by tag and hiding done tasks.
- Rename (keeps tags, reads `#tag` and `!`, ignores blank and unchanged text), and ticking or deleting several tasks at once.
- Undo and redo across add, tick and Archive Done, including the saved file.
- History: editing an entry (title, action, date, tags), deleting entries, and clearing the log, all without touching tasks; today and this-week completion counts.
- Saving and reloading across launches; old files without priorities; a corrupt file is kept as an `.unreadable-` backup instead of being overwritten.
- Deadlines: `parseDay` (today, tomorrow, weekdays including today, month and day in both orders, m/d, ISO, rolling to next year, and rejecting "sunny", "feb30" and plain numbers) against a fixed Wednesday; `@day` in typed text alongside `#` and `!` while email addresses stay; setting, clearing, undoing and renaming with `@day`; saving as a plain date with no key when unset; the calendar's per-day due and finished lists; and the label text.
- Next steps: links pulled from typed text (`https://`, `www.`, trailing punctuation) while email addresses and bare domains stay in the title; Add, Edit and Remove Link with undo, saving, and rejecting non-addresses; links set by rename; the "Open site" label; and the Ask Claude URL (`claude://` for the app, `https://` otherwise, path /new with a `q` prompt that keeps `&` and includes the deadline).
- Every action is logged and saved; history is filled in from creation dates; daily counts group by day and drop days outside the range.
- Tag filter and suggestions (`Tests/TagFilterTests.swift`, 9 tests): the `#word` being typed (including just `#` and `#deep-wo`, but not after a space, inside "C#" or "#1"); typed and accepted tags parsing back to the same name; use counts and ranking with ties in tag order; matching ignoring case, name starts before later words, `-` as a space, and the limit; accepting a suggestion; and the filter's toggle, switch, clear, forgetting a deleted tag, and applying it with Hide done.
- Archive (`Tests/ArchiveTests.swift`, 12 tests): archiving hides tasks from the list, calendar and done count while keeping them (and saving); restore reopens finished tasks, logs only Unticked and sets `touchedAt`; archive and restore are undoable with named steps; archiving twice keeps the first date and restoring a listed task does nothing; deleting from the archive is permanent; Archive Done moves only finished tasks; every kind of edit sets `touchedAt`; the 30-day boundary (30 days counts, 29 doesn't; done, archived and recently edited tasks don't); a restored old task isn't flagged; the nudge's dismissal rule, summary text and stored IDs; search by word starts in titles and tags, accents, open-first order; and the add field's offer (three-letter minimum, at most three, newest first, markers and links skipped).
- Export and import (`Tests/BackupTests.swift`, 11 tests; the filled store now includes an archived task): a store with tags (one unused, one renamed), priorities, a deadline, a link, completions on two days, a priority change, a deletion and an edited history entry is exported and imported into an empty store, and the two are equal: tasks, tags, history and the Activity tab's numbers (daily counts, today and this week, each day's completions), also after reopening; merging into an empty store keeps the starter tags first; exporting the imported store gives the same bytes; merging skips tasks and history already present by ID and keeps local edits; tags match ignoring case; import is one undo step; the file's keys, version, date and deadline formats; hand-written whole-second dates; and the errors for invalid JSON, a missing or string `version`, a missing field, a bad date, repeated IDs, other JSON, and a newer version.
- Keyboard (`Tests/KeyboardControlTests.swift`, 16 tests): ↑/↓ with nothing, one or several selected, at both ends and leaving for the add field; the selection kept, or moved to the next or previous task, after deletes, re-sorting and ticking with done hidden; Space on a mixed selection, ⌫, and priority for several tasks, each one undo step; and the VoiceOver text (done state, priority, tags, overdue deadline, link) and spoken key names.
- Tags: a fresh store gets the four starters; `#tag` parsing and on-the-fly creation (several per task, case matching, duplicates dropped, `#deep-work`, "#1" and "C#" ignored, tag-only input); the list stays one priority-sorted list; toggle, rename (refuses a taken name) and delete update tasks; events record tags.
- Upgrading from sections, against files saved by the sections version (`Tests/Fixtures/SectionsVersion`): each section becomes the same tag with task order, priorities and done state kept, "Other" gets no tag, `Sections.json`'s order (empty sections included) becomes the tag order, and logged actions keep their section (even a deleted one) as a tag; the upgrade saves at once without `section`, renames `Sections.json` (dated if an earlier backup has the name), clears `collapsedSections` and reloads identically; case and spaces are matched and blank sections skipped; files already in the tags format aren't rewritten.

Run them with:

```
xcodebuild -project SuperSimpleTodo.xcodeproj -scheme "Super Simple Todo" -derivedDataPath build test
```

If the project folder is on the Desktop or in Documents and a run stalls, build outside it (e.g. `-derivedDataPath /tmp/sst-build`): a failing assertion makes XCTest read the source file, which can wait on macOS's folder-access check.

Manual checks in the running app:
- 2026-10-06: add, tick, delete, Settings, Hide done tasks, Clear Done, relaunch.
- 2026-10-10, on sample data: color key and circle colors, priority sort, Activity tab at 7, 14 and 30 days, and a tick appearing live in the timeline.
- 2026-10-21, screenshots of a test copy on sample data: the tag labels, priority colors and sorting on the Tasks tab, and the Activity chart and timeline with tags.
- 2026-10-21, `tools/screenshots.sh` on sample data: done tasks at the bottom, the "Completed today · this week" line, and plain day headers in the timeline.
- 2026-10-21, `tools/screenshots.sh`: the new look (greeting, ring, cards), deadline labels including a red Overdue, and the Calendar tab's dots, today marker and day list.
- 2026-10-21, `tools/screenshots.sh`: "↗ Open site" next-step links under tasks.
- 2026-10-22, a test copy on sample data: typing `#` opens the tag suggestions below the field, floating over the tasks (they first opened above it, fixed), most used first and narrowed by `#wo`; ↓ moves the highlight; Tab types `#work ` and leaves the cursor at the end.
- 2026-11-14, a test copy (its own app ID) on sample data with stale, parked, finished and accented tasks: the untouched bar's text, Archive Them and Not Now; Archive Done; typing `renew` offers both archived "Renew" tasks, ↓ then Return restores the open one, plain Return adds a new task; the archive screen's order, relative dates, struck-through finished tasks and tag chips; searching `fit` (a tag) and `sci`; ↓ and Return restoring; Esc clearing the search and then leaving; the saved file after each step. Found and fixed: the bar was one VoiceOver element, so pressing it chose Not Now; and the keyboard lost focus when the last search result was restored.
- 2026-11-30, a test copy (its own app ID) on sample data with a repeating, a noted and a snoozed task: the editorial look in light and dark (`-Appearance dark`), the brief and Show just these, ticking the repeating task (saved as due tomorrow, open, Completed logged), ⌘F finding a task by a word in its note, the archive's "Snoozed · back Mon, Dec 14" row, the Calendar and Activity tabs, and Settings' new sections. Found and fixed: day rows in the Calendar still drew cards, today's circle had low contrast in dark mode, and archive rows' hairlines stopped short.
- 2026-11-30, categories, a test copy (its own app ID) on sample data with the old starter tags, an uncategorised task and a task holding two categories: Fitness and Study arrived as Health and Learning; tinted labels in light and dark; Activity's balance bar and legend; Settings' colour dots; typing `Run with Sam #sam #health #people !!!` gave Health + Sam; deleting a category (Learning) removed it from tasks, tags and `Categories.json`. Found and fixed: the legend stacked seven lines high (now wraps across), and the Settings dots drew white (a menu label is drawn as a template image, so the dot is now a ready-coloured image).
- 2026-11-30, categories second pass, with full-screen control on a test copy: right-click ▸ Category (None plus seven, the current one ticked; switching Run 5k from Health to Fun); selecting two tasks ▸ Category for 2 Tasks ▸ Health (Book flights' Fun replaced, not added); clicking a Health label filtered the list with a green "Showing" token; `#h` listed Health, Home and Hobbies with their dots; clicking Work in Activity's legend jumped to Tasks filtered to Work; Settings' colour dot opened its menu (Plain Tag plus seven, Blue ticked). Found and fixed: on a selected (blue) row the tinted label was hard to read, so the tint now sits on a solid card-coloured capsule (text 4.8:1 or better in both modes on any row); and on a busy row the category label was squeezed to "H…" and then a plain tag to "D", because the title and the labels split the width, so the label group now takes its full width first and a long title wraps.
- 2026-12-02, a test copy (its own app ID, own preferences) on sample data with five untouched tasks, overdue deadlines and a plain Purchases tag, in light and then dark (`-Appearance dark`): the untouched bar's Review button; the Review sheet going through Keep, Today, Snooze (to Mon, Dec 7), Done, Archive and Skip with the summary at the end; the plain Purchases tag arriving as the olive category; today's backup written at launch; Tasks ▸ Review Untouched Tasks…; Settings ▸ Your Data's backup line, and Restore… opening its panel on the Backups folder; and, with the data folder made read-only, the "Your changes couldn't be saved" alert (Try Again, Export…, Later), the footer's "Not saved", then Not saved retrying once the folder was writable again (files rewritten with both review decisions). Found and fixed: the bar's Archive Them wrapped onto two lines (Review now sits on the first line, Not Now and Archive Them on the second); the Review sheet was clipped by the window and its buttons cut to "Snoo…" and "Archi…" (now 360 wide, titles shrink slightly before they'd cut); the Review buttons had no names for VoiceOver; and the Overdue menu couldn't be reached with VoiceOver, because each row is one element (overdue rows now have Move Deadline to Today, to Tomorrow and Remove Deadline actions).
- 2026-12-04, a test copy (its own app ID, no widget inside) on sample data, light and dark (`-Appearance dark`): the brief with "4 overdue · 1 due today · 2 untouched" and its Review button; the widget snapshot written beside the sample data (8 items, no notes); the widget's three sizes rendered from sample data in light and dark. Found and fixed: the small widget's summary was cut off ("1 overdue · 2 due today · 1…"), so it now shows the count ("4 tasks").
- Not yet checked by hand (2026-12-04): the Review sheet's reasons, priority keys and date choices; the category chip and Tab; Settings ▸ Calendar (turning it on asks for macOS Calendar permission, which is the owner's to give); Siri and Shortcuts; and the widget on the desktop with a real tick (adding a widget is the owner's step). The screen locked during the check, which stops all clicks. Their logic is covered by the tests above.
- Not yet checked by hand (2026-12-02): clicking the red Overdue label to open its menu, the Review sheet's letter keys (T, K, S, D, A, → and Esc), and VoiceOver reading the new actions. These need full-screen control, which another session held the whole time; background clicks can't open menus or send letter keys. The store side (moving the deadline, each decision) is unit-tested, and the buttons the keys belong to were clicked.
- Not yet checked by hand (2026-11-30, categories): picking a colour from Settings' menu (another app came to the front mid-check; `setCategoryColor` is unit-tested and the same picker pattern worked in the right-click menu), and VoiceOver reading "Category: …".
- Not yet checked by hand (2026-11-30): the notification itself (turning reminders on asks for macOS permission, which is the owner's to give), the Quick Add hot key and the menu bar panel (they need system-level keys and the menu bar), the right-click Snooze, Repeat and Note menus and the note sheet, the opening animation's feel, and Plan my day opening Claude. Their store-side logic is covered by the tests above.
- Not yet checked by hand: dark mode for the archive screen, the untouched bar and the "In your archive" list (it can't be forced on one app without changing the system setting); right-click ▸ Archive and Delete for Good; ⌃⌘A and ⇧⌘A from the keyboard; File ▸ Export… and Import… (the panels, the Merge or Replace alert and the error and summary alerts), Ask Claude appearing on hover or selection and opening claude.ai, the Add Link prompt, the tick animation and the "All done" celebration, the deadline picker sheet, month switching and swiping, the keyboard keys in the window (⌫, Space, Return, ↑↓, ⌘0–⌘3, ⌥⌘1–3), VoiceOver reading the cards, renaming in place, tag filtering, Return and Esc in the `#` suggestions, clicking a tag chip and the filter token's ×, Esc clearing the filter, the right-click menus, the history editor, Clear History, undo in the app, and the hover tooltip. These need clicking, and screen access was declined. Their store-side logic is covered by the tests above.

## Manual review checklist (2026-12-04)

- **Feel:** is the brief now the one obvious place to start the day, or does "· 2 untouched" get lost after the urgent count? Does Keep → new date on an overdue task feel like help or a hurdle? Is the category chip quiet enough to ignore, and right often enough to trust?
- **Smoothness:** typing in the add field should stay instant with the chip (it re-scores your tasks on each keystroke; fine at hundreds of tasks). A widget tick should vanish at once and the app's row should tick within a couple of seconds. Calendar events should follow a date change within about a second.
- **Calendar:** turn it on, check the "Super Simple Todo" calendar appears On My Mac with today's deadlines, move a date, tick a task, then turn it off and see the calendar go. Only then try an iCloud account under Where, if you want it on your phone.
- **Siri / Shortcuts:** "Add a task to Super Simple Todo" and "What's due in Super Simple Todo"; check the Shortcuts app lists both.
- **Privacy and security:** the widget's snapshot is a second copy of open titles; Calendar on iCloud means titles leave the Mac through iCloud; Siri reads titles aloud. Settings' privacy text says so.

## Manual review checklist (2026-12-02)

What tests can't settle; worth a few minutes in the installed app.

- **Feel:** does Review's one-key-per-task pace feel right, or should Keep be the default on Return? Is "Today" the right first button for tasks you mean to do? Does the red Overdue menu feel like the obvious place to fix a date?
- **Smoothness:** ticking, Review decisions and priority changes should land at once with no hitch, now that saving is off the main thread; watch for any flicker as a reviewed task leaves the list, and for the untouched bar's text reflowing.
- **Keys:** T, K, S, D, A, → and Esc in Review, and the Overdue menu by click and with VoiceOver's actions (not yet checked by hand, see above).
- **Privacy and security:** the Backups folder is a second copy of everything, notes included, in your Library; it never leaves the Mac, Delete All removes it, and Restore… reads a file through the same checks as Import. Check that Settings' Your Data text matches what you expect to be kept.

## Known limits

- Deadlines are days only, with no times. Reminders cover the next 7 days, so they stop if the app isn't opened for a week, and a repeating task's later days aren't counted ahead. No subtasks or manual reordering.
- A snoozed task wakes within a minute of its day starting while the app runs; with the app quit, on the next launch.
- ⌃⌥Space is fixed; if another app owns it, Quick Add's shortcut doesn't work (the menu bar still does).
- Filtering is one tag at a time.
- A task can still end up with two categories if you colour a tag it already has next to another; it shows both until you set one. The balance counts it under the first.
- Deleting a category leaves history alone, so its old completions move to "No category" in the balance.
- An export from before categories brings old starter tags (Fitness, Study) back as plain tags; they aren't folded again.
- An older build can't read `olive`: it would refuse an export that has Purchases, and set Categories.json aside as unreadable. Only this version should open the data.
- Daily backups are written only on days the app runs, only on this Mac, and hold the state at the first check that day (usually the morning), so the day's own changes are in the next day's copy.
- A crash within milliseconds of a change can lose that change (the write hadn't landed); a normal quit waits for it.
- Review's decisions are undone with ⌘Z in the list after the sheet closes, one at a time.
- Tag suggestions follow the `#word` at the end of the add field, not one typed in the middle. A tag whose own name has a hyphen ("Follow-up") can't be typed back exactly, since `#follow-up` reads as "Follow up".
- Adding or removing a tag, and plain renames, aren't logged in Activity.
- Undo history lasts until the app quits.
- The archive is never trimmed; finished tasks build up in it. Hundreds are fine; if it reaches thousands, the list should become lazy-loaded and search should be debounced.
- The brief's untouched count is worked out when the list redraws, so a task that crosses 30 days while the app sits idle shows up on the next change or relaunch.
- The add field's archive offer, like tag suggestions, reads the whole text rather than the word at the cursor.
- An older build of the app reading the files (or an export) shows archived tasks as ordinary tasks.
- The activity log is never trimmed. Thousands of events are fine; years of heavy use would make each save slower.
- History from before 2026-10-10 contains only **Added** events.
- Only one copy of the app should run on the same data at a time.
- The app is ad-hoc signed for local use, not notarized. Each rebuild has a new signature, so macOS may ask for Calendar access again after an install, and the widget may need re-adding if macOS drops it.
- Calendar sync is one way; an event edited in Calendar is overwritten on the next sync. Events are all-day (deadlines have no times). The app needs full Calendar access to update and delete its own events.
- The widget shows the last snapshot the app wrote; with the app quit, ticks wait in `Ticks.json` until it opens, and new tasks added elsewhere (Siri starts the app, so those are fine) don't appear. It relies on a temporary-exception sandbox entitlement, which is fine for a local build but not accepted on the Mac App Store.
- The category suggestion only knows the starter categories' hints; a category you add yourself is suggested only once your own tasks teach it.
- Siri needs the app installed in /Applications and may take a launch or two before macOS lists its phrases.

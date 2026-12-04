# Super Simple Todo — File Structure

```
.
├── README.md                     Overview with screenshots and links
├── project.yml                   XcodeGen spec that generates the Xcode project
├── SuperSimpleTodo.xcodeproj/    Generated Xcode project (committed so it opens without XcodeGen)
├── super_simple_todo.md          The project brief: instructions, decisions and changelog
├── Super Simple Todo/            The app's source
│   ├── SuperSimpleTodoApp.swift  App entry: main window, Settings window, menu bar panel, menu shortcuts
│   ├── QuickAdd.swift            AppDelegate (owns the store; wakes snoozed tasks, writes the daily backup, reschedules reminders, syncs Calendar, feeds the widget and applies its ticks, shows the save-failure alert, waits for saves on quit), preference keys, the ⌃⌥Space hot key and Quick Add panel, the menu bar panel
│   ├── Brief.swift               What needs you today, its summary line (with the untouched count), and the Plan my day message
│   ├── Reminders.swift           Deadline notifications: each day's text, fire times, scheduling
│   ├── ContentView.swift         The three tabs and the opening animation; Tasks tab (the list, or the archive screen): serif date heading, the brief, ⌘F search, add field, hairline rows with priority bars (selection, keys, rename, notes, tags and filter token),
│   │                             # tag suggestions under the add field, the category suggestion chip,
│   │                             deadline labels and picker, next-step links (NextStep), empty states, celebration, right-click menus
│   ├── CalendarView.swift        Calendar tab: month grid with deadline dots, the selected day's due and finished tasks
│   ├── Theme.swift               Warm background, hairline, the blue accent and terracotta, for light and dark mode
│   ├── ActivityView.swift        Activity tab: summary line, "Ticked off by category" bar, daily chart, legend, hover tooltip, editable timeline, history editor
│   ├── Archive.swift             Archive search (word starts, the add field's offer) and the 30-day untouched-task rule
│   ├── Review.swift              Reviewing overdue and untouched tasks one at a time: who's in it and why, the decisions, their keys, the session and its summary
│   ├── ArchiveViews.swift        The review sheet (reason, priority keys, new-date choices), archived task cards, the "In your archive" list under the add field
│   ├── Categories.swift          Category colours (light/dark, eight incl. olive for Purchases), the starter set, categories added later and old-tag folds, the colours environment value, the Activity balance count
│   ├── CategorySuggest.swift     The add field's category suggestion: learned words plus starter hints, fixed rules
│   ├── CalendarSync.swift        Deadlines in Apple Calendar: which events there should be, the one-way sync, the app's own calendar (EventKit), Settings state
│   ├── TaskIntents.swift         Siri / Shortcuts / Spotlight: Add a Task and What's Due Today, and what they say back
│   ├── WidgetBridge.swift        Writes the widget's snapshot, applies ticks made in the widget, watches the Widget folder
│   ├── TagFilter.swift           The tag filter (TagFilter) and the # autocomplete's parsing, ranking and matching (TagAutocomplete)
│   ├── KeyboardControl.swift     Arrow-key and after-delete selection (ListNavigation), the shortcut list for Settings
│   ├── SettingsView.swift        Settings: Hide done tasks, Reminders, Calendar (on/off, Where), Menu Bar and Quick Add, Tags and Categories (colour dots), History, Your Data (with daily backups: Show Backups, Restore…), Keyboard Shortcuts
│   ├── TaskStore.swift           All data changes (tasks, tags, history) with undo; parsing #tags and !; loading, unreadable-file backup, saving (in the background), the daily backup, adding later starter categories once
│   ├── Saving.swift              The background file writer (FileSaver: one serial queue, newest state wins) and the daily backups' names, writing and pruning (DailyBackup)
│   ├── Backup.swift              The versioned export file: encoding, checked decoding, error messages
│   ├── BackupPanels.swift        File ▸ Export… and Import… (and Settings ▸ Restore…, opened on Backups): save and open panels, Merge or Replace question, alerts
│   ├── TaskItem.swift            A task (incl. archivedAt, touchedAt, repeat, snoozedUntil, notes), the Priority levels and Repeat rules
│   ├── ActivityEvent.swift       A logged action, the per-day counts behind the chart, today/this-week counts
│   └── Assets.xcassets/          App icon at every Mac size
├── Shared/                       Built into both the app and the widget
│   ├── WidgetSnapshot.swift      The widget's snapshot and ticks files, what needs you on a given day, its summary
│   └── WidgetViews.swift         The widget's look (small/medium/large), its palette, and the tick button's action
├── Widget/                       The desktop widget extension (Todo Widget.appex, embedded in the app)
│   ├── TodoWidget.swift          The widget, its timeline (now and midnight) and gallery sample
│   ├── Info.plist                Generated by XcodeGen
│   └── TodoWidget.entitlements   Sandbox, plus read-write access to the Widget folder only
├── Tests/
│   ├── TaskStoreTests.swift      39 unit tests for the store
│   ├── ArchiveTests.swift        12 tests: archive, restore, Archive Done, touched dates, the 30-day rule, search, the add field's offer
│   ├── TagFilterTests.swift      9 tests: the #word being typed, ranking by use, matching, accepting, filtering
│   ├── BackupTests.swift         11 tests: export/import round trip incl. Activity data and archived tasks, merge dedupe, undo, file format, errors
│   ├── ImprovementsTests.swift   16 tests: repeating, snoozing, notes and search, export of the new fields, Delete All, the brief, Plan my day, reminders
│   ├── CategoriesTests.swift     17 tests: starter categories and folds, Purchases added once, one per task, colours, rename and history, export, the balance
│   ├── ReviewTests.swift         13 tests: review order (overdue first), reasons, each decision incl. a new date, undo steps, skipping tasks that left, next Monday, snooze moving a deadline, the brief's untouched count
│   ├── SavingTests.swift         9 tests: background saving, waiting for writes, newest state wins, a failed save reported and cleared, daily backups
│   ├── KeyboardControlTests.swift 16 tests: arrow keys, selection after changes, Space/⌫/priority with undo, VoiceOver text
│   ├── CategorySuggestTests.swift 5 tests: starter hints, your own tasks winning, nothing when a category is typed or no word tells, stored spelling, accepting
│   ├── CalendarSyncTests.swift   5 tests (against a fake calendar): which tasks become events, create/update/delete only what changed, an event deleted in Calendar comes back, one failure reported while the rest sync, status line
│   ├── WidgetAndIntentsTests.swift 6 tests: snapshot contents (no notes), the midnight move, ticks applied once, what Siri says, sample renders
│   └── Fixtures/SectionsVersion/ Tasks.json, Sections.json and Activity.json as the sections version saved them, for the upgrade tests
├── tools/
│   ├── MakeIcon.swift            Draws the 1024 px app icon
│   ├── install.sh                Builds a Release copy and installs it in /Applications
│   └── screenshots.sh            Retakes the three README screenshots on sample data (with categories and old starter tags)
└── docs/
    ├── INSTRUCTIONS.md           Set up, run, use
    ├── SYSTEM-DESIGN.md          Architecture, flows, data, decisions, tests, limits
    ├── FILE-STRUCTURE.md         This file
    ├── PROMPTS.md                The prompts given in each session, word for word
    └── images/                   README screenshots and icon
```

Not in the repo: `build/` (debug and `build/release` output, ignored by git) and your data in `~/Library/Application Support/Super Simple Todo/` (with its daily copies in `Backups/` and the widget's files in `Widget/`).

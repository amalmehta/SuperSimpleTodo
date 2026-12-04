# Super Simple Todo — Instructions

## Install

To put the app in /Applications (and in Launchpad and Spotlight):

```bash
./tools/install.sh
```

The script builds a Release copy, quits the running app, replaces `/Applications/Super Simple Todo.app`, and opens it. Your tasks aren't affected.

## Set up for development

You need a Mac with macOS 14 or later and Xcode installed.

[XcodeGen](https://github.com/yonaskolb/XcodeGen) is only needed if you add or remove source files. The generated Xcode project is already in the repo.

```bash
brew install xcodegen
```

## Run

Open `SuperSimpleTodo.xcodeproj` in Xcode and press ⌘R. Or build from the terminal:

```bash
xcodebuild -project SuperSimpleTodo.xcodeproj -scheme "Super Simple Todo" -derivedDataPath build build
open "build/Build/Products/Debug/Super Simple Todo.app"
```

Run the tests (137 unit tests; they never read or write your real tasks):

```bash
xcodebuild -project SuperSimpleTodo.xcodeproj -scheme "Super Simple Todo" -derivedDataPath build test
```

After adding or removing a source file, regenerate the project:

```bash
xcodegen generate
```

## Use

**Add a task:** type in "Add a task" and press Return. Add these anywhere in the text:

| Type | Does |
|---|---|
| `!`, `!!`, `!!!` | Low, Medium, High priority (a pale blue, blue or terracotta bar at the row's left; no bar is none) |
| `#name` | Adds a tag. A new name creates the tag, e.g. `#deep-work` → "Deep work". Use as many as you like. |
| `#work`, `#health`, `#purchases`… | Puts it in a **category**: Work, Learning, Home, Health, Purchases, Fun, Hobbies or People to start with. A task has one category at most; if you type two, the first wins. |
| `@daily`, `@weekdays`, `@weekly`, `@monthly` | Makes it repeat. Ticking it logs it as done and brings it straight back with its next day. Without a day it's due today. |
| `@day` | Sets a deadline: `@today`, `@tomorrow`, `@fri` (the next Friday, today included), `@oct30`, `@30oct`, `@10/30` or `@2026-10-30`. A date that has already passed this year means next year. Other `@` words, like an email address, stay in the title. |

| A link | `https://…` or `www.…` anywhere becomes the task's next step, shown under its title. |

Example: `Finish report #work !!! @fri`

**Category suggestion:** while you type a task with no category, a small chip after the field may suggest one, e.g. "● Purchases ⇥" for `Buy printer ink`. **Tab** adds it (`#purchases`); **Esc** hides it; or just carry on and it's ignored. It's worked out on this Mac from your own tasks (words that went with a category before) plus a few starter hints (`buy`, `order` → Purchases; `call`, `dinner` → People…). No AI, nothing sent anywhere. When two categories tie, it offers nothing.

**Categories** are tags with a colour: the one area of life a task belongs to. They show as a tinted label (other tags stay grey), and the Activity tab shows how what you finish splits across them. Related areas share a colour family, so you can read the list at a glance:

| Colour family | Categories |
|---|---|
| Blues (things you owe) | Work (blue), Learning (indigo), Home (teal) |
| Green | Health |
| Olive (errands and money) | Purchases |
| Warm (free time) | Fun (amber), Hobbies (rose), People (plum) |

A task that spans two areas goes under its main one; add the other angle as a plain tag (`Run with Sam #health #sam`). Change the set in Settings ▸ Tags and Categories.

**Work with tasks:**
- Click the circle to tick a task done, and click again to untick it.
- Click a row to select it (⌘-click or ⇧-click for several). Then:
  - ⌫ deletes
  - Space ticks or unticks
  - Return renames (Return again saves, Esc cancels)
  - ↑↓ move the selection
- Double-click a task to rename it. Typing `#tag` or `!!` while renaming adds a tag or sets the priority; typing a category replaces the one it had.
- Right-click a task for **Rename**, **Priority ▸**, **Deadline ▸** (Today, Tomorrow, In a Week, Pick a Date…, Remove Deadline), **Repeat ▸** (Never, Every Day, Every Weekday, Every Week, Every Month), **Category ▸** (None or one category), **Tags ▸** (tick or untick a tag, or **New Tag…**), **Add Note… / Edit Note…**, **Snooze ▸** (Tomorrow, Next Week, Next Month, Pick a Date…), **Archive** and **Delete**.
- **Notes:** a note shows as one grey line under the title. Click it to read the rest. It stays on this Mac and is never sent to Claude.
- **Search:** ⌘F (or the magnifier) opens a field above the list. It matches the start of words in titles, tags and notes, so `lisb` finds a task whose note says Lisbon. Esc clears it.
- **Snooze:** a snoozed task waits in the archive ("Snoozed · back Mon, Dec 14") and comes back onto your list, open, on that day. If its deadline was earlier than that day, the deadline moves to that day, so it doesn't come back already overdue.
- **Next steps:**
  - A task with a link shows **↗ Open <site>** under its title. Click it to open the page.
  - Add, change or remove a link with right-click ▸ **Add Link…** / **Edit Link…** / **Remove Link**. There, a bare `site.com/page` works too.
  - Tasks without a link show **✦ Ask Claude how to start** when you rest the pointer on them or select them. It opens a new chat in the Claude desktop app, or at claude.ai in your browser if the app isn't installed, with the task (and its deadline, if any) already typed in. Nothing is sent until you click; you press send in Claude yourself.
  - Right-click ▸ **Ask Claude How to Start** does the same for any task.
- A task with a deadline shows "Today", "Tomorrow", a weekday within the next week, or a date. Past deadlines on open tasks show a red "Overdue": click it to move the date to **Today**, **Tomorrow**, **In a Week** or a picked day, or to **Remove Deadline**. Deadlines don't change the order. With several selected: **Tick or Untick**, **Archive**, **Snooze**, **Category** (one category, or None, for all of them) and **Delete**.
- Type `#` in the add field to pick from your tags, most used first. Categories show their colour dot; plain tags show `#`. Keep typing to narrow the list, ↑↓ to choose, Tab or Return to add it, Esc to close it.
- Click a tag or category on a task to show only tasks with it. Click × on the "Showing" token, or press Esc, to show everything again.
- **Archive Done** (or ⇧⌘⌫) moves every finished task to the archive. Nothing is deleted.
- The list shows open tasks first, sorted High → None and then by the order you added them. Done tasks sit at the bottom.
- **⌘Z** undoes the last change and **⇧⌘Z** redoes it. That includes deletes, archiving and restoring, ticks, renames, tag changes and history edits.

**Archive** (for tasks that aren't for now):
- **Park a task:** right-click ▸ **Archive**, or select tasks and press ⌃⌘A. It leaves the list and the calendar but keeps its title, tags, priority, deadline and link.
- **Finished tasks:** **Archive Done** (⇧⌘⌫) moves them all to the archive.
- **Untouched tasks:** an open task that hasn't been added, edited, ticked or restored for 30 days counts as untouched. The morning brief counts them ("· 2 untouched") and its **Review** goes through them. Nothing is ever archived without your click.
- **Review** (the brief's **Review**, or Tasks ▸ **Review Tasks…**): overdue tasks first (longest overdue first), then untouched ones (oldest first), one at a time. Each says why it's there, e.g. "Overdue since Oct 23 (41 days)". Press one key:
  - **T** Today: it's due today.
  - **K** Keep: it stays, and the 30-day clock starts again. On an overdue task, Keep asks for a new date instead: **T** Tomorrow, **W** Next Week (Monday), **P** Pick… (a date field, then Set), **N** No Date, **Esc** Back.
  - **S** Snooze: it waits in the archive until next Monday, then comes back by itself (an earlier deadline moves to that Monday).
  - **D** Done, **A** Archive.
  - **1** / **2** / **3** / **0**: Low / Medium / High / no priority, without moving on.
  - **→** Skip (decide next time), **Esc** Stop. What you decided stays decided; ⌘Z in the list undoes one decision at a time.
- **Open the archive:** click **Archived N** at the bottom left, or press ⇧⌘A. Parked tasks come first, then finished ones (struck through), newest first.
  - Type in the search field to narrow it: every word you type must start a word of the task or one of its tags, so `ren pass` finds "Renew passport" and `fit` finds Fitness tasks.
  - **Restore** with the ↺ button, Return on a selected task, a double-click, or right-click ▸ **Restore**. Return in the search field restores the top result. A restored task comes back **open**, even if it was finished, so recurring jobs are easy to bring back.
  - ⌫ or right-click ▸ **Delete for Good** deletes it (⌘Z still brings it back).
  - Esc clears the search, then a second Esc goes back to the list. So does **‹ Back to Tasks** or ⇧⌘A.
- **Bring one back while typing:** once you've typed three letters in the add field, archived tasks that match show up under it ("In your archive"). Press ↓ to pick one and Return to restore it, or click it. Without ↓, Return adds your text as a new task as usual.

**Needs you today** (the brief under the date):
- On your first open each day it lists what's overdue, due today or High priority, and how many tasks are untouched for 30+ days, e.g. "1 overdue · 2 due today · 2 untouched". It's worked out by fixed rules, not AI.
- **Show just these** narrows the list to the urgent ones (Esc or **Show everything** to go back). **Review** goes through overdue and untouched tasks one at a time (above). × hides the brief until tomorrow.
- **Plan my day with Claude** (or ⇧⌘P) opens a new Claude chat with up to 15 of your open tasks typed in: titles, priority, deadlines and tags, never notes. You press send in Claude yourself.

**Reminders:** Settings ▸ Reminders ▸ **Remind me about deadlines**. macOS asks for permission the first time. You get one notification a day at the time you choose (9:00 to start), only on days with something due or overdue. Open the app at least once a week to keep them coming.

**Menu bar and Quick Add:**
- The checklist icon in the menu bar opens a small panel: add a task, or tick off what needs you today.
- ⌃⌥Space from any app opens a floating "Add a task" field. Return adds it, Esc closes it. Both can be turned off in Settings.

**Deadlines in Apple Calendar** (off until you turn it on): Settings ▸ Calendar ▸ **Show deadlines in Calendar**. macOS asks for Calendar access the first time. The app then keeps its own calendar, "Super Simple Todo", with one all-day event per open task that has a deadline: the task's title only, no notes, tags or links. It's **On My Mac** unless you choose an account under **Where** (an iCloud account syncs it to your iPhone too). It only goes one way: change a date in this app, not in Calendar, where edits are replaced. Ticking, archiving or deleting a task, or removing its deadline, removes its event. Turning it off deletes that calendar (after asking); no other calendar is touched.

**Siri, Shortcuts and Spotlight:** two actions, ready with no setup:
- "Add a task to Super Simple Todo" (or "New Super Simple Todo task"): Siri asks what the task is, and `#tag`, `!!` and `@fri` work as in the add field. It answers with what it added, e.g. "Added “Buy printer ink” (Purchases, due today)."
- "What's due in Super Simple Todo": reads out the morning brief's list.
- Both appear in the Shortcuts app and in Spotlight (type "Add a task"). They run on this Mac without opening the window.

**Desktop widget (Needs You Today):** right-click the desktop ▸ **Edit Widgets…**, search "Super Simple Todo", and drag Needs You Today out in small, medium or large. It shows what's overdue, due today or High priority, in the brief's order, with category colours. In medium and large, the circle on each row ticks the task off: it leaves the widget at once and is ticked in the app within seconds (or when you next open it). The widget refreshes whenever your tasks change and at midnight. It sees only titles, priorities, deadline days and categories, never notes or links.

**Shortcuts** (also listed in Settings ▸ Keyboard Shortcuts):
- ⌘N: new task (jumps to the add field)
- ↓ in the add field: into the list. ↑ / ↓: move the selection; ↑ on the first task goes back to the add field
- Space: tick or untick the selected tasks
- Return: rename the selected task (Esc stops), or go to the add field when nothing is selected
- ⌫: delete the selected tasks (⌘Z brings them back)
- ⌃⌘A: archive the selected tasks (in the archive: restore them)
- ⇧⌘A: open or leave the archive
- #: tag suggestions in the add field (↑ ↓ to pick, Tab or Return to add)
- Esc: close the suggestions, clear the tag filter, or (in the archive) clear the search and go back
- ⌘1 / ⌘2 / ⌘3: Low / Medium / High priority for the selected tasks; ⌘0: no priority
- ⌥⌘1 / ⌥⌘2 / ⌥⌘3: Tasks / Calendar / Activity tab
- ⇧⌘⌫: Archive Done
- ⌘F: search the list
- ⇧⌘P: Plan my day with Claude
- In a review: T / K / S / D / A, → skip, Esc stop
- ⌃⌥Space: Quick Add from any app
- ⌘,: Settings

**VoiceOver:** each task reads as its title, then done or not done, priority, category, tags, deadline and link. Its actions (VO-⌘-Space) tick it, rename it, open its next step or filter by a tag.

**Calendar tab:**
- **Month grid:** each day shows up to three dots in the priority colors of tasks due that day. Grey dots are done tasks. A small green check marks days you finished something.
- **Moving around:** the ‹ › arrows or a sideways swipe change the month, and **Today** jumps back.
- **Day details:** click a day to see what's due (tick tasks right there) and what you finished.

**Activity tab:**
- **Summary line:** how many tasks you completed today and this week.
- **Ticked off by category:** one thin bar showing how the tasks you finished in the range split across categories, with each category's count below (and "No category" in grey). Click a segment or a name to jump to the Tasks tab showing only that category's tasks (Esc shows everything again). Each tick counts, so a repeating task counts every time; a task counts under the category it had when you ticked it.
- **Chart:** a bar chart of what you did each day (Added, Completed, Deleted, Unticked, Priority changed) over 7, 14 or 30 days. Hover a bar for that day's numbers.
- **Timeline:** every action with its tags.

**Editing history** (this never changes your tasks):
- Select entries and press ⌫ to delete them.
- Right-click or double-click an entry to edit its task name, action, date and time, or tags.
- To delete all history: Settings ▸ History ▸ **Clear History…**
- ⌘Z in the main window undoes any of these.

**Settings (⌘, or the gear):**
- **Hide done tasks.**
- **Reminders:** on or off, and the time.
- **Calendar:** show deadlines in Apple Calendar, and where (On My Mac or an account).
- **Menu Bar and Quick Add:** show the menu bar icon; the ⌃⌥Space shortcut.
- **Your Data:** what's stored and where, **Show in Finder**, **Export…**, the daily backups (**Show Backups**, **Restore…**) and **Delete All Data…** (it also deletes the backups; ⌘Z in the main window brings the rest back until you quit).
- **Tags and Categories:** add, rename, delete, or drag to reorder. Click the dot beside a tag to give it a colour (making it a category), change the colour, or make it a plain tag again. Renaming or deleting updates every task that has it, and renaming also updates your history.
- **History:** how many actions are recorded, and **Clear History…**

## Your data

Everything stays on your Mac, in `~/Library/Application Support/Super Simple Todo/`:
- `Tasks.json`: your tasks, archived ones included (marked with the date they were archived)
- `Tags.json`: your tags, in order
- `Categories.json`: which tags are categories, and their colours
- `Activity.json`: the history behind the Activity tab
- `Widget/Snapshot.json` and `Widget/Ticks.json`: what the desktop widget shows (titles, priority, deadline day, category; no notes or links) and the ticks it hands back

The app saves after every change, in the background, and waits for the last save when you quit. If a save ever fails (a full disk, a locked folder), an alert says so and the footer shows **Not saved** until it works again; your changes stay in the window meanwhile, and **Export…** saves a copy elsewhere. If a file is ever damaged and can't be read, the app keeps it as `Tasks.unreadable-<date>.json` (or the equivalent for the other files) and starts fresh, rather than overwriting it.

**Daily backups:** each day you open the app, it saves a copy of everything (the same file Export… makes) in `Backups/` inside that folder, named by date, and keeps the last 14. To go back to one: Settings ▸ Your Data ▸ **Restore…**, pick a day, then **Replace** (everything becomes that day's) or **Merge** (adds what you'd lost, keeps the rest). ⌘Z undoes it. The backups stay on this Mac, so they guard against mistakes and damaged files, not a lost or broken Mac: for that, Export… to another disk now and then.

## Refresh the README screenshots

```bash
./tools/screenshots.sh
```

This builds the app, runs a separate test copy (with its own app ID) on generated sample data, and saves `docs/images/tasks.png`, `calendar.png` and `activity.png`. Keep the window on a Retina screen for sharp images. Your real tasks are never read. The first run may ask you to allow screen recording for your terminal.

## Trying it on sample data

Two launch options, for testing and screenshots. Neither touches your real data:

```bash
open "build/Build/Products/Debug/Super Simple Todo.app" --args -TasksFile /path/to/Tasks.json -StartTab activity
```

- `-TasksFile`: read and write tasks from that file. `Tags.json`, `Categories.json` and `Activity.json` come from the same folder.
- `-StartTab calendar` or `-StartTab activity`: open on that tab.
- `-Appearance dark` (or `light`): use that look whatever the system setting, for checking dark mode.

## Redraw the icon

```bash
swift tools/MakeIcon.swift Icon-1024.png
```

Then scale the result into `Super Simple Todo/Assets.xcassets/AppIcon.appiconset`. See [SYSTEM-DESIGN.md](SYSTEM-DESIGN.md).

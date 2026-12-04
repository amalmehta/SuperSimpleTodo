<img src="docs/images/icon.png" width="96" align="left" alt="Super Simple Todo icon">

# Super Simple Todo

A calm, very simple Mac checklist: one list, colour-coded categories, a morning "needs you today" brief, deadline reminders, repeating and snoozed tasks, a calendar, a desktop widget, and a chart of what you got done.

<br clear="left">

<p>
  <img src="docs/images/tasks.png" width="270" alt="Tasks tab: a serif date heading, a Needs you today brief, then hairline rows with thin priority bars, tinted category labels (Home, Work, Health, Learning, Fun), deadline labels and a folded note">
  <img src="docs/images/calendar.png" width="270" alt="Calendar tab: a month grid with dots on days that have deadlines, and the selected day's tasks below">
  <img src="docs/images/activity.png" width="270" alt="Activity tab: a bar of tasks ticked off by category, actions per day as stacked bars, and a timeline below">
</p>

<p><img src="docs/images/widget.png" width="364" alt="Needs You Today desktop widget: 1 overdue, 2 due today, 1 high priority, each row with a tick circle, a category dot and Overdue, Today or High at the right"></p>

Type `Run 5k #fitness !! @fri` → a Medium-priority task tagged Fitness, due Friday. `#work`, `#health`, `#purchases` and the other categories show as a tinted label, and Activity shows how what you finish splits across them. `@daily` makes it repeat. Each morning a brief shows what's overdue, due today or High priority, and **Plan my day** hands that list to Claude (you press send). Reminders, ⌘F search, notes, Snooze, a menu bar panel and ⌃⌥Space Quick Add are in [the guide](docs/INSTRUCTIONS.md). Paste a link into a task and it shows underneath as the next step; tasks without one offer **Ask Claude how to start**. Type `#` to pick a tag, click a tag to filter (Esc clears it), double-click to rename, ⌘Z to undo. Right-click ▸ **Archive** parks a task that isn't for now; **Archived** at the bottom brings it back, and so does typing its name again. The brief's **Review** goes through overdue and month-old tasks one at a time, one key each (Today, Keep, Snooze, Done, Archive; 1–3 for priority), and asks for a new date when you keep an overdue one. While you type, a quiet chip suggests a category (Tab takes it). Click a red **Overdue** to move its date. Optional extras: deadlines in Apple Calendar, Siri and Shortcuts ("Add a task to Super Simple Todo", "What's due in Super Simple Todo"), and a **Needs You Today** desktop widget you can tick from. Everything is saved in the background and copied to a daily backup (the last 14 are kept).

| Bar at the left | Priority | Type |
|---|---|---|
| Terracotta | High | `!!!` |
| Blue | Medium | `!!` |
| Pale blue | Low | `!` |
| None | None | — |

```mermaid
flowchart LR
    You((You)) --> Tasks[Tasks tab] & Calendar[Calendar tab] & Activity[Activity tab] & Settings["Settings (⌘,)"]
    Tasks & Calendar & Activity & Settings --> Store[TaskStore]
    Store --> Tasks & Calendar & Activity
    Tasks --> Archive["Archive (⇧⌘A)"] --> Store
    Store --> Saver["Background save"] --> Files[("Tasks.json · Tags.json · Categories.json · Activity.json")]
    Saver --> Backups[("Backups/ · one a day, 14 kept")]
    Menu["Menu bar · ⌃⌥Space"] --> Store
    Store --> Brief["Needs you today"] --> Claude["Plan my day (Claude, on click)"]
    Store --> Notify["Deadline reminders (macOS)"]
    Store --> Cal["Apple Calendar (opt-in, one way)"]
    Store <--> Widget["Desktop widget (snapshot · ticks)"]
    Siri["Siri · Shortcuts · Spotlight"] --> Store
```

**Docs**
- [How to set up, run and use it](docs/INSTRUCTIONS.md)
- [System design](docs/SYSTEM-DESIGN.md)
- [What's where](docs/FILE-STRUCTURE.md)
- [Prompt log](docs/PROMPTS.md)

## How it was built

How this was built and how it works, with diagrams: [docs/HOW-IT-WAS-BUILT.md](docs/HOW-IT-WAS-BUILT.md)

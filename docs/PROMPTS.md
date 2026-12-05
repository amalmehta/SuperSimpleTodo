# Super Simple Todo — Prompt Log

The prompts given in each session, word for word and in order, each with a line on what it led to. Started on 2026-11-14. Earlier sessions weren't logged; their decisions are recorded in [super_simple_todo.md](../super_simple_todo.md).

## 2026-11-14 — Archive old tasks and bring them back

1. > super_simple_todo: update this existing project. It's already built, so change what's here rather than starting it again.
   >
   > What I want changed, in my words:
   > create the ability to archive old tasks and pull them back when relevasnt
   >
   > How to go about it:
   > - Read super_simple_todo.md and follow its META-INSTRUCTIONS, then the README and docs, and work the way the project already does.
   > - Edit what's here in place. Before rewriting a file wholesale or deleting anything, show me what would change and wait for my yes.
   > - Keep the README and docs in step with what changes, and add a CHANGELOG line if the project keeps one.

   Led to two rounds of design questions, then the archive: right-click ▸ Archive (⌃⌘A), Archive Done replacing Clear Done, a bar offering tasks untouched for 30+ days, a searchable "Archived N" screen in the Tasks tab, and archived tasks offered under the add field while typing. 12 new tests (85 in all) and a run on sample data.

2. Answers in the question widget (round 1): "Open tasks not for now" and "Tasks that went stale"; come back "By hand, from a searchable archive" and "Offer it while I type"; "Toggle on the Tasks tab"; Clear Done should "Archive instead".

   Set what goes in the archive, how tasks come back, where it lives, and that Clear Done archives.

3. Answers in the question widget (round 2): "A quiet nudge I accept"; "No edits for 30 days"; "Mixed, open ones first".

   Set the untouched-task bar, the 30-day definition with a saved last-edit date, and the archive's order.

## 2026-11-30 — Ten improvements, compared with Claude Duet

1. > super_simple_todo: update this existing project. It's already built, so change what's here rather than starting it again.
   >
   > What I want changed, in my words:
   > find 10 things to improve further. compare to claude duet capacilities (search online), if you dont know
   >
   > How to go about it:
   > - Read super_simple_todo.md and follow its META-INSTRUCTIONS, then the README and docs, and work the way the project already does.
   > - Edit what's here in place. Before rewriting a file wholesale or deleting anything, show me what would change and wait for my yes.
   > - Keep the README and docs in step with what changes, and add a CHANGELOG line if the project keeps one.

   Led to reading Anthropic's Claude Duet announcement (it reaches out first, sends a morning brief, shows what needs you, follows up), checking the code for what was missing, and ten proposals in the question widget.

2. Answers in the question widget (round 1): all four "reach out" ideas (Morning brief, Deadline notifications, Snooze until a date, Plan my day with Claude); all four capture ideas (Menu bar quick add, Search the list, Repeating tasks, Notes on a task); both spec gaps (Opening animation, Privacy in Settings) plus "also revamp on the ui/ux"; "Everything I ticked now".

   Set the scope: all ten, in one pass, plus a UI revamp. Three revamp mockups followed.

3. Answers in the question widget (round 2): "B · Editorial list"; the current UI is "Too colourful", "Too dense" and has a "Generic look"; the must-have is "Deadline notifications".

   Led to the editorial revamp and the ten features, notifications first; 16 new tests (101 in all), a run on sample data, and these docs.

## 2026-11-30 — Category flags

1. > super_simple_todo: update this existing project. It's already built, so change what's here rather than starting it again.
   >
   > What I want changed, in my words:
   > make a flag for fun / work / hobbies / health / etc (different categories)
   >
   > How to go about it:
   > - Read super_simple_todo.md and follow its META-INSTRUCTIONS, then the README and docs, and work the way the project already does.
   > - Edit what's here in place. Before rewriting a file wholesale or deleting anything, show me what would change and wait for my yes.
   > - Keep the README and docs in step with what changes, and add a CHANGELOG line if the project keeps one.

   Led to reading the spec (tags had replaced sections on 2026-10-21 at the owner's request) and asking, in the question widget, what a category should do that a tag doesn't.

2. Answers in the question widget (round 1): "See it at a glance", "One area per task", "See my balance" and "A fixed set, not freeform"; "Coloured tags, one each"; starters "Home", "Learning", "People" and "Just the four" (conflicting); "Tinted label".

   Set the shape: a category is a tag with a colour, one per task, shown as a tinted label. The conflicting starter answer was asked again.

3. Answers in the question widget (round 2): "All seven"; "Pick the main one"; "Bar on Activity"; "Fold into categories".

   Led to Categories.swift and Categories.json, the one-per-task rule in the store, tinted labels, right-click ▸ Category, colour dots in Settings, the Activity balance bar, 13 new tests (114 in all), a run on sample data in light and dark, new screenshots, and these docs.

4. > Install it

   (The next-step button.) Installed the Release build in /Applications. That turned up a bug: the unit tests' host app had opened the real data folder, so the categories setup had already run there during a test run (the data was left exactly as the install would have).

5. > Yes, fix it here

   (The next-step button.) Test runs now use a throwaway temp folder and skip the background jobs; a new test checks the path, and a before/after fingerprint of the real files showed them unchanged across a full test run (115 tests).

6. > merge it

   Merged PR #4 into main with a merge commit, like the earlier PRs.

7. > improve this even more

   Led to checking the code for real gaps and proposing them in the question widget, with "use it a few days first" as the recommendation.

8. Answers in the question widget: "Use it a few days first", plus "Category for many tasks at once", "Colour dots in # suggestions", "Click the balance bar to filter", and "You drive, I watch"; then, asked about the conflict, "Build the three now".

   Led to the three changes, one new test (116 in all), and a hands-on check of the category menus, filtering and the new pieces.

## 2026-12-02 — "0, 2, 3": two additions, three improvements, and a Purchases category

1. > super_simple_todo: update this existing project. It's already built, so change what's here rather than starting it again.
   >
   > What I want changed, in my words:
   > 0, 2, 3
   >
   > How to go about it:
   > - Read super_simple_todo.md and follow its META-INSTRUCTIONS, then the README and docs, and work the way the project already does.
   > - Edit what's here in place. Before rewriting a file wholesale or deleting anything, show me what would change and wait for my yes.
   > - Keep the README and docs in step with what changes, and add a CHANGELOG line if the project keeps one.

   Read as the shared N,N,N shortcut (0 to cut, 2 to add, 3 to improve). Led to reading the code and counting how the real data is used (no titles read): 8 of 14 open tasks untouched for 30+ days and all dismissed with Not Now, 5 overdue, nothing archived, no Time Machine, and every save on the main thread. Two additions and three improvements were proposed in the question widget, each with what it rests on and what would prove it wrong.

2. Answers in the question widget: add "Review stuck tasks" and "Daily automatic backups"; improve "Fix overdue in place", "Check the unchecked by hand" and "Background save + failure alert"; Not Now on all 8 because "I still mean to do them"; "No, nothing backs it up".

   Set the scope: all five. Review leads with Today and Keep. A throwaway timing test measured the main-thread cost of a change before touching the save code.

3. > should be a "purchases" category

   (Sent mid-way.) Led to two questions in the widget, then a Purchases category in its own olive colour, checked by script for contrast and distance from the other seven.

4. Answers in the question widget: "Its own: errands & money"; "A category, one area".

   Set the colour family (olive, between green and amber) and that existing data gets Purchases once.

5. > keep going

   (After the build had stalled on a heavily loaded Mac.) Led to splitting the three slowest SwiftUI bodies so they type-check in seconds instead of minutes, then the hands-on pass on a test copy, which found and fixed the untouched bar's wrapping buttons, a Review sheet too wide for the window, unnamed Review buttons, and no VoiceOver route to the Overdue menu.

6. > Yes, install it

   Led to installing the Release build in /Applications.

7. > do it

   Led to committing the work (d259038), with no attribution lines.

8. The create-PR command (repository, branch and base named, not a draft).

   Led to pull request #6.

## 2026-12-04 — "1, 3,3": one cut, three additions, three improvements

1. > 1, 3,3

   Read as the shared N,N,N shortcut (1 to cut, 3 to add, 3 to improve). Led to reading the code and counting how the real data is used (no titles read): activity on 14 of 58 days, 3 overdue tasks kept in Review without a new date, 9 of 10 completions with no category, priority changes in bursts, and notes, links and repeats unused. Seven ranked options were proposed in the question widget, each with what it rests on.

2. Answers in the question widget: cut "Fold it in (Recommended)"; add "Desktop widget (Recommended)", "Deadlines in Apple Calendar" and "Siri / Shortcuts / Spotlight"; improve "Review fixes stale dates (Recommended)", "Suggest a category on add" and "Priority keys in Review".

   Set the scope: all seven.

3. Answers in the question widget: "Rarely use ⌃⌥Space" (so Siri and Shortcuts are worth adding); "On My Mac, iCloud opt-in" (where the calendar lives); "Titles" (the widget shows titles, with a tick button per row).

   Led to the build: the brief taking over the untouched bar, Review's dates and priority keys, the category chip, Calendar sync, two Siri actions and the Needs You Today widget, 21 new tests (158 in all), and fixes to two older tests that depended on timing and on the project's folder.

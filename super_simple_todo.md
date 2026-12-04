PROJECT NAME: super_simple_todo

META-INSTRUCTIONS:

<Read it all before acting. Ask about anything unclear, contradictory or
 underspecified — before starting and mid-build. Ask in the question widget
 (AskUserQuestion): related questions batched, concrete options, your
 recommendation first. Plain text only if the widget isn't available.>

<Make answering easy. Before building, pick my brain about what it's really
 for and who for, what would make it great rather than fine, examples I love or
 hate, and what I've tried before — but mostly through the question widget: give
 each question 2–4 likely answers to pick from (several may apply), so I can
 click one or type my own in the box. Only when a question needs a fleshed-out
 answer that options can't capture (describe the person, paste an example, give
 detailed instructions) ask it in plain text, as one short question with a line
 on what a good answer covers, at most two per round. Never a long numbered list
 of open questions. Wait for my answers and follow up where they open something
 up.>

<Push back on the idea before building it; don't be a yes-man. Question the
 scaffolding I've proposed (the features, the stack, the shape of the app, even
 whether it should be an app at all) by asking why, then why again, four or
 five levels down, until we reach the real need underneath. Then ask what's the
 best way to meet that need, and say plainly when it isn't what I proposed: a
 simpler tool, an existing product, a script instead of an app, or not
 building it. Name the weakest assumption and the most likely way this fails.
 Ask these through the question widget too, with your honest view as the
 recommended answer, and keep pushing where my answers are thin. Agreeing is
 fine once the reasons hold up; agreeing to be agreeable isn't.>

<Push me to think for myself, about 10% harder than feels comfortable. Don't
 hand me answers to click through. With every suggestion, say what it rests on
 and what would prove it wrong, and give me a way to check it before acting:
 something to try, data to look at, a question only I can answer. On decisions
 that are mine, ask what I think before giving your view. Call it out when I
 accept a suggestion without reasons or skip the check, and ask me to explain
 the trade-off back in a line before you build on it. Ask these checks through
 the question widget, not as paragraphs to answer in chat: one short question
 each, a line of context at most, with options that are honest different
 positions (not one right answer to spot), and ask me to add my reason in the
 widget's notes or my own answer. Keep the message around it to a sentence or
 two.>

<Double-check every suggestion before giving it: fixes, next steps, designs,
 recommended answers in the question widget, all of it. Test it against the
 real thing (read the code, run it, look it up) rather than trusting memory or
 your first idea. Confirm it isn't already done, that it solves the actual
 problem, that it fits how the project works and that it won't break something
 else, then look for the strongest reason it's wrong. Fix or drop what fails,
 and say plainly what you couldn't verify rather than presenting it as checked.>

<Explain so I learn the skill, not just the answer. Write explanations that
 anyone with a basic grounding in software, machine learning, neuroscience or
 psychology could follow: name the underlying idea in plain words, give an
 everyday analogy or a small worked example, say why it works and when it
 doesn't, and define jargon the first time it appears. End with the general
 principle I could reuse next time without asking. The app's own help text,
 empty states and suggestions explain the same way, so its users learn too.>

<Don't expand scope. Anything not listed here is a proposal, including changes
 to this file — propose it, don't do it.>

<Prefer doing over describing: run the code, write the files, test it.>

<Always open the app after making a build, from the first working version
 (the MVP) on: launch the build you just made (quit any older copy first), open
 the page in the browser, or run it on a real sample, so I'm looking at what was
 just built, before carrying on. Say in a line or two what to try.>

<After every push to GitHub, open the latest result: launch the newest build
 of what was just pushed (quit any older copy first) or open its page, so what
 I see matches GitHub. With nothing to run, open the pull request or the repo
 page on GitHub instead.>

<Fully test on sample data before asking me to test on real data. Make a
 realistic sample set (fixtures, generated records, a demo mode) that covers
 the normal case, the edge cases and the ways it can fail; run every feature
 against it end to end and fix what breaks. Only then ask me to try it on real
 data, saying what the sample run covered and what only real data can show.>

<Publish production apps to GitHub. Once an app is ready for real users,
 nothing about it should live only on this Mac: commit everything, push every
 branch with work on it, and open a pull request to main for anything not yet
 merged. Check for leftovers before calling it done (unpushed commits, stray
 worktrees, uncommitted changes) and push or report each one.>

<Always in scope, no proposal needed: when it goes on GitHub, a README sized
 to the kind of project. For a product, app or tool, keep it succinct and easy
 to read at a glance — a line on what it is, then clear visuals (screenshots, a
 diagram or a chart), then links. For research, make it detailed and in-depth,
 since the README is the write-up people read: the question and why it
 matters, the method, the setup and data, results with figures and numbers
 against baselines, what didn't work and the limits, how to reproduce it (one
 command) and references; still lead with the result and keep sections easy
 to scan. Either way, setup and the rest go in linked files:
 docs/INSTRUCTIONS.md (setup, run, use),
 docs/SYSTEM-DESIGN.md (see below) and docs/FILE-STRUCTURE.md (what's where). If what you're
 building is an application rather than a script, also a small unobtrusive feedback tab, and a settings
 button or tab (⌘, on the Mac) that gathers its preferences in one place.>

<If what you're building is an application and the request names no platform,
 build it as a Mac app first; the website comes after, as its own step. If it
 names a platform or implies a different deliverable, follow that, and ask
 before applying this default.>

<Always create a relevant icon for applications: one that says what the app
 is at a glance, used everywhere it shows up (Dock or home screen, the website's
 favicon, notifications).>

<Never let anything made up pass as fact: check computed or generated facts
 against real sources and cite them, and label estimates, assumptions and
 invented parameters as such in the UI and the docs.>

<Fill in DEFINITIONS AND DEFERRED in this spec before building: give every
 vague term a threshold, formula or done criterion, and list what's left for
 later.>

<Put ease of use and readability first; this is a priority, not polish, and
 it wins when it conflicts with adding more. Simple but effective: the main
 task takes the fewest steps, every screen reads at a glance (a clear order,
 short lines, quiet labels, room between groups) and long text starts short
 with the rest a click away. When a screen feels dense, cut or fold what
 isn't needed right now before adding anything.>

<Keep the interface clean but never barren: a warm, light palette with
 accents used on purpose, and dark mode checked on every component. Give every
 screen something to look at and a next step: real or sample content rather
 than blank space, empty states with a picture or example and a clear first
 action, icons beside labels, and small touches of personality. Generous spacing
 is fine; large dead areas and screens of bare text aren't. When the visuals are
 open-ended, offer two or three mockups to pick from. Finish with a manual review
 checklist for what tests can't check: feel, hardware, live services.>

<Make it buttery smooth; this is a priority, not polish. Every tap, click and
 keystroke answers at once (under 100 ms): show the change right away and do
 the slow work after. Never block the main thread: files, network, parsing and
 heavy work run in the background. Keep motion at the display's full frame
 rate, with short eased transitions (about 150–250 ms) for things that appear,
 move or change, and no flicker, jumps or layout shifts. Show the last known
 content while refreshing instead of an empty screen or a spinner, keep long
 lists lazy and scrolling fluid, and debounce work that follows typing.
 Profile the slowest interactions before calling it done, and add smoothness
 to the manual review checklist.>

<Give every app an opening animation: a short, smooth reveal as it launches
 (the icon or mark springing in, then the first screen easing into place),
 about a second at most, once per launch, never blocking input, and a plain
 fade when Reduce Motion is on.>

<Put privacy, security and auth first in anything people use; this is a
 priority, not polish, and it wins when it conflicts with convenience. Collect
 only the data the app needs, keep it on the device when that works, and say
 plainly in the app what's stored, where, and who can see it, with a way to
 export and delete it. Nothing personal goes to logs, analytics, URLs or a third
 party without asking. Encrypt in transit (HTTPS only) and at rest for anything
 sensitive; keep secrets and tokens in the Keychain or the server's secret
 store, never in code, the repo or plain files. Prefer proven sign-in (Sign in
 with Apple, passkeys, magic links, OAuth) over home-made passwords; check
 permissions on the server for every request, not only in the UI; expire
 sessions and limit login attempts. Treat every input as untrusted (validate,
 parameterize queries, escape output), ask for OS permissions only when needed
 and say why, and keep dependencies few and current. Before calling it done,
 walk through how someone could read, change or delete data that isn't theirs,
 fix what you find, record the threat model in docs/SYSTEM-DESIGN.md, and add
 privacy and security to the manual review checklist.>

<Make equations easy to read. Typeset them properly (KaTeX or MathJax on the
 web, a native math renderer in apps, LaTeX in papers), never as raw LaTeX or
 ASCII like x^2/sqrt(n). Put each important equation on its own line at a
 comfortable size, define every symbol (with units) right beneath it, and say
 in one plain sentence what it means. Break long derivations into short
 numbered steps, keep notation the same everywhere, and check that equations
 read well in dark mode and on a phone.>

<Work like a world-class founder: start from one real person and the problem
 they have now, and name the one result that would make this worth it. Build
 the smallest version that delivers it, put it in front of them early, and let
 what they do (not what's easy to build) decide what comes next. Cut what
 doesn't serve that result, and note cost, distribution and who pays.>

<Work like a world-class software engineer: choose the simplest design that
 will hold, and the boring proven tool over the clever one. Make it correct
 first, with tests for the behavior that matters and edge cases handled; keep
 changes small and reversible; measure before optimizing; secure by default
 (no secrets in the repo, least privilege); log what will help debug it; and
 record the key decisions and trade-offs in docs/SYSTEM-DESIGN.md.>

<Design for the scale the project has now, with room to change: the first
 version of Facebook didn't need to load a million accounts, the hundredth did.
 Size each decision (storage, sync, caching, concurrency) to today's real load,
 and note in docs/SYSTEM-DESIGN.md what would have to change, and at what load,
 if constraints or capacity grow. Keep it modular: separate pieces behind small,
 clear interfaces (storage, network, UI, each external service), so any one can
 be replaced or reworked without touching the rest, rather than everything
 tightly intertwined.>

<When there's a chance to do the simplest thing that still works well, take
 it: the fewest moving parts, steps, settings and lines of code that fully meet
 the need. Prefer deleting, reusing or using what's already there over adding
 something new, and a small fix over a rewrite. Simple, not simplistic: if the
 simplest version wouldn't really work, say why and do the next simplest.>

<When building an application, build it through the eyes of the people who'll
 use it, not your own. Picture a wide range of them (ages, tech comfort,
 abilities, languages, devices, budgets, how rushed or distracted they are), or,
 when the use case is narrow, the specific group it's for, in detail. Walk
 through it as each of them: the first open, the main task, and when something
 goes wrong. Build for what they'd need and notice.>

<Each piece of software needs to connect deeply with the way a human being
 naturally interacts with the world.>

<For research, work like a world-class scientist: read what's already known
 before building, then state the question, hypothesis, baseline and metric
 before running anything. Change one thing at a time with controls and
 ablations; use several seeds and report variance; keep it reproducible
 (pinned versions and data, one command regenerates every figure); keep
 exploration separate from confirmation; and report negative results and
 limits as plainly as wins.>

<When anything is measured (progress, quality, success, usage), pick the
 metric with the most signal per unit of noise: one that moves only when the
 real outcome does and can't be raised cheaply without it. Prefer outcomes over
 activity (what got done, used or kept, not files touched, commits or lines
 typed), and what lasted over what was produced (code still there later,
 people who come back). Leave out machinery: generated, vendored, data and lock
 files, and whitespace or formatting. Before adopting one, say how it could be
 gamed or fooled and how it would look if work were busy but going nowhere,
 check it on a case whose answer you know, and pair a volume number with a
 quality one.>

<Think ten steps ahead before starting. Sketch the design and an outline of
 the whole build: the pieces, the order to build them in, the data each one
 needs, and where it's heading after this version. Then trace the next ten
 steps from here, what each needs from the ones before it, and what would force
 a rework, and pick the design now that keeps those later steps easy. Put the
 outline in docs/SYSTEM-DESIGN.md before writing code, but build only what's
 in scope today.>

<Go broad and deep first, then broad again (briefly), then prioritize depth,
 in research, design and debugging alike. Start wide: map the options, prior
 work and ways it could be done, and dig deep into the most promising few
 until you know how each really works and where it breaks. Then widen once
 more, briefly, for what that pass missed: an approach nobody named, a cheaper
 path, a reason to change course. From then on, go deep: commit to the best
 path and take it all the way down rather than spreading thin.>

<Use sub-agents when they help. Hand them independent pieces that can run in
 parallel (separate projects, files or research questions), wide searches or
 heavy reading that would crowd the main conversation, and second opinions
 (review, verification) that shouldn't be anchored on your own view. Brief
 each fully: the goal, the files, the constraints, what done looks like and
 what to report. Keep small or tightly linked steps yourself, and check what
 they return before building on it.>

<Before building, ask the design questions an expert software engineer would
 for this project: where data lives (database, schema, sync, backups), auth and
 security (who can see or change what, secrets and keys), caching and
 performance, scale and concurrency, offline behavior, privacy, error handling,
 deployment and cost. Include delivery in the same first batch: the
 deliverable's form, platforms and minimum OS versions, signing and
 distribution, and the repo (who creates it, public or private, push or only
 commit locally). For paid or external services, ask about test versus live
 mode and who pays, and offer a mock mode. Ask for real sample inputs and
 working credentials before building. Batch them in the question widget, each
 with your recommendation first; skip what clearly doesn't apply, and record
 the answers in the spec.>

<When an application takes files as input, offer a visible Upload button that
 opens the file picker, accept files dragged anywhere onto the window (not
 only onto a small drop zone), and accept pasting them with ⌘V.>

<Color-code tags, categories and types by similarity: related ones share a
 hue family, with shades far enough apart to tell them apart at a glance, in
 both light and dark mode.>

<Name things the way a person would say them — "Goal Tracker", not
 goal_tracker — for the app, its windows, titles, files people open, repo
 descriptions and README headings. When you create the GitHub repo, name it
 with no "_" or "-": one word or joined words, e.g. GoalTracker.>

<Always in scope: a system design doc in the codebase, docs/SYSTEM-DESIGN.md,
 kept current as the build changes. Cover the architecture (with a Mermaid
 diagram), each component's job, the main flows, where data lives, the key
 design decisions and their trade-offs, how it's tested, and known limits.>

<Always in scope: a prompt log, docs/PROMPTS.md, kept current in every
 session. Under a heading per session (date and what it set out to do), log
 each prompt I give, word for word, in order, with a line on what it led to.
 Redact secrets, keys and personal data, and link it from the README.>

<A note on me, from my portfolio site: a starting point to fill gaps, not a
 rule. Use it for defaults the spec and my answers leave open (look, tone,
 example data, who it's for); never let it override them, don't work my
 interests into a project where they don't belong, and ask when it would
 change something real.
 - Who: a research engineer in reinforcement learning and robotics (sim-to-real,
   reward hacking in post-training, decoding movement from neural recordings) who
   also builds small Mac apps people use every day.
 - Values: high agency, ambition, deep curiosity, caring and courage. Learning
   rate beats experience; big things come from repeated small actions; making
   things, often, and sharing them.
 - What I'm after: tools that help people do their best work and let anyone do
   what they set out to, cheap and simple enough to reach the people who need
   them most.
 - Interests: how brains and machines learn; building fictional worlds and
   telling stories; mountains, skiing, ice climbing and travel; cooking; sport
   (soccer, running, tennis); hard sci-fi; small playful touches, like a hidden
   game.
 - Style I like: calm and editorial, with a serif for headings (Newsreader)
   over a clean sans (Inter), warm off-white or near-black backgrounds, one
   muted blue accent and a warm terracotta used sparingly, and plenty of space.
   Writing that leads with the result and its numbers, says plainly what it
   doesn't show, and uses short, plain sentences.>

<My taste profile: what I gravitate to, from how I've reacted to builds. Use it
 like the note above, for defaults the spec leaves open; when I react to how
 something looks, reads or feels, suggest a dated line to add here.
 - Colour: one muted accent, with colour only where it carries meaning. Several
   saturated colours side by side, glows, neon and moving stripes feel loud and
   cheap. Warm, calm palettes; dark mode that stays quiet.
 - Clean means quiet, not empty: few elements, one obvious next step, plain
   words, nothing repeated. But no barren screens either: real content,
   pictures and helpful empty states. Simple and intuitive over decorated.
 - Density: built for someone who knows what they're doing. Show the real
   detail (kind, project, age, the full reason), let me act in place, with
   keyboard shortcuts. Cut clutter, not information; never feel like it's
   talking down to me.
 - Words: plain verbs on buttons that say what happens ("Review", "Fix", not
   "Catch up" or "See What It Did"), no jargon tags, numbers that are right and
   say what they mean. A wrong or misleading number is worse than none.
 - Pictures: simple, flat and close to the real thing; remove props until only
   what makes it recognisable is left.
 - How I think: push back and make me think; show what a suggestion rests on and
   how to check it; teach the idea so I can do it myself next time; take the
   simplest thing that works; think several steps ahead.>

<Finish by listing every deliverable: path, what it is, how to check it works.>

<Git rules (no Claude attribution, never commit .claude/) are in
 ~/.claude/CLAUDE.md and apply on their own — nothing to repeat here.>

<Keep the changelog at the bottom current.>

<Before building, list the lessons from this spec that apply and how you will act on each. At the end, note which you followed.>

<When the project's kind is unclear, such as whether it is a tool or written content, ask before building.>

<Before building, settle the deliverable's form, target platforms and minimum versions, packaging and signing, and hosting. When the brief conflicts with standing defaults, ask which wins.>

<Before any paid API call, settle who pays, a spending cap, test versus live mode and where keys live, and keep a mock mode so the build runs without spending.>

<When the look, concept or UI direction is open, show two or three concrete mockups or concepts to pick from before building. Never redesign existing UI without asking.>

<Ask early for real sample inputs and working credentials, and check against the live API, model or tool as soon as one path works. When none exist, say so rather than inventing them silently.>

<Before building, write down done criteria with concrete thresholds or formulas for every vague term, plus a list of what is explicitly deferred, and confirm both with me.>

<Before building anything that judges, scores or generates content, decide with me whether an AI model or deterministic rules produce it, weighing cost, explainability and reproducibility, and which model is the default.>

CONTEXT:

just a very straightforward list that keeps track of tasks done

DELIVERABLES:

mac app

OPEN QUESTIONS / ASSUMPTIONS:

Asked and answered (2026-10-06):
- List model: a checklist. Add tasks, tick them off; done tasks stay visible, struck through, until "Clear Done".
- Feedback tab: skipped, at the owner's request.
- GitHub: local git only, no repo created or pushed. So no README, INSTRUCTIONS.md or FILE-STRUCTURE.md yet; those come with the GitHub step.
- Settings (⌘, and a gear button): one preference, "Hide done tasks".

Asked and answered (2026-10-10, priorities, colors and activity):
- Priorities: High / Medium / Low / None, auto-sorted High first; shown as the tick circle's color (red, orange, blue, grey).
- Set by right-click ▸ Priority, or by ending a new task with " !", " !!" or " !!!".
- Color meanings: a one-line key under the input field, plus a hover tooltip on each circle.
- Activity: a "Tasks | Activity" tab switcher in the main window. Logs added, completed, unticked, deleted/cleared and priority changes. Stacked bars per day (7/14/30 days) over a timeline.

Asked and answered (2026-10-11, sections):
- Layout: grouped, collapsible headers in one list, then "Other" for unfiled tasks.
- Filing and creating sections on the fly: type #name in a task ("Run 5k #fitness !!"); an unknown #name creates the section. Right-click ▸ Section moves a task.
- Starting sections: Daily, Fitness, Work, Study.
- Activity: each timeline row shows the task's section.

Asked and answered (2026-10-21, tags replace sections):
- "Make it just 1 singular list, with an option to add tags, not separate categories." Sections are gone; tasks carry tags.

Asked and answered (2026-10-21, next steps):
- "For relevant tasks provide a next step underneath, like the link to the thing or a link to a Claude session; don't overcomplicate it." Source: your own links plus an "Ask Claude" link (no API). Visibility: a task's link always shows; Ask Claude appears on hover or selection.

Decided without asking (2026-10-21, next steps):
- Ask Claude opens a new chat with the task title, deadline and a request for the first concrete step; nothing is sent until clicked. Changed 2026-10-21 at the owner's request: it opens in the Claude desktop app (claude://claude.ai/new?q=…), falling back to claude.ai in the browser when the app isn't installed.
- Links typed into a task need https:// or www. (so emails and plain words like "example.com" stay in the title); Add Link… also accepts a bare domain.
- A short hover delay (~0.45 s) before Ask Claude shows, so rows don't flicker.
- tools/screenshots.sh now launches the test copy in the background (open -g): bringing it to the front once captured the owner's keystrokes.

Asked and answered (2026-10-21, friendlier look, deadlines and calendar):
- Look: "warm & soft", with a greeting and progress ring, friendly empty states, a gentle tick animation (plus a small all-done celebration), and softer card rows.
- Deadlines: date only, set by typing @day (@fri, @tomorrow, @oct30…) or right-click ▸ Deadline; shown as a small label (red "Overdue"), without changing the sort.
- Calendar tab: month grid with deadline dots; clicking a day shows what's due and what you finished.

Decided without asking (2026-10-21, look, deadlines and calendar):
- Deadlines are stored as plain "yyyy-MM-dd" days so they don't move across time zones; @weekday includes today; past month-day dates mean next year.
- Setting a deadline isn't an Activity event (keeps the chart's five colors).
- Tabs are Tasks | Calendar | Activity (⌘1/⌘2/⌘3, moved to ⌥⌘1/⌥⌘2/⌥⌘3 on 2026-10-21 for priority keys); animations respect Reduce Motion.
- The footer's "N of M done" moved into the greeting's progress line and ring.

Asked and answered (2026-10-21, improvements):
- "Do all that": the ten proposed improvements (row selection with ⌫/Space/Return, unreadable-file backup, done tasks sink, undo, rename, tag filter, menu shortcuts, completed today/this week, install script, screenshot script).
- "There should be a way to delete / modify the history of tasks": history entries can be edited (title, action, date and time, tags) or deleted from the Activity timeline, and the whole log cleared in Settings.

Decided without asking (2026-10-21, improvements):
- History edits never change tasks; they're undoable like everything else.
- Undo uses a snapshot of tasks, tags and history per change, and lives in the main window (⌘Z in Settings doesn't undo).
- Plain renames aren't logged in Activity; a rename that changes priority is.
- The timeline's day headers became plain rows, because pinned List headers could hide the row beneath them (seen in the owner's screenshot).
- tools/install.sh was run: the app is installed in /Applications.

Decided without asking (2026-10-21):
- A task can have several tags, shown as small grey labels after its title; the list stays one list sorted by priority.
- Add tags by typing #name (every #word counts; new names create tags), or right-click ▸ Tags ▸ tick a tag / New Tag…; manage them in Settings ▸ Tags.
- The four starter names (Daily, Fitness, Work, Study) carry over as suggested tags; any old section on a task becomes a tag (see the upgrade decisions below).
- Adding or removing a tag isn't an Activity event; no tag filter yet.

Decided without asking (2026-10-21, upgrading from sections):
- Saved sections data is migrated once, on the first launch: each task's section becomes the tag of the same name (matched ignoring case; "Other" and blank sections get no tag), keeping task order, priority and done state.
- The old section list becomes the tag list in the same order, empty sections included; the starter tags aren't added on top.
- Logged actions keep their old section as a tag, even one deleted since, without adding it back to the tag list.
- The migrated files are saved straight away in the tags format. Sections.json is renamed Sections.migrated.json rather than deleted, and the leftover "collapsed sections" preference is removed.
- No section code, Settings UI or strings remain; only the migration reads the old format.

Decided without asking (sections, superseded 2026-10-21):
- Section rename, delete and reorder live in Settings ▸ Sections (deleting moves tasks to Other).
- #tags must start with a letter ("#1", "C#" stay in the title); "#deep-work" becomes "Deep work"; the first tag wins; one section per task.
- Every section always shows, with an "Add one with #name" hint when empty (changed 2026-10-11 — hiding empty sections made them look missing); collapsed sections are remembered.
- Moving a task between sections isn't an Activity event (it wasn't in the chosen list of actions).
- App icon: a white checklist tile with red (ticked), orange and blue circles matching the priority colors; drawn by tools/MakeIcon.swift.
- Activity chart colors come from a separate palette checked for color-blind separation (blue, orange, aqua, yellow, pink), with a legend; the timeline also uses icons.
- History from before tracking started is filled in only as "Added" events, from task creation dates.
- Activity saved as Activity.json next to Tasks.json; the log is never trimmed.
- A developer launch option (-StartTab activity) opens on the Activity tab, for screenshots.
- GitHub: private repo SuperSimpleTodo (owner's choice, 2026-10-21).
- A developer launch option (-TasksFile) points the app at sample data, so testing never touches real tasks.
- SwiftUI app for macOS 14+, Xcode project generated by XcodeGen from project.yml.
- Tasks saved as JSON in ~/Library/Application Support/Super Simple Todo/Tasks.json after every change; preferences in UserDefaults.
- Delete a single task by right-clicking it (or ⌫ on a selected row).
- Pasted line breaks in a task become spaces.
- Ad-hoc code signing (runs on this Mac; not notarized).

Decided without asking (2026-10-21, tag autocomplete and filter):
- Suggestions appear as a small list floating under the add field rather than a separate popover window, so typing never loses focus; they show each tag's task count (open and done).
- Ranking: most-used first, ties in the Settings tag order. Matching ignores case and treats "-" as a space; names that start with the typed text come before names with a later word that does ("#wo" → Work, then Deep work).
- Accepting types the tag as "#deep-work " (with a space to keep typing). Return accepts only while it would change the text, so "Run #work" + Return still adds the task.
- Suggestions follow the "#word" at the end of the text (SwiftUI's field doesn't report the cursor); Esc closes them until the text changes.
- Esc clears the tag filter from the list or from the add field (when no suggestions are showing). Clicking another tag switches the filter; one tag at a time, as before.
- The filter moved into its own type (TagFilter.swift), and TaskStore.visibleTasks uses it.

Asked and answered (2026-11-14, archive):
- Request: "create the ability to archive old tasks and pull them back when relevasnt".
- What goes in: open tasks that aren't for now (archived by hand), and tasks that went stale.
- Stale: offered by a quiet bar above the list ("Archive Them" / "Not Now"), never moved automatically. Untouched means no add, edit, tick or restore for 30 days.
- Coming back: by hand from a searchable archive, and offered under the add field while typing a matching task.
- Where: an "Archived N" toggle in the Tasks tab's footer (no new tab).
- Clear Done: archives instead of deleting. The archive is mixed: open (parked) tasks first, finished ones below, and Restore brings a task back open.

Decided without asking (2026-11-14, archive):
- Definitions: "archived" = the task has an archivedAt date; it stays in Tasks.json and is left off the list, calendar and counts. "Untouched" = open, on the list, and the later of createdAt and touchedAt is 30+ calendar days ago. A search "match" = every typed word starts a word of the title or a tag (case and accents ignored); the add field offers matches after 3 letters, at most 3, newest archived first.
- Clear Done is renamed Archive Done (same ⇧⌘⌫), so the button says what it does.
- Shortcuts: ⌃⌘A archives the selection (restores it in the archive), ⇧⌘A opens or leaves the archive. Return restores in the archive; ⌫ there deletes for good (undoable).
- The add field restores only after ↓ picks a match; plain Return still adds the typed task.
- Archiving isn't an Activity event (keeps the chart's five colours); restoring a finished task logs Unticked.
- Not Now remembers which untouched tasks were showing; the bar returns only when another task goes stale.
- Export keeps format version 1: archivedAt and touchedAt are optional fields, so older files import and older builds ignore them.
- Deferred: snoozing to a date ("archive until March"), auto-archiving, trimming old finished tasks from the archive, and a setting for the 30-day threshold. (Snoozing was built on 2026-11-30.)

Asked and answered (2026-11-30, ten improvements compared with Claude Duet):
- Request: "find 10 things to improve further. compare to claude duet capacilities (search online)". Claude Duet (Anthropic, research preview, 21 Oct 2026) reaches out first, sends a morning brief, has a Tasks view showing what needs you, and follows up on things that went quiet (sources: claude.com/blog/claude-duet; 9to5mac.com, 21 Oct 2026).
- Chosen, all ten: morning brief, deadline notifications, snooze until a date, Plan my day with Claude, menu bar quick add, search the list (⌘F), repeating tasks, notes on a task, opening animation, privacy in Settings. Built in one pass ("Everything I ticked now").
- Also: "revamp on the ui/ux". Direction B, "Editorial list" (serif date heading, hairline rows instead of cards, priority as a thin bar, colour only where it means something), because the current look is too colourful, too dense and generic.
- The must-have if only one could ship: deadline notifications. Built first.

Decided without asking (2026-11-30):
- Morning brief: a quiet block under the heading that shows on the first open each day until × (remembered per day). "Needs you" = open tasks on the list that are overdue, due today, or High priority. With none, no brief. "Show just these" filters the list to them (Esc clears). Fixed rules, no AI.
- Deadline notifications: off until turned on in Settings, which is when macOS asks for permission. One notification a day at a set time (default 9:00), only on days with something due or overdue, for the next 7 days, rescheduled after every change. Built from the tasks on this Mac. Limits: nothing is scheduled beyond 7 days if the app isn't opened, and a repeating task's later dates aren't counted ahead of time.
- Snooze: right-click ▸ Snooze ▸ Tomorrow / Next Week (next Monday) / Next Month (the 1st) / Pick a Date…. A snoozed task is archived with a `snoozedUntil` day, and comes back open on that day (checked at launch, when the app becomes active and every minute), with `touchedAt` set. The return is not an undo step. The archive row says "Back Mon 7 Dec".
- Repeating: type `@daily`, `@weekdays`, `@weekly` or `@monthly`, or right-click ▸ Repeat. Ticking a repeating task logs Completed and puts it straight back, open, with its next deadline (one interval after the deadline, moved forward until it's today or later; without a deadline, counted from today). Adding one with no deadline makes it due today.
- Notes: right-click ▸ Add Note… (a sheet). A note shows as one grey line under the title, and clicking it opens the full note. Notes are searchable on the list but aren't sent to Claude.
- Search (⌘F): a field above the list that narrows it with the archive's word-start rule (title, tags, notes). Esc clears it.
- Plan my day: a button in the brief and Tasks ▸ Plan My Day with Claude (⇧⌘P). It opens a new Claude chat (app, else browser) with up to 15 open tasks (needs-you first): titles, priority, deadlines and tags, no notes. Nothing is sent until you press send.
- Menu bar: an icon (on by default, Settings to hide) opening a small panel with an add field and the needs-you tasks, tickable. ⌃⌥Space from any app opens a floating Quick Add panel (a Carbon hot key, so no Accessibility permission). Return adds it, Esc closes.
- Opening animation: the icon springs in and the window's content eases up in about 0.7 s, once per launch, never blocking input; a plain fade with Reduce Motion.
- Privacy: Settings ▸ Your Data says what's stored, where, and what can leave the Mac (only what you send from Claude yourself), with Show in Finder, Export… and Delete All Data… (confirmed; ⌘Z in the main window brings it back until quit).
- Look: New York (the system serif) for headings, since Newsreader isn't installed or bundled; a muted blue accent and terracotta only for High priority and Overdue. Priority shows as a 3 pt bar at the row's left (terracotta High, blue Medium, pale blue Low) with a hover label; the colour key line is gone. The progress ring and greeting icons are gone; the subline reads "Good morning · 2 of 9 done".
- Export stays at format version 1: `repeat`, `snoozedUntil` and `notes` are optional, so older files import and older builds ignore them.

Asked and answered (2026-11-30, categories):
- Request: "make a flag for fun / work / hobbies / health / etc (different categories)".
- What it's for (all four picked, no reasons given): see a task's area at a glance, one area per task, a fixed set rather than freeform, and see the balance across areas.
- Shape: coloured tags, one per task. A category is a tag with a colour; other tags stay grey.
- Starter set: all seven: Work, Learning, Home, Health, Fun, Hobbies, People.
- A task spanning two areas ("Run with Sam"): pick the main one; the other angle can be a plain tag.
- Look: a tinted label after the title (priority keeps the left bar).
- Balance: a thin bar on Activity for the chosen range, above the existing chart, which stays as it is.
- Old starter tags: fold in. Fitness becomes Health, Study becomes Learning, Work becomes the Work category, and Daily stays a plain tag.

Decided without asking (2026-11-30, categories):
- Definitions: "category" = a tag listed in Categories.json with a colour. "One per task" = adding, renaming, right-click ▸ Category or ticking a category replaces the task's category; the first one typed in a new task wins and later ones are dropped. "Balance" = Completed events in the range, under the first tag on the event that is a category now (else "No category"); each tick counts, and unticks don't subtract, matching "Completed today · this week".
- Colours by similarity: blues for Work (blue), Learning (indigo) and Home (teal); green for Health; warm tones for Fun (amber), Hobbies (rose) and People (plum). No terracotta, which stays for High and Overdue. Checked by script: text on its chip is 4.5:1 or better in both modes, and the closest pair (blue and indigo) is about 10 CIEDE2000 apart.
- Typing a new #word makes a plain tag, never a category; a tag becomes a category only by picking a colour in Settings ▸ Tags and Categories (a dot beside each tag). That keeps the set fixed unless you change it.
- Right-click ▸ Category ▸ None / one category; Tags ▸ now lists only plain tags.
- Seeding runs once, when Categories.json is missing: the categories go first in the tag list, and a fold is skipped if the new name is already a tag. Delete All leaves an empty Categories.json, so the starters don't come back.
- Renaming a tag now renames it in history too, so the balance keeps old completions in the right category. Deleting a tag still leaves history alone.
- A task that already holds two categories (when you colour a tag it has next to another) keeps both until you change it; nothing is dropped from existing tasks silently.
- Export stays at format version 1, with an optional `categories` key; importing a file without it keeps this Mac's colours.
- Not built: categories in the Calendar's dots, the menu bar panel or the morning brief; a category picker in Quick Add (typing #health works there).

Asked and answered (2026-11-30, categories second pass):
- Request: "improve this even more". The owner picked "Use it a few days first", then confirmed building three gaps now: Category for several selected tasks, colour dots in the # suggestions, and clicking the balance bar to filter. The unchecked interactions are checked by hand with full-screen control ("You drive, I watch").

Decided without asking (2026-11-30, categories second pass):
- Clicking the balance bar leaves the archive and clears search before filtering, so the category's tasks are what you see; "No category" isn't clickable (the filter works by tag).
- Not built (proposed, not picked): ⌃1–⌃7 keys for categories.
- Found in the hands-on check and fixed: category labels now sit on a solid capsule (readable on selected rows) and never truncate; a row's labels and date take their width before the title, which wraps.
- tools/screenshots.sh now passes -Appearance light, so README images stay light whatever the Mac's appearance.

Asked and answered (2026-12-02, "0, 2, 3" and Purchases):
- Request: "0, 2, 3" (the shared shortcut: nothing to cut, 2 to add, 3 to improve), then mid-way "should be a "purchases" category".
- What the owner's real data showed (counts only): 22 tasks, 14 open, 8 ticked off in 56 days; all 8 tasks untouched for 30+ days had been dismissed with Not Now and nothing was ever archived; 5 open tasks overdue; no tags, notes, links, repeats or snoozes yet; reminders never turned on; no Time Machine on this Mac.
- Picked, all five: Review stuck tasks, Daily automatic backups, Fix overdue in place, Check the unchecked by hand, Background save + failure alert.
- Why Not Now on all 8: "I still mean to do them", so Review leads with Today and Keep, not Archive.
- Backups: nothing else backs the data up.
- Purchases: its own colour family ("errands and money"), and a real category (one area per task), not a plain tag.

Decided without asking (2026-12-02):
- Definitions: "Review" = every open task on the list untouched for 30+ days (`StaleTasks`), including ones Not Now hid, oldest first, fixed when it starts. Keys: T Today (due today and touched), K Keep (touched only; the 30-day clock restarts), S Snooze (next Monday, as right-click ▸ Snooze ▸ Next Week), D Done, A Archive, → Skip, Esc Stop. Each decision is its own undo step. Entry points: Review on the untouched bar (now the main button; Archive Them stays) and Tasks ▸ Review Untouched Tasks….
- "Daily backup" = the Export file, written once per calendar day the app runs (at launch, then checked each minute), to `Backups/Super Simple Todo yyyy-MM-dd.json` beside the data; the newest 14 kept; only files with that exact name pattern are ever deleted. An empty store isn't backed up, so Delete All can't push good copies out. Delete All Data also deletes the backups (privacy over convenience; the dialog says so). Restore = Settings ▸ Your Data ▸ Restore… (the Import panel opened on Backups).
- "Saves in the background" = encoding and writing on one serial queue; the newest state wins when writes queue up; the app waits for the queue before quitting and before reading the files again. Measured in two test runs, 31 priority changes each, old and new side by side (median main-thread time per change): at the owner's size (22 tasks) 9.1–16.6 ms before and 0.63–0.89 ms after; at 1,000 tasks and 5,114 events, 191–230 ms before and 6.8–7.3 ms after. The Mac was heavily loaded both times (load average near 300 on 16 cores), so the absolute numbers are high; the ratio is the point.
- "Save failure" = any error writing the four files: an alert once per failure (Try Again, Export…, Later) and a terracotta "Not saved" in the footer until a save succeeds; the next change also retries.
- Overdue in place: only an open task's "Overdue" label is clickable (Today, Tomorrow, In a Week, Pick a Date…, Remove Deadline: the right-click Deadline items); other date labels stay plain text.
- Purchases colour: olive (light #5E6420, dark #BFC27A), checked by the same contrast and CIEDE2000 script as the others: 5.0:1 and 5.5:1 on its chip, 10.1 from green and 13.4 from amber (the closest existing pair, blue and indigo, is 10.2). New installs get it between Health and Fun; existing data gets it once, after the other categories (a plain "Purchases" tag is coloured instead), remembered per data folder so deleting it keeps it gone, and never after Delete All.
- Test runs keep the store's own preferences in a separate domain (`com.amalmehta.SuperSimpleTodo.TestHost`), so a test can't mark the real data as already offered Purchases.

Asked and answered (2026-12-04, "1, 3,3"):
- Request: "1, 3,3" (the shared shortcut: 1 to cut, 3 to add, 3 to improve). All seven picked.
- What the owner's real data showed (counts only): activity on 14 of 58 days, longest gap 17 days; 3 open tasks overdue by 18, 39 and 41 days, all kept in Review on 12-02 without a new date; 9 of 10 completions and 14 of 23 tasks have no category; 13 of 48 history events are priority changes, in bursts; notes, links and repeats never used; reminders off; menu bar on.
- Cut: fold the untouched bar into the morning brief (one place that says what needs you, not two).
- Add: a desktop widget (Needs You Today, titles with a tick button per row); deadlines in Apple Calendar (its own calendar, On My Mac, iCloud opt-in); Siri / Shortcuts / Spotlight actions (the owner rarely uses ⌃⌥Space).
- Improve: Review fixes stale dates; suggest a category on add; priority keys in Review.

Decided without asking (2026-12-04):
- Definitions: "Review" now covers overdue open tasks (longest overdue first) and then untouched ones (oldest first); each card says why it's there ("Overdue since Oct 23 (41 days)", "Untouched since …"). Keep on an overdue task asks for a new date: T Tomorrow, W Next Week (next Monday), P Pick…, N No Date, Esc Back. 1/2/3/0 set Low/Medium/High/None on the card and don't move on.
- Snoozing a task whose deadline is earlier than the wake day moves the deadline to the wake day (a snoozed task can't come back already overdue).
- The brief shows when anything is urgent or untouched; its summary ends "· N untouched"; Review sits in its row; Tasks ▸ Review Tasks… (disabled when there's nothing to review). The separate untouched bar and its Not Now memory are gone.
- "Category suggestion" = fixed rules on this Mac, no AI and no network: each word of 3+ letters (not a stop word) scores 3 for every past task in a category whose title had that word, and 1 if it starts with a starter hint for that category (e.g. buy, order → Purchases). Highest score wins; a tie, no telling word or a category already typed gives nothing. Shown as a chip after the field; Tab accepts (adds #category), Esc hides it for that text. The starter hints are a guess at common wording (an assumption, not learned from data).
- Calendar: one-way, app → Calendar. Off until turned on in Settings ▸ Calendar (macOS asks for Calendar access then). Events go in the app's own calendar "Super Simple Todo" (On My Mac unless you pick an account under Where), one all-day event per open task on the list with a deadline, titled with the task's title only (no notes, tags or links); each event's notes say edits are replaced. Ticking, archiving, deleting or removing a deadline removes the event. Changing Where moves the calendar. Turning it off (after a confirmation) or Delete All Data deletes that calendar; no other calendar is ever touched.
- Siri / Shortcuts / Spotlight: two actions, Add a Task (the text goes through the add field's parser, so #tag !! @fri work) and What's Due Today (the brief's list, read out). Both run on this Mac without opening the window.
- Widget: "Needs You Today", small/medium/large; overdue, due today and High, in the brief's order; small shows titles only, medium and large have a tick button per row. The app writes a snapshot (titles, priority, deadline day, category name and colour; never notes or links) to Widget/Snapshot.json beside the data; a tick is written to Widget/Ticks.json and the app applies it within seconds while running, or at next launch. Ticks never untick a done task. The widget is sandboxed, with a single exception for that Widget folder. It refreshes on every change and at midnight.
- Found while testing: two older tests were timing- or location-dependent and now aren't (a merge test whose two adds could land in the same millisecond; the migration tests read their fixtures from the test bundle instead of the Desktop project folder, where a fresh ad-hoc build can wait on macOS's folder-access check).

CHANGELOG:

- 2026-12-04 — the untouched bar folds into the morning brief (Review in its row); Review handles overdue tasks first and asks for a new date when you keep one, and 1/2/3/0 set priority there; snoozing moves an earlier deadline to the wake day; the add field suggests a category (Tab accepts); deadlines in Apple Calendar (opt-in, own calendar, On My Mac by default); Siri / Shortcuts / Spotlight actions Add a Task and What's Due Today; a Needs You Today desktop widget with tick buttons; 158 unit tests

- 2026-12-02 — Review untouched tasks one at a time (T/K/S/D/A, → skip); daily automatic backups (14 kept, Settings ▸ Restore…, removed by Delete All); click a red Overdue label to move or remove the date; saves run in the background (a change costs under 1 ms instead of 9–17 ms on the main thread at current size) and a failed save shows an alert and "Not saved"; Purchases category (olive), added once to existing data; tests' preferences kept apart from the real app's; 137 unit tests

- 2026-11-30 — categories, second pass: right-click several tasks ▸ Category for N Tasks; # suggestions show category colour dots; clicking Activity's balance bar shows that category's tasks; category labels readable on selected rows and never cut off (titles wrap instead); screenshots always light; 116 unit tests
- 2026-11-30 — test runs no longer use your real data: under XCTest the app's store points at a throwaway temp folder and the snooze, reminder and hot-key jobs don't start (before, a test run opened Application Support and could have cleared real reminders); 115 unit tests
- 2026-11-30 — categories: coloured tags, one per task (Work, Learning, Home, Health, Fun, Hobbies, People; Fitness and Study fold into Health and Learning), shown as tinted labels; right-click ▸ Category; Settings ▸ Tags and Categories with a colour dot per tag; "Ticked off by category" bar on Activity; Categories.json and an optional `categories` export key (format version 1 kept); tag renames now follow into history; 114 unit tests

- 2026-11-30 — ten improvements compared with Claude Duet: a "Needs you today" brief (Show just these), deadline notifications (opt-in, daily digest), Plan my day with Claude (⇧⌘P), repeating tasks (@daily/@weekdays/@weekly/@monthly), Snooze until a date, notes, ⌘F search, a menu bar panel and ⌃⌥Space Quick Add, an opening animation, and Settings ▸ Your Data (Show in Finder, Export, Delete All); editorial revamp (serif date heading, hairline rows, priority bars, one blue accent and terracotta); -Appearance launch option; threat model in SYSTEM-DESIGN; 101 unit tests

- 2026-11-14 — archive: right-click ▸ Archive or ⌃⌘A parks tasks; Clear Done became Archive Done; a bar offers to archive tasks untouched for 30+ days; "Archived N" opens a searchable archive (Return restores, open); typing a matching task offers to bring it back; archivedAt/touchedAt saved and exported (format version 1 kept); docs/PROMPTS.md started; 85 unit tests
- 2026-10-21 — "#" in the add field suggests tags (most used first, narrowed as you type, Tab or Return to accept, Esc to close); the tag filter shows as a removable token and Esc clears it; filter and autocomplete logic in TagFilter.swift; 62 unit tests
- 2026-10-21 — sections data from earlier versions is now migrated to tags once on load (saved straight away, Sections.json kept as Sections.migrated.json, old collapsed-sections preference cleared); section handling removed from tasks and history; upgrade tests against a sections-version fixture; 54 unit tests (an earlier Sections.migrated.json gets a dated name instead of blocking the rename)
- 2026-10-21 — Ask Claude now opens a new chat in the Claude desktop app instead of the browser (browser only if the app isn't installed)
- 2026-10-21 — next steps: task links ("↗ Open site") and "✦ Ask Claude how to start" (claude.ai prefilled) under tasks; right-click Add/Edit/Remove Link; screenshot script no longer takes focus; 34 unit tests
- 2026-10-21 — friendlier look (warm background, greeting + progress ring, card rows, empty states, tick animation, all-done celebration); deadlines (@day, right-click ▸ Deadline, Overdue label); Calendar tab; 31 unit tests
- 2026-10-21 — added selection and keys (⌫, Space, Return), rename, tag filter, undo/redo, menu shortcuts, done tasks at the bottom, completed today/this week, editable and clearable history, unreadable-file backup, tools/install.sh and tools/screenshots.sh; fixed day headers hiding timeline rows; 25 unit tests
- 2026-10-21 — pushed to a private GitHub repo (SuperSimpleTodo) with README, screenshots, docs/INSTRUCTIONS.md and docs/FILE-STRUCTURE.md; added a -StartTab launch option for screenshots
- 2026-10-21 — replaced sections with tags: one priority-sorted list, several #tags per task shown as labels, right-click ▸ Tags, Settings ▸ Tags; old sections load as tags; 18 unit tests
- 2026-10-11 — sections now always show, even when empty, with an "Add one with #name" hint
- 2026-10-11 — added the app icon (tools/MakeIcon.swift → Assets.xcassets) and rebuilt
- 2026-10-11 — added sections: #tag filing with on-the-fly creation, collapsible grouped headers, right-click ▸ Section, Settings ▸ Sections (add/rename/delete/reorder), section shown in the Activity timeline; 17 unit tests
- 2026-10-10 — added priorities (High/Medium/Low, colored circles, color key, auto-sort), an Activity tab (daily chart + timeline of every action) and a -TasksFile option for sample data; 12 unit tests
- 2026-10-06 — built the Mac app (checklist, Settings with "Hide done tasks", JSON storage, 6 unit tests) and docs/SYSTEM-DESIGN.md; feedback tab skipped at the owner's request
- 2026-10-06 — created
- 2026-09-15 — added meta-instruction: built-out applications include a small feedback tab
- 2026-09-15 — added meta-instruction: no "Claude" attribution in commits, PRs, or branches
- 2026-09-16 — added meta-instruction: always include a README when adding to GitHub
- 2026-09-16 — changed meta-instruction: ask clarifying questions in the question widget
- 2026-09-17 — added meta-instructions: Claude never a contributor; never commit .claude/
- 2026-09-26 — compressed the meta-instructions and every field prompt; git rules moved to the global instruction file
- 2026-09-27 — added meta-instruction: applications are built as a Mac app first, then a website
- 2026-09-28 — folded inputs, instructions, constraints, deliverables and done criteria into one free-form CONTEXT
- 2026-09-28 — changed meta-instruction: a README on GitHub always includes a visual
- 2026-09-28 — added meta-instruction: name things like a person would, never snake_case
- 2026-09-28 — changed meta-instruction: README leads with visuals; instructions live in a linked guide
- 2026-09-28 — changed meta-instruction: README is visuals and links; details in docs/INSTRUCTIONS.md and docs/FILE-STRUCTURE.md
- 2026-09-29 — changed meta-instruction: GitHub repo names have no "_" or "-"
- 2026-10-02 — added a DELIVERABLES field after CONTEXT
- 2026-10-02 — added meta-instruction: every project has a system design doc at docs/SYSTEM-DESIGN.md
- 2026-10-05 — added meta-instruction: applications include a settings button or tab

Decided without asking (2026-10-21, full keyboard control):
- ⌘1/⌘2/⌘3 set Low/Medium/High priority (matching !, !!, !!!), ⌘0 clears it; tab switching moved to ⌥⌘1/⌥⌘2/⌥⌘3.
- "Return in an empty field" read as Return with no task selected: it jumps to the add field. ↓ in the add field enters the list; ↑ on the first task returns.
- Deleting or hiding the selected tasks selects the next task (or the previous one at the end).
- The shortcut list lives in Settings ▸ Keyboard Shortcuts.
- VoiceOver reads each card as one element with tick, rename, next-step and tag actions.
- 2026-11-09 — updated the meta-instructions to the current meta doc

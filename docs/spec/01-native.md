# AMS Big 12S native 3.1 — written specification

Native SwiftUI rebuild of the web app (v2.43). iPhone and iPad, iOS 18+, bundle `io.github.marsch124.amsbig12s`, version 3.1 (build 2; 3.0 was build 1). Tone, in everything: a recovery app. Nothing scolds, nothing congratulates, no streaks or scores. The app sends nothing by itself.

Parts specified elsewhere (read them with this file):
- `docs/spec/lane-steps.md` — the Steps list, the step page, questions, the ten kinds of step work, the Traditions list and page, the Traditions log, copying a step out.
- `docs/spec/lane-people.md` — Craving, Starting again, Before we talk, A meeting, Say something, their records, wording and helper rules.

## 1. Where things live

| What | Where |
|---|---|
| Your data | one file `<folder>/big12s.json` in a folder the user chooses in iCloud Drive (Martin's: Documents › 03 Home › 02 IT › 01 SW › AMS S12). |
| Backups and safety copies | `<folder>/BU/` (subfolder of the chosen folder): the daily safety copies and the files made by Create backup (`ams-big-12s-backup-<yyyy-MM-dd>.json`). |
| Before a folder is chosen | the hidden container `iCloud.io.github.marsch124.amsbig12s/Documents` (iCloud Drive, app's own space). Without iCloud: Application Support/AMSBig12S, and Settings says "This device". |
| The book, steps, Traditions, daily passages | read-only JSON in the app: `book.json`, `steps.json`, `traditions.json`, `daily.json` (Resources/Data) |
| Code | GitHub, `marsch124/AMS-Big-12S-Native`. Never real data in the repository. |

### 1.1 Choosing the data folder (3.1)
- Apple only lets an app into a folder the user picked in Files, so the app asks once per device (iPhone, then iPad): a card on Today, "Choose where your data lives", opens the Files picker; the user picks the folder (AMS S12).
- The security-scoped bookmark of the chosen folder is kept per device in UserDefaults, key `dataFolderBookmark`. It is not part of the data file and does not sync.
- Until a folder is chosen the app works in the hidden container place above. On choosing, everything already written there is merged (row by row, section 2.2) into `<folder>/big12s.json`; nothing is lost.
- Settings › "Where your data lives" shows the folder and has "Choose another folder". Switching folders merges the old place into the new one; the old place is left untouched (nothing deleted).
- Create backup saves straight into `<folder>/BU/` and tells the user so. "Bring in a backup from the web app" is unchanged: one-time, by hand (web app Settings › Create backup, then pick that file here); it is not automatic because the web app's data sits inside Safari.
- App icon (3.1): the web app's book again, cream book with a dark bookmark on brown, with "S12" on the cover.

No account, no server. Entitlements: iCloud Documents (container and ubiquity identifiers above).

## 2. The data file

`BigData` (format 1), written as pretty, key-sorted JSON:

- `format` (Int, 1), `savedAt` (ms)
- `lists`: nine lists named as the web app's stores: `notes`, `bookmarks`, `inventory`, `cravings`, `meetings`, `checkins`, `breaks`, `messages`, `tradlog`. Each row is kept as JSON (the web app's own fields, nothing dropped) plus `_mt`.
- `removed`: `"kind/id"` → ms
- `settings`, `position`, `stepPrefs`: one record each, each with its own `_mt`
- `visits`: ascending `yyyy-MM-dd` days the app was opened
- anything else at the top level written by a later version is kept as it was (`extra`)

A file with `format` above 1 is never written; Settings tells the user to update the app, and no safety copy is made from it.

### 2.1 Rows and ids
- ids: `prefix-<time base36>-<random base36>`; prefixes `note`, `bm`, `inv`, `crav`, `meet`, `chk`, `brk`, `msg`, `tlog` (web prefixes where the web app has them).
- Timestamps in rows: ISO-8601 UTC with milliseconds (`2026-11-29T15:04:05.123Z`). `on` fields are local days `yyyy-MM-dd`. Day numbers are whole local days (a clock change cannot move them).
- A row's change time (`changedMs`): `_mt` when present, else the first parseable of `updatedAt`, `createdAt`, `sentAt`, `startedAt` (web rows), else 0.
- Saving a row stamps `_mt`, sets `createdAt` if empty, and `updatedAt` (not on messages or bookmarks; on notes only if the note already has one — a new note's `updatedAt` is set by the editor). Saving clears any removal of that id.

### 2.2 Merge, row by row
Two copies (this device and the file, an iCloud conflict copy, a safety copy, a backup) become one:
- every row from both; for a row both have, the one with the later change time;
- `removed` joined, the later time per key; a removal wins over changes made before it, and a row changed after its removal is back;
- `settings`, `position` and `stepPrefs`: the whole record of the newer side (an empty side loses);
- `visits`: union; `format` and `savedAt`: the larger.

Every write merges with what is on disk first (file-coordinated, `forMerging`), so two devices never overwrite each other. A file on disk that cannot be read is never written over blind: it is copied into Safety copies as `Could not read <stamp>.json` first.

### 2.3 Removals
Removing a row writes `removed["kind/id"] = now`. The toast offers Undo, which saves the row back as it was. Removals older than 60 days are forgotten, at load, together with the row they covered.

### 2.4 Saving and syncing
- Changes are saved after 0.4 s of quiet, immediately when the app goes to the background.
- On return to the app (and Settings › Sync now): ask iCloud for the newest version (waits up to ten seconds), merge it in, write back.
- A watcher (file presenter plus an iCloud query) reloads when another device writes.
- Two devices writing at the same moment: iCloud's conflict versions are merged in and marked resolved.
- Settings shows where the data is kept and an iCloud state: Up to date, Uploading…, Downloading…, Waiting to upload, A newer version is waiting in iCloud, Upload failed / Download failed with the reason. A failed save shows a toast and stays visible.
- A screen-test run (`-uiTesting`) uses a fresh temporary folder, never iCloud.

## 3. Safety copies
- One `Daily yyyy-MM-dd.json` the first time something is saved on a day. The last 30 dailies are kept; others (`Before import …`, `Before restoring …`, `Could not read …`) are kept until removed.
- Each copy is read back and must decode with the same number of rows as what was written; otherwise it is deleted and does not count.
- Settings lists the ten newest with their entry counts. Put it back = merge it into what is here after making a `Before restoring` copy; nothing written since is lost.

## 4. The web app's backup, both ways
- Shape (schema 1): `{ app: "AMS Big 12S", schema: 1, appVersion, exportedAt, includesBookText: false, settings, position, stepPrefs, notes, bookmarks, inventory, cravings, meetings, checkins, breaks, messages, tradlog, visits }`. `_mt` is left out of rows on the way out.
- In: refused with a plain sentence when the file is not JSON, is not `AMS Big 12S`, or has `schema` above 1. A `Before import` safety copy is made first. Then rows are merged (newer wins per id), the place only fills an empty one, visits are joined. Settings from the backup fill every key this device has not set itself; `theme` is dropped (the app follows day and night). `stepPrefs.hidden` and `.custom` are joined, never fewer than either side had. The result line lists the counts.
- Out (Create backup): file name `ams-big-12s-backup-<yyyy-MM-dd>.json`, settings with defaults filled in, step prefs with `hidden` and `custom` present.
- The footer warns that step work can be personal.

## 5. Settings keys (shared between devices; the web app's own names)
`theme` (web only, ignored), `fontSize` 19 (14–30), `lineHeight` 1.65 (1.45 Tight, 1.65 Normal, 1.9 Airy), `typeface` `serif` or `sans` (Book / Plain), `keepAwake` false, `breathSound` true, `sponsorName` `sponsorPhone` `sponseeName` `sponseePhone` `spouseName` `spousePhone` (empty), `soberSince` (`yyyy-MM-dd` or empty), `sponsorRules` (No white flour, No alcohol, No white sugar, No substances that trigger), `sponseeRules` (empty), `helpsList` (Tapping, A workout, Meditation). An empty list is a choice and is kept. Other keys are kept untouched.

Day count: first day inclusive, "Today is day N", cleared with "Clear the first day"; no day set means no count anywhere.

## 6. Navigation and routes
Tabs (sidebar-adaptable on iPad): Today, Read, Steps, Notes, Search. Each tab keeps its own stack. `Route`: `reader(sectionId, para)`, `contents`, `step(id)`, `traditions`, `tradition(id)`, `craving`, `bounce`, `meeting`, `checkin(who)`, `message(who?)`, `notes(filter?)`, `note(id)`, `settings`, `guide`, `whatsNew`. Opening the book at a place switches to Read with that place on top of its stack. Settings is reached from the gear on Today; How it works and What's new are its first two rows. Test and picture launch options: `-tab <today|read|steps|notes|search>`, `-open <craving|bounce|meeting|settings|guide|whatsNew|traditions|message|reader|stepNN|tradNN|checkin-who>`, `-sample`.

## 7. Today
Date line, then top to bottom: the craving row (coral, full width; says "Going on now" while one is open), Continue reading (chapter and percent, tap to resume), Today's passage (picked by local day number from `daily.json`, the same all day, with a button to read it in place), and "What brings you here" — six colour tiles: I want to read (shows the chapter you are in), I'm going to a meeting, I'm meeting my sponsor, I'm meeting my sponsee (the two show the names set in Settings), I want to say something to someone, I want to write something down (opens the note editor). Content is at most 700 pt wide. Each time the app opens a day, that day is added to `visits`.

Colours (`Theme`): Today indigo, Read blue, Steps purple, Traditions brown, Notes orange, Meeting green, Craving coral (0.85, 0.35, 0.19), Write grey, Settings grey; sponsor purple, sponsee amber (0.73, 0.46, 0.09), spouse pink. Apple system colours so they read by day and night. No teal anywhere.

## 8. Read
### 8.1 Contents (Read tab)
Title, edition, Continue reading, Bookmarks (newest first; swipe to remove with Undo; each shows its chapter and the first words), then four groups: Before the chapters, The chapters (numbered), The personal stories, After. A chapter with notes shows an orange note count.

### 8.2 The reader
- Layout: the whole chapter is typeset with TextKit and cut into pages, one page-sized box after another. Page box: width = min(screen, 680) − 2 × 22, height = screen height − 70. Paragraph spacing 0.7 × text size, line height multiplier = max(1.2, spacing) × 0.9, title 1.45 × size bold, "Chapter N" line above chapter titles.
- Pages are swiped (page style, no dots). The last page is followed by an end page: "End of <chapter>", a full-colour "Next: <chapter>" button and "Contents".
- Layout is rebuilt on the same paragraph when the size changes (rotation, iPad split), when the day/night setting changes, and after Text options, a note or the notes sheet closes.
- Bottom line: "Page N of M" and the percentage through the chapter (by first paragraph on the page; 100 on the end page).
- Place: saved when the page changes as `position {sectionId, paraIndex, ratio, updatedAt, _mt}` (first paragraph on the page). Opening at a paragraph goes to the page that holds it and lights that paragraph in yellow (35 %) for 2.2 s.
- Select words → menu: Add note, Bookmark, then the system actions. Both act on the paragraph the selection starts in.
- Bookmark button (top): filled when any bookmark sits in a paragraph on this page; tap sets or removes one at the page's first paragraph. Bookmark row: `sectionId`, `paraIndex`, `anchor`, `createdAt`.
- Note mark: a small orange `note.text` symbol before the first word of a paragraph that has a note; tap opens "Notes here" (the paragraph's first words, its notes, Add note, Done).
- Text options (button top right): Size stepper (14–30), Spacing (Tight / Normal / Airy), Typeface (Book / Plain), a Preview made from a real passage. Done.

### 8.3 Finding a place again
A reference is `{sectionId, anchor, paraIndex}`: the paragraph whose flattened text (lower case, curly quotes and dashes made straight, white space joined) starts with the flattened anchor — the stored index is tried first as a hint, then the first match. No match: nothing is guessed; the note is shown as an orphan ("The passage this note pointed at is no longer in the text."). The anchor is the first 80 characters of the paragraph.

### 8.4 Search
Own tab. Two letters or more; case, quotes and dashes ignored; every paragraph that holds the words, in book order, at most 300 ("300 or more places"); grouped by chapter; a snippet of about 90 characters before and 140 after, the words marked in yellow. A tap opens the page at that paragraph.

## 9. Notes
- A note: `body`, `tag` (`sponsor`, `sponsee`, `meeting` or empty), `sectionId`/`paraIndex`/`anchor` (on a page), `stepId` (+ `questionId` for an answer), `traditionId`, `discussedAt`, `createdAt`, `updatedAt`. Loose = none of section, step, Tradition.
- Filters: All, Sponsor, Sponsee, Meeting, Steps, Reflections (loose notes). Counts: waiting (not yet talked about) for the three people; all step notes; all loose notes. Search box finds words in the note or its chapter title. What has been talked about sinks below what has not; newest first inside each half.
- Card: place line, tag pill, first words of the passage (italic serif), the note, date, "Talked about <date>", orphan warning; coloured 3 pt edge by tag. Buttons: Mark as talked about / Talked about (toast "Ticked off" / "Back on the list"), Edit.
- Editor: Cancel / Save note, "Bring this up with" chips (My sponsor, My sponsee, A meeting; tap again to clear), Delete with Undo toast.
- "To talk about with my sponsor" text (also "…sponsee", "To bring up at a meeting"): a bullet per note and, under it, the chapter and the first 14 words of its passage.
- Empty states say how to add one.

## 10. Reading-only data
Steps, Traditions: `lane-steps.md`. The Traditions' own wording is never in the app.

## 11. Craving, Starting again, Before we talk, A meeting, Say something
`lane-people.md`. In the native app the person colours are sponsor purple, sponsee amber, spouse pink (the web's green sponsee became amber). The three people-screens take the colour of the person; Craving and Starting again take coral; Meeting takes green. Breath tones are generated (sine, ramped, never switched), follow the silent switch, and can be turned off with Sound on/off. Wording about "stays on this device" is kept as written in the spec; the data is in the user's iCloud and Settings says so.

## 12. Settings screen
Top to bottom: How it works, What's new · Reading (typeface, text size, line spacing, keep screen awake) · Counting the days · People you can ring · Rules (with my sponsor, with my sponsee; one to a line; `**bold**` and `*italics*`) · What else helps · Your data (kept in, iCloud state, Sync now) · Backup and restore · Safety copies · Disclaimer · About (version and build, the book and its source). Edit pages for lists have Cancel and Save.

Disclaimer, verbatim in the app: built by one person for their own use; the passages are from *Alcoholics Anonymous*, first edition, 1939; the rest is one member's experience and not A.A. material; not medical advice; not affiliated with A.A. World Services, Inc. The Dover edition omits the original Appendix, so the footnote at the end of A Vision For You points to a page that is not here.

## 13. How it works and What's new
- `GuideScreen`: "Start here" line, then one section per part (Today, Craving, Reading, Notes, Steps, Traditions, Meetings, Before we talk, Saying something, Starting again, Settings & your data): a picture slot and 2–4 one-sentence lines. Last section "Signs in this app": every mark and colour that means something. Update it in the same release as any mark that changes.
- `GuidePicture(name:)` shows asset `guide-<part>` (day and night variants in the asset catalog; invented values) and shows nothing when the image is missing; a tap shows it full screen.
- `WhatsNewScreen`: newest first. 3.0 is written out in full; every web version (2.43 down to 1.0) is kept in 1–3 lines.

## 14. Rules that must hold
1. A mark or colour means one thing in the whole app.
2. A removal is never lost to an older change; a newer change is never lost to a removal.
3. Nothing is written over a file the app cannot read.
4. Every safety copy is read back before it counts.
5. Real data never goes into the repository; screenshots and tests use invented values.
6. Every page where something changes has Cancel and Save (or Done); the main button is full colour.
7. The 1939 text is shown as shipped; the Traditions' wording is never shown.
8. Day and night follow the device. No look themes.

## 15. Tests (lean)
One small data test per rule (merge, removal, 60-day purge, backup in and out, safety copy read-back, anchor resolution); one screen test per screen finding things by identifier (`tab-*`, `tile-*`, `home-craving`, `reader-*`, `notes-*`, `open-guide`, `open-whats-new`, `version`, `import-backup`, `export-backup`). Apple's run after each push is the safety net.

## 16. Version 3.2 (build 3, 29 Nov 2026)
Targets: the app and a widget extension `Widgets` (bundle id `io.github.marsch124.amsbig12s.Widgets`, `Widgets/CravingWidgets.swift`: `CravingControl` and `CravingLiveActivity`), plus `Shared/` (`SystemCravingAttributes.swift`, `SystemCravingIntent.swift`) compiled into both. `NSSupportsLiveActivities` is on.

### 16.1 When it is bad
- Icon long-press quick action "I have a craving", type `io.github.marsch124.amsbig12s.craving` (`SystemShared`), warm and cold launch, opens `big12s://craving`.
- Control Center / Lock Screen button (`StaticControlConfiguration`, kind = the quick-action type, label "I have a craving", symbol `lifebuoy`, coral) runs `OpenCravingIntent` (`openAppWhenRun`).
- Siri: `SystemShortcuts` phrases "I have a craving in Big 12S" and "Open craving in Big 12S".
- Live Activity (`CravingActivityAttributes`, state `startedAt`): "A craving · so far" with a counting timer; also in the Dynamic Island. `CravingLive.sync(store)` runs after every save: starts one for the open craving, updates it, ends it when none is open. Tap opens `big12s://craving`.
- Breath taps: setting `breathTaps` (UserDefaults, default on); chip "Taps on" / "Taps off" (`breathe-taps`). Soft impact on "in" (0.8) and "out" (0.35); none on the holds.
- Reminder after a craving: id `rem.craving`, 20 minutes after `startedAt`, body "How did it end? Say it in a word when you can.", route `big12s://craving`. Cancelled when no craving is open (ended or deleted).
- "When they come" (`craving-when`, `craving-time-chart`): bar chart of the four periods Morning 06–11:59, Afternoon 12–17:59, Evening 18–21:59, Night 22–05:59; every craving with a `startedAt` counts once; shown from 3 cravings.
- FaceTime beside Ring: `facetime://<digits>` (`craving-facetime-<phone>`).
- Three good things: Kind `.gratitude`, row `{ id "grat-<yyyy-MM-dd>", on, lines [3 strings] }`, one row per day, saved as you type (`gratitude-line-1…3`, `gratitude-day-<on>`); route `.gratitude`, link `big12s://gratitude`. Today card "Three good things today" with "n of 3" (`home-gratitude`), gold (0.76, 0.56, 0.08). Today is up to 1100 pt wide on a regular-width iPad, tiles min 180 pt.

### 16.2 Reading
- Kind `.highlights`, row `{ id, sectionId, paraIndex, anchor, start, length, color, createdAt }`; start/length in UTF-16 units inside the paragraph; colour `yellow|green|blue|pink|purple` (system colours). Found again by anchor like notes; one that no longer fits is left out. Selection menu: Highlight (five colours), Add note, Bookmark, Share as picture. Tapping a highlight opens a dialog "Highlight" (colours, Remove highlight). Read tab list "Highlights" (`highlight-<id>`), swipe Remove.
- Spreads: two pages when the reading area is wider than 900 pt and wider than tall; the line reads "Pages 3–4 of 12". Slider `reader-slider` ("Jump within this chapter").
- Read aloud (`reader-aloud`): bar "Reading aloud" / "Paused", Speed Slower / Normal (`reader-aloud-speed`), Stop (`reader-aloud-stop`).
- Back: `Router.cameFrom` set when the book is opened from another tab; button `reader-back-to` "Back to Step 4 / Tradition n / Notes / Craving / Meeting / Today / Steps / Search / Read".
- Setting `pageColour`: `follow` (default), `paper` (cream background, brown ink), `night`; in Text options › Page colour (`page-colour`).
- Share as picture: card with the passage (cut at a word, 600 characters) and "Alcoholics Anonymous, 1939"; `ShareLink` "Share picture" (`share-card`, `share-card-share`, `share-card-cancel`).
- Setting `storiesRead`: list of section ids. Contents row tick (`story-read-<id>`, 44 pt, blue when read) and end-of-story button "Mark as read" / "Marked as read" (`reader-mark-read`).
- Search tab: field "Search the book and your notes"; sections "Your notes" (`search-note-<id>`) and "In the book"; `search-empty`.
- iPad columns (`reader-columns`, "Columns" / "Hide columns"): contents | page | "Notes in this chapter" and "Highlights in this chapter" (`reader-side-section-…`, `reader-side-note-…`, `reader-side-highlight-…`).

### 16.3 Notes
- iPad: filters | list (`notes-row-<id>`) | note (`notes-detail`, "Choose a note").
- Swipe right "Talked about" / "Back on the list" (`note-swipe-done-<id>`), left "Delete" (`note-swipe-delete-<id>`) with Undo.
- Arrange (`notes-arrange`, `<prefix>-arrange`): "Arrange — drag to put them in order"; sheet with drag handles (`arrange-row-<id>`), Cancel (`arrange-cancel`), Save (`arrange-save`). Note field `talkOrder` (number); numbered notes first, lowest first; unnumbered follow, newest first; applies to the list and to "Copy this list".
- Tags: `sponsor`, `sponsee`, `spouse`, `meeting`. Filter "Spouse"; chip "My spouse" (`note-tag-spouse`); list "To talk about with my spouse"; crimson (0.78, 0.16, 0.36).

### 16.4 Steps
- Step 4: "Print or save as PDF" (`StepsPrintButton`): the three tables in classic columns, A4 sideways, dated, previewed before sharing.
- Step 10: "Remind me each evening", reminder `rem.step10`, default 21:00, route `big12s://step/step10`.
- Step 11: cards "In the morning" / "In the evening" with the book's own paragraphs by reference (ch06 anchors), a link "<place> ›", and switches "Remind me in the morning" / "Remind me in the evening" (`rem.step11.morning` 07:00, `rem.step11.evening` 21:30, route `big12s://step/step11`; ids `step11-morning-text`, `step11-evening-text`).
- Answers timeline: chip "n earlier" with a clock (`steps-earlier-<questionId>`) opens "Your answers over time" (newest first, "· latest", Done `steps-timeline-done`); the answer page shows "Edited <date>".

### 16.5 Meetings and people
- Kind `.groups`, row `{ id, name, weekday 1–7 (1 = Sunday), time "HH:mm", place, address, remindBefore 0/15/30/60, notes }`. Screen "Your groups" ("A group" / "This group"); line "Next: <name> <weekday> <time>" on the meeting page. Weekly reminder id `rem.group.<id>`, at start minus `remindBefore` (rolls back across midnight and the week), body "<name> starts in 15 minutes." / "…in an hour.", route `big12s://meeting`, this device only. Buttons "Directions" (`group-directions-<id>`, Maps from `address`) and "Add to Calendar" (`group-calendar-<id>`).
- Kind `.service`, row `{ id, what, group, from "yyyy-MM-dd", until?, notes }`; parts Now, Still to start, Earlier; suggestions Chair, Coffee, Key holder, Greeter, Secretary.
- Settings: "From Contacts" under each person's fields fills name and number.

### 16.6 Every day, your data, ease
- Settings › Reminders (`RemindersSection`: `rem.passage` 07:30, `rem.step11.morning`, `rem.step11.evening`, `rem.step10`); on/time kept per device in UserDefaults as `<id>.on` and `<id>.time`; a tap opens the route. Links: `big12s://craving | today | step/<id> | tradition/<id> | meeting | read/<sectionId>/<para> | notes | gratitude`.
- Settings "<device> last wrote" from `data.devices` (`last-wrote-<name>`).
- Monthly PDF: `Big 12S — <Month yyyy>.pdf` in BU (Safety copies when no folder is chosen), made on the first open of a new month when a folder is chosen (`monthlyPdfMonth`; last-made date `monthlyPdfLast`, UserDefaults); sections Notes, Step work, Cravings, Meetings, Check-ins, Gratitude, Service. "Make the readable PDF now" (`make-monthly-pdf`), "Last: <date>" (`monthly-pdf-last`).
- Welcome: three screens (Big 12S · If it is bad · Your data stays yours), Skip / Next / Start; setting `welcomeSeen` (UserDefaults); "Show the welcome again" (`show-welcome`).
- iPad keys: ⌘N New note, ⌘1–⌘5 the five tabs, ⌘F Search the book, ⌘, Settings.
- Ease: tap targets at least 44 pt; reading text uses text styles and grows with the iPhone's text size. Icon: "S12" in SF Pro Bold.

### 16.7 Help screens
New How it works part "Reminders" (`guide-reminders`). Signs added: gold, spouse pill, highlight colours, blue tick and empty circle on stories, swipe right and left on a note, Arrange handles, the Live Activity, the clock on "n earlier".

### 16.8 All keys window (3.3, 3 Dec 2026)
- The AMS-Keys package (project.yml, revision ace3c78; fixed keys: no Open Settings). `AllKeysSheet.swift`: `AllKeysList.cards` (Go to ⌘1–⌘5, Write and find ⌘N ⌘F ⌘, , Help) and the sheet (`Router.showKeys`, `.presentationSizing(.page)`). ⌘? = Go to ▸ Show All Keys (`AppCommands`). Help closes the sheet and opens How it works. Test `Keys33Tests`. The iPhone has no keyboard keys and is unchanged.

### 16.9 The All keys key is ⇧⌘? (3.3.1, 3 Dec 2026)
- `AppCommands`: Show All Keys now has `.keyboardShortcut("?", modifiers: [.command, .shift])` (3.3 had ⌘ alone); the label in the cards, How it works, What's new and `Keys33Tests` say ⇧⌘?. Same key as in every AMS app. iPad with a hardware keyboard only; iPhone unchanged.
- AMS-Keys 1.1.0 (revision 9bbb982): the search field has the cursor, Tab goes to Help (no Open Settings: fixed keys), Return = Done, Esc closes.
- Not tried on a real iPad keyboard; the data test checks the card text only.

### 16.10 The All keys window fits every screen (3.3.2, 8 Dec 2026)
- AMS-Keys 1.1.3 (revision 74875a1): the page measures its room. 656 points or more = two columns as on the Mac; 440 up to 656 = two columns only if every line fits whole, else one; under 440 (every iPhone) = one column that scrolls when tall. Before (1.1.0), the page was held 680 points wide, so on an iPhone and on an upright iPad it was cut left and right. The Mac window is unchanged (all of this is behind `#if !os(macOS)`).
- Looked at on iPhone 17 Pro and iPad Pro 11, day and night. No data rule changed, so no new data test.

## 17. Version 3.4 (build 7, 21 Dec 2026) — the Walk Through file

The app writes one small file for AMS Walk Through's live Board: `Documents/Glance/big12s.json` in the iCloud container `iCloud.com.schabbauer.AMSWalkThrough` (added next to the app's own container in `project.yml` and the `.entitlements` file, both `icloud-container-identifiers` and `ubiquity-container-identifiers`). Code: `App/Sources/WalkGlance.swift`.

When it is written: after every save (`Store.saveNow`) and when the app becomes active; only when the content changed (the last value is kept in memory, `updated` ignored); off the main thread; atomic; the folder is created if missing; with no container, nothing is written and one log line says so. Test runs never write.

"Today" = the device's local calendar day (`Day.iso()`), the same day the front page's "Three good things today" card uses.

Fields:
- `tile`: always `big12s`.
- `figure`: `n of 3` — gratitude lines written today (0–3).
- `line`: "Three good things today", or "Three good things written" when all three are.
- `week`: 7 numbers, oldest first, lines written per day (0–3) for the last 7 days, today last.
- `doneToday`: true when all three are written (Walk Through's step "Big 12S — Today" ticks itself).
- `needsYou`: always false — the app never asks for attention through the Board.
- `details`: "Three good things: n of 3 written" (or "all three written"), and "Today's passage: <place in the book>".
- `updated`: ISO 8601 time of writing. `day`: the local day, yyyy-MM-dd.
- No `change`, `trend`, `bar` or `dots`. Nothing about cravings, check-ins, notes or people is ever written (tone: no streaks, no "missed").

Test: `WalkGlanceTests` (invented values): figure, line, week order, doneToday, details, the optional fields stay out of the file.

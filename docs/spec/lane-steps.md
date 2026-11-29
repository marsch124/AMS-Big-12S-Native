# Lane spec: Steps, step work, Traditions

Source of truth: web app `AMS-Big-12S` v2.43 (`index.html`, `js/ui.js`, `js/store.js`, `js/backup.js`, `data/steps.json`, `data/traditions.json`, `CLAUDE.md`). Everything below is what the web app does today; a native port must match it unless marked **NATIVE NOTE**. All quoted strings are verbatim, including curly quotes and the middle dot (`·`, U+00B7) and em dash (`—`, U+2014).

Tone rule (from the design record): a recovery app. Never congratulate, never scold, never score. An unanswered thing is "not yet", never "failed". Do not add words the web app does not have.

Colour: the whole Steps tab (list, step page, Tradition page, and every sheet opened from them) uses ONE accent, the tab hue "steps": violet `#6d28d9` day, `#b294e8` night. Individual steps and Traditions have no colour of their own. A step/Tradition page keeps the Steps tab lit.

---------------------------------------------------------------------------------------------------

## 1. Data shipped with the app (read-only JSON)

### 1.1 `steps.json`
Top level: `schema` (1), `title` "The Twelve Steps", `edition` "First Edition (1939)", `wordingNote`, `authorNote`, `builtAt`, `steps[12]`.

- `wordingNote` (shown under the Steps list, verbatim): "The steps are quoted from the 1939 first edition. The wording differs in places from later editions — step twelve here reads 'spiritual experience' where later editions read 'spiritual awakening'."
- `authorNote`: "Explanations and questions are written for this app. They are not official A.A. material, not from the 1952 book Twelve Steps and Twelve Traditions, and are meant to be edited. Only the quoted step text and the linked passages come from the book." (Not shown on the web screens; keep in data.)

Each step: `id` ("step01".."step12"), `number` (1..12), `shortTitle`, `text` {sectionId, anchor, paraIndex} (the step's own wording, a book reference), `explanation` [4 strings], `references` [4–7 refs], `questions` [8 × {id "sN-qM", text}], `work` {…}.

Short titles in order: 1 Powerless · 2 Came to believe · 3 Turned it over · 4 Inventory · 5 Told someone · 6 Entirely ready · 7 Humbly asked · 8 The list · 9 Amends · 10 Continued · 11 Prayer and meditation · 12 Carried the message.

Reference: `{sectionId, anchor, paraIndex, label, why}`. `anchor` = opening words of the target paragraph (matched case/punctuation-insensitively, prefix match). `paraIndex` = index into `section.paragraphs`, a hint only.

Step `text` refs all point into `ch05` (How It Works), paraIndex 6..17 (step N → 5+N).

### 1.2 `traditions.json`
Top level: `schema`, `title` "The Twelve Traditions", `edition` "Grounded in Alcoholics Anonymous, 1939 first edition", `wordingNote`, `authorNote`, `traditions[12]`.

- `wordingNote` (shown under the Traditions list, verbatim): "The Traditions themselves are not printed here. They were written in 1946, adopted in 1950, and first appeared in the book at the second edition in 1955 — all of which is under copyright to A.A. World Services, and none of which is in the 1939 first edition this app carries. What is quoted here is the 1939 text alone, which turns out to contain a great deal of the ground the Traditions were later built on."
- **The Traditions' own wording must never appear in the app** (copyright). A Tradition is named by topic only. No `text` field exists.

Each Tradition: `id` ("trad01".."trad12"), `number`, `topic`, `explanation` [3 strings], `references` [2–4], `questions` [6 × {id "tN-qM", text}]. A reference may additionally carry `seedText` (see 6.3). Exactly one reference per Tradition carries `seedText` (all 12 do in the shipped file).

Topics: 1 Unity · 2 Group conscience · 3 Membership · 4 Autonomy · 5 Primary purpose · 6 Outside enterprises · 7 Self-support · 8 Never professional · 9 Never organised · 10 Outside issues · 11 Attraction, not promotion · 12 Anonymity.

### 1.3 Book (shared with the Reader lane)
`book.json`: `sections[]` each `{id, kind, title, paragraphs[string]}`. Section ids used by this lane: foreword, doctors-op, ch01–ch11 (ch05 How It Works, ch06 Into Action, ch03 More About Alcoholism…). `textIncluded` may be false; the reader may also have imported their own copy (which then wins) — which is why references are always re-resolved at runtime, never trusted by index (section 8).

---------------------------------------------------------------------------------------------------

## 2. Stored records (all user data, all local; all travel in backup)

IDs: `uid(prefix)` = `prefix + '-' + Date.now().toString(36) + '-' + 6 random base36 chars`. Timestamps are ISO-8601 UTC strings (`new Date().toISOString()`). Day fields (`on`) are LOCAL calendar dates `YYYY-MM-DD` (never UTC — at 23:00 in London a UTC date would already be tomorrow).

### 2.1 Notes store (`notes`) — notes AND answers, steps AND Traditions
```
{ id: "note-…", createdAt, updatedAt,
  sectionId: null|string, paraIndex: null|int, anchor: "",   // passage notes only; null/"" for step & Tradition notes
  stepId: null|"stepNN",       // set on a step note or step answer
  traditionId: null|"tradNN",  // set on a Tradition note or answer
  questionId: null|string,     // set only on an ANSWER ("s1-q3", "t4-q2", "q-…" for the reader's own question)
  body: string (trimmed, non-empty),
  tag: ""|"sponsor"|"sponsee"|"meeting",
  discussedAt: null|ISO }
```
Classification (single source of truth):
- standalone = no sectionId. step note = `stepId` && no `questionId`. answer = `stepId` && `questionId` (Tradition answer = `traditionId` && `questionId`). Tradition note = `traditionId` && no `questionId`.
- A step/Tradition note or answer is NEVER a "loose reflection" (`isLooseNote = standalone && !stepId && !traditionId`). It must not appear in the Reflections filter.
- Passage-note re-anchoring (`resolveNote`) leaves standalone notes alone (never "orphan").
- Notes are dated by `createdAt` (shown with clock time, 24-hour `HH:MM`, no a.m./p.m. anywhere). Editing keeps `createdAt` and `id`, bumps `updatedAt`.
- Answers are never overwritten: "Answer again" creates a new note row. History = all rows for (stepId|traditionId, questionId), newest first by `createdAt`; newest is "the answer".
- Deleting a question never deletes its answers.

### 2.2 Inventory store (`inventory`) — every row of every step's work (steps 1–12)
```
{ id: "inv-…",
  stepId: "stepNN",
  tableId: string,                 // two-lists: list id ("powerless"…); step 4: "resentments"|"fears"|"conduct";
                                   // every other kind: the kind itself ("prayer","sittings","carried-defects",
                                   // "amends-list","daily-entries","daily-practice","people-worked-with")
  values: { [fieldId]: string },   // flat, trimmed on save, shared by every step touching the row
  states: { [stepId]: stateId },   // MAP keyed by the step that owns the state, e.g. {"step08":"willing","step09":"made"}
  on: null|"YYYY-MM-DD",           // the reader's chosen day; deliberately NOT createdAt
  createdAt: ISO, updatedAt: ISO }
```
- Save (`saveInventoryRow`): `id` = given or new `inv-…`; every value trimmed (stringified); `states` copied; `on` given or null; `createdAt` given or now; `updatedAt` always now. Sorted on load by `createdAt` ascending ("an inventory is read as a list that grew"). `inventoryFor(stepId, tableId?)` filters by stepId and (optional) tableId, order = createdAt asc.
- `rowIsEmpty(values)`: true when every value trimmed is empty. Every editor refuses to create an empty row (toast "Nothing to save yet" / "Nothing written"); when editing an existing row and everything was cleared the sheet just closes WITHOUT saving or deleting (row stays as it was). Exceptions: prayer rows (`values: {}` is legal, the date is the record) and step 8/9/6 rows where only a state was set.
- `setRowState(id, stepId, stateId)`: sets/clears `states[stepId]` on one row without touching `values`.
- A row may be written by two steps (8 and 9): see 5.8/5.9. Step 6 NEVER annotates step 4 rows; it keeps its own rows.
- Backup: `inventory` array carried whole; restore merge = per-id newer `updatedAt` wins; a backup missing `inventory` must not wipe the device.

### 2.3 `tradlog` store
```
{ id: "tlog-…", traditionId: "tradNN", on: "YYYY-MM-DD", held: true|false,
  what: string (trimmed, required), learned: string (trimmed, may be ""),
  createdAt: ISO, updatedAt: ISO }
```
Sorted on load newest day first (`on` desc), ties by `createdAt` desc. `held` is `false` only when exactly `false` (anything else saves as true). `what` empty → save REJECTED with error text "There is nothing written down." (shown as a toast). `traditionId` default "" (but the sheet always supplies one). `on` default = today. Backup carries `tradlog`; absent in old backups → leave device alone.

### 2.4 `meta.stepPrefs` (key `stepPrefs` in the meta store) — questions hidden / added, for BOTH steps and Traditions
```
{ hidden: { "<questionId>": true, … },      // questions the reader "put away" (built-in AND own)
  custom: { "<stepId|traditionId>": [ { id: "q-…", text: string }, … ] } }   // the reader's own questions
```
- Question ids cannot collide (s1-q1 vs t1-q1 vs q-…), so one map serves both twelves; `custom` is keyed by `stepNN` or `tradNN`.
- Load: defaults `{hidden:{},custom:{}}`, missing sub-objects repaired. Save: write whole object.
- Visible questions for an owner = (built-in `questions` + own questions marked `own:true`) minus hidden, in that order (built-ins first, own after, in creation order). Hidden list = the same union filtered to hidden.
- Restore: replace mode = take incoming; merge mode = union `hidden`, and per owner append incoming custom questions whose `id` is not already present.

### 2.5 Other keys touched
- `localStorage "ams-big-12s:twelves"` = `"steps"|"traditions"` — which side of the Steps tab is showing; restored on launch; anything else ignored. **NATIVE NOTE:** `@AppStorage`.
- `meta.visits` (days the app was opened) is NOT part of this lane; "days running" on Home counts app opens and is deliberately independent of step streaks (do not make them agree).

---------------------------------------------------------------------------------------------------

## 3. Steps tab: the two lists

Screen title (large): "The Twelve Steps" or "The Twelve Traditions" per side. Subtitle: `edition` of whichever data file is showing ("First Edition (1939)" / "Grounded in Alcoholics Anonymous, 1939 first edition"). A two-option switch under the header: "Steps" | "Traditions". Switching saves the choice (2.5) and redraws. Navigating to the tab always goes through the switch's remembered state. Tapping the Steps tab re-renders.

### 3.1 Steps list (side "Steps")
12 rows, in order, each a tappable row:
- number (1–12); name = `shortTitle`; a one-line teaser = first 12 words of the step's wording (`stepText`, leading numeral removed, see 4.2) + "…" if cut; progress line (only if total > 0); date of last work (only if any); trailing "›". (A step with no explanation would show "soon" instead of "›" and be dimmed; all 12 are written, keep the branch.)
- Progress line = non-zero parts joined with ` · `, in this order: `"{answered} of {questions} answered"`, `"{notes} note"`/`"{notes} notes"`, `"{work} {noun}"`. A step with nothing written shows NO progress line (never three zeros).
- Date = `shortDate(lastAt)`: `month short + day`, plus `year` only when not the current year (locale format).
- Row looks "worked" when total > 0.
Under the list, the `wordingNote` (hint style) — DOM order: list first, note after.

### 3.2 Traditions list (side "Traditions")
12 rows: number; name = `topic`; teaser = first 12 words of `explanation[0]`; progress line; date; "›".
- Progress line parts: `"{answered} of {questions} answered"`, `"{notes} note"`/`"{notes} notes"`, `"{log} seen"` (**quirk: both singular and plural read "seen"; "1 seen", "3 seen"**. Keep.)
- Below the list: the Traditions `wordingNote` (hint), then:
  - Heading "Where you have seen them"
  - Summary line (hint) = `tradLogSummaryLine()` (see 7.3)
  - Button "Write one down" (quiet, full width) → tradlog sheet (new, no preset Tradition)
  - Cards of the shared log: the 12 most recent (`on` desc), each a `tradLogCard(row, withWhich=true)`; if more than 12: hint "Showing the last 12 of {N}."

### 3.3 Progress (the only place that decides)
`stepProgress(stepId)` → `{notes, answered, questions, work, noun, total, lastAt}`:
- `questions` = count of VISIBLE questions (built-in + own − hidden). `answered` = visible questions with ≥ 1 answer row. (Answers to a hidden question do not count while it is hidden.)
- `notes` = step notes (stepId match, no questionId). Answers are not counted as notes.
- `work` = `workCount(step)`:
  - normal kinds: number of inventory rows with `row.stepId === step.id` (all tables, i.e. both lists, all three inventory tables, every sitting…).
  - step 9 (kind with `from.work`): number of step-8 rows that step 9 has WRITTEN ON = rows with `states["step09"]` set OR any step-9 field (`outcome`) non-empty. Step 8 names alone give step 9 zero.
  - step 6: its own rows (`stepId === "step06"`), i.e. only defects the reader touched.
- `noun` = `work.count.one` if work == 1 else `work.count.many` (e.g. "item/items", "time taken/times taken", "entry/entries", "sitting/sittings", "defect answered/defects answered", "time asked/times asked", "name/names", "amend recorded/amends recorded", "day/days", "person/people"). If a work block lacks `count`: "entry"/"entries".
- `total = notes + answered + work`.
- `lastAt` = the greatest ISO of: each note/answer for the step (`createdAt`, else `updatedAt`); each inventory row of the step (`updatedAt` else `createdAt`); for step 9 also each step-8 row that carries a step-9 state (`updatedAt`). `null` if none.
`traditionProgress(traditionId)` → `{notes, answered, questions, log, total, lastAt}`: notes (no questionId), visible questions answered, log rows for that Tradition; `total = notes + answered + log`; `lastAt` = greatest `updatedAt||createdAt` among that Tradition's notes/answers and log rows.
Home's "steps touched" count = steps with `total > 0` (Home lane reads `stepProgress`).

---------------------------------------------------------------------------------------------------

## 4. Step page

Opened from a list row; scrolls to top. Back button "‹" (accessibility label "Back to the twelve steps") returns to the Steps tab (list). From the Reader opened through a reference, Back returns to this step.

Header: title "Step {number}", subtitle `shortTitle`.

Top to bottom:
1. **The step's wording** (quote block) = `stepText(step)`.
2. **"Notes on this step"** section (see 4.3): heading + small button "Add a note"; hint; cards.
3. (`#step-stub`, hidden because every step is written) "This step has not been written up yet. Its wording is above, and the rest is coming." — shown only if `explanation` is empty; then nothing below it renders.
4. **"What it asks of you"** — `explanation` paragraphs, one paragraph each.
5. **"In the book"** — references list (4.4).
6. **"Questions to work through"** — hint "Prompts to take to your sponsor — not official A.A. material, and yours to disagree with."; questions (section 5); buttons row: "Add a question of your own" and (only when ≥1 hidden) "{n} put away" / "Hide those"; hidden list.
7. **Work section** (section 5) — heading "The work of this step" + the step's `intro` as hint + the kind's body. Hidden entirely for a `work.kind` not in the known ten (and when there is no `work`). Keep this "unknown kind hides the section" rule and test it with a bogus kind.
8. **"Taking it with you"** — full-width quiet button "Copy this step out", hint "For a sponsor, before a call. You choose what goes, and you see it before it leaves."

### 4.1 Confirmations/toasts pattern
The web uses `window.confirm` for deletes and a transient toast (~2.6 s) for results. **NATIVE NOTE:** `confirmationDialog` + brief toast/banner with the same words.

### 4.2 `stepText(step)`
Resolve `step.text` through the reference resolver (section 8). If it resolves: the paragraph text with a leading numeral dropped (`^\s*\d{1,2}\s*\.\s*` — the book runs "1.We admitted" together; the page is already headed "Step 1"). The Reader still shows the paragraph as printed. If unresolved: empty string (quote block, list teaser and copy-out wording all become empty; nothing else changes).

### 4.3 Dated step notes
Heading "Notes on this step". Hint (`#journal-hint`):
- none: "Nothing yet. Add a note each time you read or work this step — a later one sits above the last, not on top of it."
- some: "{n} note, newest first. Nothing here is overwritten." / "{n} notes, newest first. Nothing here is overwritten."
Cards newest first by `createdAt`. Each card: date `formatDate(createdAt)` = locale `year numeric, month short, day numeric` + ` · HH:MM` (24 h); tag pill (text "Sponsor"/"Sponsee"/"Meeting") if tagged; body (long bodies fold to a few lines with a "Show all"/"Show less" toggle, only when it genuinely overflows); `"Edited {formatDate(updatedAt)}"` only if `updatedAt` day ≠ `createdAt` day; `"Talked about {formatDate(discussedAt)}"` if set. Card actions: if tagged, chip "Mark as talked about" / (when settled) "Talked about ✓" (toggles `discussedAt`; toasts "Ticked off" / "Back on the list"); chip "Edit".
Note sheet (shared with the passage-note flow): title "Step {n} — a new note" / "Step {n} — your note"; placeholder "Where you are with this step today. Dated, and kept — a later note sits above this one rather than replacing it."; label "Bring this up with" with chips "My sponsor" / "My sponsee" / "A meeting" (single-select, tap again to clear); hint "Leave them all off and it stays a thought of your own."; buttons "Save note" (primary), "Delete" (only when editing, danger), "Cancel". Empty body on save: toast "Write something first". Saved toast "Note saved", deleted "Note deleted". When editing an existing note and the tag changes to a non-empty different tag, `discussedAt` is reset to null; otherwise `discussedAt` carries over.
On the Notes tab (other lane): step notes/answers appear under filter "Steps" (`isStepNote`) and head "Step {n} · {shortTitle}"; tapping a step note opens that step.

### 4.4 "In the book" references
Each reference = one tappable card showing: `label` (bold), section title (`ref-where`), `why` (if any), then the first 20 words of the resolved paragraph + "…" if cut. Tap → open the Reader at that section/paragraph, highlighted, "just looking" (does NOT move the reader's saved place; the Reader shows the strip "Not keeping your place"). Back from the Reader returns to this step page.
Unresolved reference (section missing, or no paragraph matches): the card is shown disabled with `label` and the line "Not found in the text now loaded." — never opens the wrong paragraph. See section 8.

---------------------------------------------------------------------------------------------------

## 5. Questions (steps and Traditions share one renderer)

Per visible question (numbered 1..n by position among VISIBLE questions): number; text; if the reader's own, a small marker "yours".
Answers block: the latest answer = `formatDate(createdAt)` line + body (folds to a few lines with "Show all"/"Show less" if long). Earlier answers (if any) live in a collapsed list, each with `"{date} · earlier"` plus body.
Chip row per question (order): 
- "Answer" (no answers yet) / "Answer again" (≥1) → note sheet in answer mode, new row.
- "Edit latest" (only if ≥1 answer) → note sheet editing the newest answer row.
- "{k} earlier" (only if k = answers−1 > 0) → toggles older answers; while open the chip reads "Hide earlier".
- "Put away" (built-in) or "Delete" (own).
  - Put away: sets `hidden[questionId]=true`; toast "Put away — answers kept".
  - Delete (own): confirm "Delete this question? Answers written against it are kept."; removes it from `custom[owner]` and clears its `hidden` flag; toast "Question deleted".
Note sheet in answer mode: title "Step {n} — answering" / "Step {n} — your answer" (Tradition: "Tradition {n} — …"); the question text sits where a passage quote would (read-only); placeholder "Your answer today. Answering again later keeps this one — it does not replace it."; same tag chips and buttons as 4.3. The saved row carries `stepId` (or `traditionId`) AND `questionId`.
"Add a question of your own": opens the paste sheet titled "A question of your own", placeholder "What am I still not willing to look at?", hint for steps "However your sponsor puts it, or whatever you want to come back to on this step." / for Traditions "However it comes up in your group, or whatever you want to come back to on this one."; Confirm button "Continue", Cancel "Cancel". Empty/whitespace → nothing happens. Otherwise `custom[owner.id].push({id: "q-…", text})`, toast "Question added".
Hidden-questions area: toggle button "{n} put away" ↔ "Hide those"; each hidden row shows the text and chip "Bring back" (clears `hidden[id]`, toast "Back on the list"). Answers survive hiding and reappear on return.
After any of these the page repaints; progress counts use visible questions only.

---------------------------------------------------------------------------------------------------

## 6. The work section — all ten `work.kind`s

Common: `work.count {one, many}` (noun for progress), `work.intro` (shown as hint under heading "The work of this step"), optional `promptLabel`. Rows live in the inventory store (2.2). Sheet buttons everywhere: "Save" (primary), "Delete" (danger, only when editing), "Cancel". `work.tableId` is not used by any shipped step (tableId falls back to `work.kind`). Dates use `formatDay(iso)` = locale `year numeric, month short, day numeric` (no time) unless noted. Date pickers have `max = today` where noted.

Generic row sheet `openInvSheet(spec, existing)` (used by step 4 tables, 5, 12): title `"New — {spec.title}"` / `"Edit — {spec.title}"`; under it `spec.prompt`; if `spec.dated`: first a date field labelled `spec.dateLabel` (default "On"), default = existing.on or today, max today; then one multi-line text box (2 rows) per column/field with its `label` and, if present, `hint` or `prompt` text beneath the label. Save: if all values empty → (existing: close silently / new: toast "Nothing to save yet"). Else row = {id, createdAt kept if existing, stepId, tableId: spec.id, on: date (or today) if dated else existing.on or null, values}. States on the row are NOT touched by this sheet — NOTE: it builds the record without `states`, so editing a dated row from this sheet resets `states` to `{}`. Step 12 rows carry a state, so **editing a person via this sheet drops their "Still in touch/Not in touch/Do not know" choice (web bug in `openInvSheet`; the native port should preserve `states` — this is the only deliberate deviation recommended).** Toasts: "Entry added" / "Entry updated"; delete: "Entry deleted" (no confirmation on this generic delete).

### 6.1 `two-lists` — steps 1 and 2
Fields: `lists[2]` each `{id, title, prompt}`. Row: `tableId` = list id, `values: {text}`, `on` null. Date shown on an item = day of `createdAt`.
- Step 1 intro: "Evidence, not conclusions. Add to these over time rather than filling them in once — the second half in particular tends to keep producing examples." Lists: `powerless` "Powerless over alcohol" / "Times the drinking went somewhere you did not choose."; `unmanageable` "Life unmanageable" / "Things that were coming apart whether or not you were drinking." Count noun item/items.
- Step 2 intro: "Step two is a record of changing your mind, so it is worth dating. What sits on the left today may move across later, and the point is to be able to see that it did." Lists: `cannot` "What I cannot accept yet" / "Said plainly, without softening it for anyone."; `shifted` "What has shifted" / "Things you once could not accept and now can, and roughly when."
UI: two panels. Panel title = list title + (if items) the count; prompt line; items; button "Add to this list".
- Item: text, its date (`createdAt` day), chips: "Edit", "Move across" (tooltip "Move to {other.title}"), "Remove".
- Empty list: "Nothing here yet."
- "Add to this list" → paste sheet: title = list title, hint = list prompt, placeholder "One thing. Add another afterwards."; Confirm "Continue". Empty → toast "Nothing written". Else new row; toast "Added".
- "Edit" → paste sheet pre-filled; empty → toast "Nothing written — left as it was"; else saves `values: {text}` (row keeps id/createdAt/tableId/on).
- "Move across": same row, `tableId` switched to the other list, `id` and `createdAt` kept (records a change of mind, not a new entry; `updatedAt` bumps); toast "Moved to {other.title}".
- "Remove": confirm "Remove this from {list.title}?"; toast "Removed".
Order within a list = `createdAt` ascending (oldest first).

### 6.2 `prayer` — steps 3 and 7
Fields: `prayerRef` {sectionId, anchor, paraIndex}, `promptLabel`. Row: `tableId: "prayer"`, `on` = the day, `values: {}` or `{note}`.
- Step 3: intro "A decision taken more than once. Each time is kept with its date rather than replacing the last."; prayerRef ch05 "We were now at step three"; promptLabel "Taken today"; noun "time taken/times taken".
- Step 7: intro "Asked more than once by most people. Each time is kept with its date rather than replacing the last, so you can see the years it took rather than only the latest."; prayerRef ch06 "When ready, we say something like this"; promptLabel "Asked today"; noun "time asked/times asked".
UI top to bottom:
1. The passage: the resolved paragraph text (full), with chip "Read it in {section.title}" → Reader at that paragraph (highlighted, just looking). If `prayerRef` does not resolve, this whole block is omitted silently.
2. A date field (default today, max today) beside a primary button labelled `promptLabel`. Tap: `on` = chosen day (or today). If a record already exists for that day → toast "Already recorded for that day" (no duplicate). Else new row `{tableId:"prayer", on, values:{}}`, toast "Recorded".
3. List newest `on` first. Empty: "No dates yet." Each record: `formatDay(on)`; the first one, when there are ≥2, also shows "most recent"; the note text if any; chips: "Add a note" / "Edit note" and "Remove".
   - Note → paste sheet: title = `formatDay(on)`, hint "What it was like, what you were deciding, who was there. Optional.", placeholder "Said it out loud with J. on the phone."; saves `values:{note}` (may be empty = clears the note).
   - Remove: confirm "Remove {formatDay(on)} from this list?"; toast "Removed".

### 6.3 `inventory-tables` — step 4 (the three passes)
Intro: "Three passes, in the order the book takes them. Do them one at a time. None of them is finished on the day you start, and the first is much the longest." Noun entry/entries (total over all three tables).
Tables (`tableId`, title, prompt, columns [id: label (hint)]):
1. `resentments` "Resentments" — "People, institutions or principles you are angry at. The last column is the one doing the work." — `who` "I'm resentful at"; `cause` "The cause"; `affects` "Affects my" (hint "Self-esteem, security, ambitions, personal or sex relations."); `part` "Where I was to blame" (hint "Selfish, dishonest, self-seeking, frightened.").
2. `fears` "Fears" — "On paper even where no resentment attaches to them." — `fear` "What I am afraid of"; `why` "Why I have it".
3. `conduct` "Conduct" — "Where you were selfish, dishonest or inconsiderate. Sex included, and not only sex." — `what` "What I did"; `whom` "Whom it hurt"; `fault` "Where I was at fault"; `instead` "What I should have done instead".
Rows: not dated (`on` null), `values` keyed by column id, a blank column is stored as "".
Per table UI: title + count badge; prompt; (only if ≥1 row) a two-way toggle "Fill in" | "Read back" (default "Fill in"; remembered per table while the app is open, not persisted); body; buttons row: "Add the first" (no rows) / "Add another", and (if rows) "Copy this table".
- Fill in view = cards, one per row, oldest first: a number badge (1..n) and each column as label + value, a blank value shown as "Left blank". Tap a card → edit sheet. Empty table: "Nothing here yet."
- Read back view = a grid with the column labels as headers, blank cells as "—", tap a row → edit sheet; when the grid is wider than the screen, the hint "Scroll sideways for the rest of the columns." appears (only then). **NATIVE NOTE:** horizontal ScrollView inside a bounded box; the hint only when content overflows.
- Edit sheet = generic row sheet (not dated). Title "New — Resentments", "Edit — Fears", etc.
- "Copy this table": copies `inventoryAsText` to the clipboard, toast "{table.title} copied" (failure: "Could not copy"; no clipboard: "Copying is not available here"). Format: table title, blank line, then per row `"{i}."` followed by `"   {column label}: {value}"` for non-blank values only, blank line between rows, trimmed. Multi-line values: continuation lines indented the same 3 spaces (not applied here; this older function joins raw — values are kept as typed; the step copy-out in section 9 does indent).

### 6.4 `sittings` — step 5
Intro: "A record of the telling, kept with its date. If you go back later and say the thing you left out, that is a second entry rather than a correction of the first." Noun sitting/sittings. `promptLabel` "Sat down on". Fields: `who` "Who I sat with" (prompt "A name, or whatever you want to call them here."); `covered` "What I took them through" (prompt "Roughly. This is a record that it happened, not a second inventory."); `heldBack` "What I held back" (prompt "Left empty is an answer too. So is coming back to fill it in.", **`private: true`**).
Row: `tableId:"sittings"`, `on` = the day, `values {who, covered, heldBack}`.
UI: primary button "Record a sitting" (none yet) / "Record another sitting". Empty: "Nothing recorded yet." List newest `on` first (the first has a "latest" look). Card: `formatDay(on)`; `who` beside it if present; `covered` paragraph; if `heldBack` non-empty: a toggle button "What you held back" (closed) / "Hide what you held back" (open) revealing the text. The open state is per-session memory only and **every sitting starts closed each time the page is opened** (discretion, not security). Card chip: "Edit". Edit sheet = generic dated row sheet with spec `{title:"A sitting", prompt:"A record that it happened. Not a second inventory.", dateLabel:"Sat down on"}`; sheet title "New — A sitting"/"Edit — A sitting". There is no delete-confirm and deletion of a sitting is only through the sheet's "Delete" (toast "Entry deleted").
Private-field rule (also section 9): `heldBack` leaves the app only when the reader ticks it by name, resets to off on every open.

### 6.5 `carried-defects` — step 6
Intro: "The defects you named in step four, carried through so you are answering about the real ones rather than about defects in general. Each gets an honest answer, not a tick." Noun "defect answered/defects answered". `from {stepId:"step04", columns:[{tableId:"resentments",columnId:"part"},{tableId:"conduct",columnId:"fault"}]}`. `states`: `ready` "Ready to have it removed"; `clinging` "Still holding on to this" (hint "The book's answer to this is not to force it. It is to ask for help being willing.").
Derived list `carriedDefects` (computed live, nothing stored until touched): walk the `from` columns in order, each over step 4's rows (createdAt order); take the cell text trimmed; skip blanks; group by key = whitespace-collapsed lowercase text; for each group keep: first spelling written (`text`), `from` = distinct source table TITLES in encounter order ("Resentments", "Conduct"), `count` = number of times written, and the matching step-6 row if any (matched where `row.values.key === key`). Cell values are carried whole — NEVER split on commas or punctuation ("selfish, frightened" is one defect).
Empty state (no defect text at all): a notice with heading "Nothing carried through yet", text "This page lists the defects you named in step four — the part you played in a resentment, and the fault behind a piece of conduct. Write those and they appear here." and a primary button "Open step four" (navigates to step 4).
Otherwise: hint "{answered} of {total} answered." (answered = defects whose row has a step-6 state). Cards: defect text; line `"{from joined with ' · '}"` + (count > 1 ? `" · written {count} times"` : ""); two chips (the two states; tapping the lit one clears it → state removed → unanswered; a defect with no state is "not yet answered" and must default to NEITHER); the chosen state's hint under the chips; the written answer if any; chip "Answer honestly" / "Edit answer" → paste sheet: title = defect text, hint "An honest answer, not a tick. What would it cost you to be without this?", value pre-filled; Confirm "Continue".
Storage: lazily created row `{stepId:"step06", tableId:"carried-defects", values:{key, defect: text, answer?}, states:{step06: stateId}}`. `key` is machinery, never shown/copied. An untouched step 4 leaves nothing behind. Saving an answer trims it; state and answer are independent.

### 6.6 `amends-list` — step 8
Intro: "The names, and what the harm was. This is the list step nine then works through, so it is written once and lived with rather than made again." Noun name/names. `from {stepId:"step04", columns:[{tableId:"conduct",columnId:"whom"}]}` (names offered for carry-over). Columns: `who` "Who", `harm` "What the harm was". States (willingness): `willing` "Willing"; `not-yet` "Not willing yet" (hint "The name stays on the list. The book's instruction is to ask until the will comes, not to take them off.").
Rows: `stepId:"step08"`, `tableId:"amends-list"`, `values {who, harm}`, `states {step08: …}`, `on` null.
UI: summary line `"{n} on the list, {k} willing"` or "Nobody on the list yet."; cards (oldest first): number badge, "Who" value ("Not said yet" if blank), "What the harm was" (omitted if blank), a state tag (label) if set. Tap → sheet. Buttons: "Add the first"/"Add another"; and when step 4's `conduct.whom` has names not already on this list (case-insensitive, trimmed, de-duplicated): "Carry over {n} from step four" → creates one row per name with `values:{who:name}`; toast "{n} carried over".
Sheet: title "New — amends list" / "Edit — amends list"; prompt "Who, and what the harm was. Step nine works through this list."; the two text fields with their labels; label "Willingness" + chip row of the two states (tap the lit one to clear) with the chosen state's hint beneath. Save refused only if all text empty AND no state chosen (toast "Nothing to save yet" / silently close when editing). On save: `values` = existing.values merged with these two (**never drops step 9's `outcome`**), `states` = existing states with `step08` set/cleared (**never drops `step09`**), `on` kept. Toasts: "Added to the list" / "Updated".
Delete (editing only): if the row has `states.step09` or `values.outcome` → confirm "This name carries what step nine recorded against it. Delete both?"; toast "Removed from the list".

### 6.7 `amends-progress` — step 9
Intro: "Step eight's list again, this time with what happened. This one is not finished and put away — it is kept for years, and an entry can change status more than once." Noun "amend recorded/amends recorded". `from {stepId:"step08", work:"amends-list"}` → it reads and writes onto STEP 8's rows (`inventoryFor("step08","amends-list")`); it never creates a row, never deletes one. Statuses (stored in `states.step09`): `not-yet` "Not yet"; `planned` "Planned"; `made` "Made"; `letter` "Letter sent" (hint "The book's answer for people who cannot be seen."); `withheld` "Withheld — it would injure someone" (hint "Name who, so this can be read back honestly later."); `impossible` "Cannot be put right" (hint "Kept on the list rather than removed, with what you would do if you could."). Field: `outcome` "What happened" (prompt "Theirs as well as yours. The book is clear the outcome was never the part you were responsible for."). `promptLabel` "On".
Empty (no step-8 rows): "Step eight's list is empty, so there is nothing here yet. The names are made there and worked through here."
Else: summary `"{k} of {n} made or written to."` (k = rows whose step-9 state is `made` or `letter`); cards: number, "Who" (value or "Unnamed"), "What happened" + (if `on`, ` · {formatDay(on)}`) with the outcome text if non-empty, and a state tag showing the chosen status label — or "Not yet" when none is set.
Sheet (tap card): title = who (or "Amend"); prompt line = the step-8 `harm`; label "Where this stands" + status chips (tap the lit one to clear) with hint; the `outcome` box (3 rows) with its prompt; a date field labelled "On" (not capped at today; may be empty → `on` null). No Delete button. Save writes `values.outcome` (trimmed, rest preserved), `states.step09`, `on`; toast "Saved".

### 6.8 `daily-entries` — step 10
Intro: "Short entries, one a day, kept as a run rather than as a journal. A line is enough. The point is the streak of noticing, not the writing." Noun day/days. `promptLabel` "Today". `watch`: `selfish` "Selfish", `dishonest` "Dishonest", `resentful` "Resentful", `afraid` "Afraid". Fields: `what` "What came up" (prompt "A line will do."); `owed` "Anything owed" (prompt "An apology, an amend, something to say to someone."); `done` "Put right" (prompt "Left empty is honest. It is also the thing to look at over a month.").
### 6.9 `daily-practice` — step 11
Intro: "The book's three parts, kept as a practice rather than a diary. Answer what you did, leave the rest — a thin week is information too." Noun day/days. `promptLabel` "Today". `parts` (rendered as fields): `morning` "Morning" (prompt "What is ahead, and what you asked to be free of before starting."); `pause` "The pause" (prompt "Where you stopped before reacting today, and what came of it."); `evening` "Evening" (prompt "Resentful, selfish, dishonest or afraid? Anything owed? What could have been done better?"). Each part has a `ref` {sectionId:"ch06", anchor} that the web UI does NOT use (and which has no paraIndex): keep it in the data, optionally use it later; do not invent a link.
Shared UI (both kinds), rows `{tableId: kind, on: day, values}`, ONE row per day (rows keyed by `on`; if duplicate days ever exist the last wins):
- Line: no rows: "Nothing written yet."; else `[ "{run} day running · " | "{run} days running · " when run > 0 ]` + `"{n} entry in all"` / `"{n} entries in all"` (**uses "entry/entries", not the work noun**).
- A 14-day strip, oldest left, today right: a cell per day showing the narrow weekday letter; a day with an entry is marked done; today is marked; a day not written is left plain, NEVER marked missed. Tap a cell → day sheet for that date.
- Button (quiet, small): `promptLabel` ("Today") when today has no entry, "Edit today" when it does.
- Cards: the 5 most recent entries by `on` desc: date `formatDay(on)` ("Undated" if none), watch flags as small tags (only those set), then each non-empty field as label + value. Tap → day sheet. If more than 5: hint "Showing the last 5 of {n}."
- Day sheet: title `formatDay(day)`; prompt line = the work `intro`; for step 10 first the label "Any of these today?" and the four watch chips (independent toggles, stored `values[watchId]="1"`; unset = key absent); then one 2-row text box per field/part with label and prompt; Save/Delete(if existing)/Cancel. Save: all empty (no flag, no text) → existing: close; new: toast "Nothing to save yet". Otherwise row `{id, createdAt kept, stepId, tableId, values, states kept, on: day}`; toasts "Saved"; delete "Entry deleted" (no confirm).
- **Streak** (`stepStreak`, only for kinds starting "daily"): set of days with an entry; start at today if today has an entry, else yesterday (so a run never reads 0 each morning before you have done it); count consecutive days backwards. Local dates, `shiftDay` over local calendar days (DST-safe, never subtract 86 400 s). No "best streak" exists for steps. Not used by Home (Home counts app opens).

### 6.10 `people-worked-with` — step 12
Intro: "Who you have sat with, and what came of it. Kept because it is easy to forget how many there have been, and easy to remember only the ones that went badly." Noun person/people. `promptLabel` "First sat down". Columns: `who` "Who" (hint "A first name or initials is enough."); `how` "How it came about"; `what` "What happened" (hint "Theirs and yours. The book is clear the outcome was never the part you were responsible for."). States (`states.step12`): `ongoing` "Still in touch"; `ended` "Not in touch"; `unknown` "Do not know" (hint "The commonest answer, and not a failure.").
UI: primary button "Add the first" (none) / "Add someone else"; none: "Nobody written down yet."; tally hint "One person." / "{n} people."; list newest `on` first. Card: `who` ("Someone" if blank) with `formatDay(on)`; `how` line; `what` line; a chip row of the three states (tap = set, tap the lit one clears; saves immediately via `setRowState`); the chosen state's hint beneath; chip "Edit". Edit/Add sheet = generic dated sheet with spec `{title:"Someone you sat with", prompt:"A first name or initials is enough.", dateLabel:"First sat down"}` (title "New — Someone you sat with"). (Outcome is never scored.)

---------------------------------------------------------------------------------------------------

## 7. Traditions

### 7.1 Tradition page
Opened from a list row; top header title "Tradition {n}", subtitle `topic`; Back "‹" (label "Back to the twelve Traditions") returns to the Steps tab with the Traditions side selected. Top to bottom:
1. **Seed card** (the 1939 sentence the Tradition grew from), eyebrow "Where it starts, in 1939"; the quote (`seedText`); a link button "{section.title} ›" opening the Reader at that paragraph (highlighted, just looking) — hidden when the seed's passage does not resolve (the quote still shows); the seed's `why` line (hidden if none); then the footnote (always, on all twelve): "The wording is not printed here. The Traditions were written in 1946 and are not in the 1939 edition this app carries. What follows is ours, and the passages are the book’s." (curly apostrophe). No seed at all (none today) → quote becomes "The 1939 book does not speak to this one. It was written before there were groups for it to be about." and the card looks "groundless".
2. **"Notes on this Tradition"** + button "Add a note"; hint: none "Nothing yet. A note each time this one comes up, and a later one sits above the last rather than on top of it." / "{n} note, newest first. Nothing here is overwritten." / "{n} notes, …". Cards newest first (note card of the Notes tab: body, `formatDate(updatedAt)`, optional "Talked about …", "Mark as talked about"/"Talked about ✓", "Edit"; no "Tradition N" label on the card). Note sheet title "Tradition {n} — a new note" / "— your note"; placeholder "Where you are with this one today. Dated, and kept — a later note sits above this one rather than replacing it."
3. **"What it asks of a group"** — `explanation` paragraphs.
4. **"More from the 1939 book"** (heading hidden when nothing is listed) — hint line (`ground`, below) and the reference cards (same card as 4.4, same "Not found in the text now loaded." disabled state), EXCLUDING the seed reference (promoted above; showing it twice reads as a bug).
5. **"Questions to work through"** — hint "Ours, not official A.A. material, and yours to disagree with."; the shared question UI (section 5) keyed by `traditionId`; "Add a question of your own"; "{n} put away"/"Hide those".
6. **"Where you have seen it"** — hint (`rows.length` of this Tradition's log): none "Nothing yet. When this one holds — or does not — write it down while you still remember what actually happened." / one "One time you wrote down." / "{n} times you wrote down."; its log cards (no Tradition name on them); full-width quiet button "Write one down" → tradlog sheet with this Tradition preselected.
`ground` hint (live = number of non-seed references that resolve), four states:
- live ≥ 1 and a seed: "One more passage behind this one, besides the one above." / "{n} more passages behind this one, besides the one above." + " The book was written before the Traditions existed, so what is here is the ground rather than the rule."
- live ≥ 1, no seed: "One passage the 1939 book gives this one." / "{n} passages the 1939 book gives this one." + the same trailing sentence.
- live = 0, seed: "That passage is all the 1939 book gives this one." + the same trailing sentence.
- live = 0, no seed: "The 1939 book does not speak to this one. It was written before there were groups for it to be about."
Traditions 2 and 4 are genuinely thin; this line is what says so.

### 7.2 The seed
`seedRefFor(tradition)` = the first reference carrying `seedText`. `seedText` is a whole-sentence quote cut verbatim from the book at build time (≥ 30 chars). It is displayed from the data file; the reference is separately re-resolved at runtime to produce the link. Foreword ¶4 is the seed for several Traditions (3, 6, 7, 9 share it — each with a different sentence).

### 7.3 The Traditions log ("where a Tradition held / did not hold")
One shared list (not twelve) so "when did I last see this at all" works and an incident that touches two Traditions is filed under one. `held: false` is legitimate and equal to `true` — a log that could only hold the good ones is not a record.
Card (`tradLogCard(row, withWhich)`, one card for both screens): header: (list screen only) `"{number}. {topic}"`; the day = `meetingDayText(on)` (locale weekday short + month short + day, plus year only when not the current year); a state word **"Held"** or **"Did not hold"**; then `what`; then `learned` if non-empty. A missed card is styled differently. Tap → edit sheet.
Summary line (`tradLogSummaryLine`): none "Nothing written down yet."; else `"{One entry|N entries}, across {one of the twelve|N of the twelve}."` + (missed>0: " One of them went the other way." / " {k} of them went the other way."). N-of-twelve = number of distinct non-empty `traditionId`s in the log.
Sheet (`#tradlog-sheet`): title "Where you saw it" (new) / "This one" (editing); hint "A meeting, a business meeting, a conversation — where one of the twelve held, or did not. Both are worth writing down."; "Which one" picker listing `"{n}. {topic}"` for 1–12 (default: the editing row's Tradition, else the preset from the Tradition page, else Tradition 1); "When" date (default today, max today); two chips "It held" (default) | "It did not" (single-select); label "What happened" textarea placeholder "What actually happened, rather than what it means."; label "What you took from it" textarea placeholder "Optional."; buttons "Save", "Delete" (only editing), "Cancel". Bare, nothing else — it is used under stress.
Save: empty `what` → toast "There is nothing written down." (sheet stays open); success → close, repaint whichever screen is underneath (Tradition page or list), toast "Written down". Editing keeps `id` and `createdAt`. Delete: confirm "Delete this one? It comes off the count as well." (then repaint; no toast).

---------------------------------------------------------------------------------------------------

## 8. How references into the book resolve

Reference = `{sectionId, anchor, paraIndex}` (+ label/why/seedText). `resolveStepRef(ref)` → paragraph index or null:
1. null if no ref, or `getSection(sectionId)` is missing, or `flatten(anchor)` is empty.
2. `flatten(s)`: replace `‘ ’ ʼ` → `'`; `“ ”` → `"`; `– —` → `-`; collapse whitespace runs to one space; trim; lowercase.
3. If `section.paragraphs[paraIndex]` exists and `flatten(thatParagraph)` STARTS WITH `flatten(anchor)` → return `paraIndex`.
4. Else scan the section's paragraphs in order; first whose flattened text starts with the flattened anchor → its index (the stored index is only a hint; the anchor is trusted over it — the reader may have imported a differently paragraphed copy).
5. Else null.
Callers: step wording; step references; Tradition references and seed; `prayerRef`. Failure behaviour:
- Step references / Tradition references: card shown but disabled, labelled `label`, with "Not found in the text now loaded." No navigation.
- Seed: quote stays (it comes from the data file); the "{section.title} ›" link is hidden.
- Step wording: empty text (page still works).
- `prayerRef`: passage and its "Read it in …" chip are omitted; date field and records still work.
- Opening the Reader on a section with no paragraphs: toast "That section has no text yet." and nothing opens.
Opening a reference: `openReader(sectionId, {paraIndex: index (the RESOLVED one), highlight: true, justLooking: true})` — a "look" never moves the reader's saved place and ends when leaving the reader.
Passage notes (Reader lane) use the same trust-the-anchor idea with `anchorFor(text)` = whitespace-collapsed, trimmed, first 80 characters (case-sensitive prefix match): resolved → same note; moved → `reanchored`; gone → `orphan` ("The passage this note pointed at is no longer in the text."). Step/Tradition notes and answers are standalone and never orphaned.
Shipped data check (build-time and a native unit test): all 85 step references + 12 step wordings + 2 prayer refs + all Tradition refs resolve in the bundled book; step 11's three `parts[].ref` have no `paraIndex` (resolve by anchor only).

---------------------------------------------------------------------------------------------------

## 9. Copying a step out (exact format)

The ONLY way what the reader wrote leaves the app (apart from backup). Composed from the data model, never scraped from the screen (the page folds things away and shows only the last 5 of a log). Nothing may be added to the text that the reader has not been shown.

Button "Copy this step out" → sheet titled `"Step {n} · {shortTitle}"`; hint "Only what you tick goes, and nothing is sent by this app — it is put on the clipboard for you to paste wherever you like."; ticks (each row: label + checkbox), initial values: `answers` ✔ "Your answers to the questions"; `notes` ✔ "Your notes on this step"; `work` ✔ "The work of this step"; `everyAnswer` ✘ "Earlier answers as well as the latest"; and ONLY for steps with a private field (step 5): `held` ✘ "What I held back — folded away on the page" (label = private field labels joined by " and ", then " — folded away on the page"). `held` resets to off EVERY time the sheet opens; the other ticks persist while the app is running. Label "What will be copied" over a read-only, selectable text box with the live text (rebuilt on every tick). Size line: if the step has anything written (`stepProgress.total > 0`): "About {W} words." (W = whitespace-split count); else "Nothing has been written on this step yet — only its wording would go." Buttons: "Copy" (primary; copies the box text; closes sheet; toast "Step {n} copied"; failure toast "Could not copy"; no clipboard: "Select the text above and copy it"), "Share…" (only where the system share sheet exists; shares title "Step {n}" + the text; closes on success), "Close".

Text (`stepAsText(step, opts)`), lines joined with `\n`:
```
Step {number} · {shortTitle}
“{wording}”                                   ← only if the wording resolves; curly quotes; numeral stripped
                                              (blank)
Questions and answers                         ← only if opts.answers AND ≥1 visible question is answered
———                                           ← three U+2014
1. {question text}
   {dayText(answer.createdAt)}
   {answer body, every line indented 3 spaces}
   (if opts.everyAnswer: every answer, newest first, each as the two lines above; else the latest only)
                                              (blank after each question)
{k} question(s) not answered yet.             ← "1 question not answered yet." / "{k} questions not answered yet." (visible − answered); only when k>0
                                              (blank)
Notes on this step                            ← only if opts.notes AND ≥1 step note
———
{dayText(note.createdAt)}                     ← newest first
{body, continuation lines unindented}
(blank)
                                              (blank)
The work of this step                         ← only if opts.work AND the step has ≥1 row to print
———
{rows, see below}
                                              (blank)
Copied from AMS Big 12S on {dayText(today)}.
```
Details:
- `dayText(iso)` = locale `year numeric, month short, day numeric`, no time (same as `formatDay`; the two must agree). A heading is "blank line, text, ———".
- Question numbering counts only ANSWERED questions in order shown (1., 2., …), not the question's own position. (Quirk; keep.)
- Only visible (not put-away) questions are walked; answers to a put-away question are NOT copied.
- Multi-line values keep their line breaks and indent (`pushValue`: first line with label, continuation lines at the same indent).
- Collapse runs of 3+ newlines to 2; trim; end with exactly one trailing `\n`.
Work rows (`workAsText`):
- Row set: for step 9, step 8's rows that have a step-9 state or a non-empty `outcome`; for all others every inventory row with `stepId === step.id`. If none → the work block is omitted entirely (no heading).
- Grouped by `tableId` in first-seen order; if there are ≥2 groups AND the group has a title (step 1/2 list titles, step 4 table titles), print the title then a blank line before the group's rows. One group → no title.
- Each row: header line = `dayText(on)` if the row has `on`, else `"{position}."` (position within its group, 1-based); if the row has a state for THIS step → append `" — {state label}"` (labels from `work.states` or, for step 9, `work.statuses`). Header examples: `12 Mar 2026 — Letter sent`, `3. — Willing`, `1.`.
- Step 10 only: next a single line `"   {Selfish, Dishonest}"` — set watch labels joined by ", " (omitted if none).
- Then each declared field/column in declaration order (`fieldSpecs`: columns, fields, parts, each table's columns, and for two-lists a nameless `text` field) as `"   {label}: {value}"` for non-empty values (two-lists: `"   {text}"` with no label). Private fields skipped unless `opts.held`. For step 9 the field order is step 8's (`who`, `harm`) then step 9's (`outcome`).
- Then any other non-empty values not declared, labelled: `note` → "Note", `defect` → "Defect", `answer` → "What I wrote" (step 6: `Defect: …`, `What I wrote: …`); `key` is never printed.
- A blank line after every row.
Backup/copy pairing: Tradition pages have NO copy-out in the web app (not specified; do not add one unasked). The generic "Copy this out" sheet (`copy-sheet`, title "Copy this out", same hint) belongs to the check-in/meeting lanes, not this one.

---------------------------------------------------------------------------------------------------

## 10. Behaviour checklist for the port (things easy to get wrong)

1. One progress function per twelve; the list, Home and the copy size line all use it. Never count notes alone.
2. Step 9 never owns rows; step 6 owns its own; step 8's amends editor merges (never drops step 9's data); step 8 delete asks when step 9 data exists; step 9 has no delete.
3. `on` is the reader's chosen day (back-datable), never `createdAt`. Prayer: one per day; daily kinds: one per day; sittings and people: many per day allowed.
4. Local-date maths for today/yesterday/streaks; `max = today` on date pickers for prayer, sittings, people, Tradition log, dated row sheets; not on step 9's "On".
5. Tapping a lit state chip clears it (steps 6, 8, 9, 12); "no answer yet" is a real state and is never defaulted.
6. Question ids/hidden/custom live in ONE `stepPrefs` object; answers stay when a question is hidden or deleted.
7. Reader opened from a reference is a look: highlighted paragraph, no place saved.
8. Empty states and counts use the exact wording above; plural rules: "One person." / "{n} people."; "1 question not answered yet."; "One entry" / "{n} entries"; "{n} entry in all" is "entry/entries".
9. A Tradition's own wording is never shown anywhere, and no copy-out is added for Traditions.
10. Backup JSON keys for this lane: `notes`, `stepPrefs`, `inventory`, `tradlog` (all carried whole; each absent key leaves the device untouched on restore; merge = newer `updatedAt` per id, stepPrefs unioned).

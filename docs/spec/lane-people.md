# Lane "people" — behaviour spec (web 2.x → native SwiftUI)

Source of truth: web app `AMS-Big-12S` (`index.html`, `js/ui.js`, `js/store.js`, `js/db.js`, `data/daily.json`, `CLAUDE.md`).
Screens covered: Craving ("Right now"), Starting again (bounce), Before we talk (check-in, sponsor + sponsee), A meeting, Say something (message) and every sheet they open.
All quoted strings are verbatim; `—` = em dash "—", `·` = middle dot "·", `’` = curly apostrophe. Quote marks in code are straight; user-facing apostrophes are curly where noted.

## 0. Tone and global rules (apply to every screen here)

- Recovery app. Nothing scolds, nothing congratulates, nothing goes red as a verdict (the one exception is the red *edge* on a drank craving row, which is a record, not a scolding). No streaks, quotas, scores, badges, "you were doing so well".
- Never hide or exclude a `drank` row. A list that can only record victories is not a record.
- The app **sends nothing itself**. A message leaves via text-message link, share sheet, or clipboard; the record says which door. Never invent delivery status.
- No microphone button, no speech API. Dictation = the phone keyboard's own. (Settled by Martin 2026-08-27; do not offer one.)
- No lock, no encryption. Everything stays on device (native: iCloud per global rule, but UI copy keeps "it stays on this device" wording where quoted below — flag to Martin if wording should change for iCloud).
- Times: 24-hour `HH:mm` everywhere, never a.m./p.m. (`clockTime`, hand-built, midnight = `00:00`).
- "Today" = the reader's local calendar day (local date, never UTC). Day numbers are whole local days.
- Dates, formats:
  - `shortDate(iso)`: month-short + day (e.g. "Nov 29"), plus year only if not the current year. Locale-dependent.
  - `formatDay(iso 'YYYY-MM-DD')` and `dayText(iso)`: year + month-short + day (always with year), local midnight.
  - `meetingDayText(iso)`: weekday-short + month-short + day, plus year only if not the current year.
  - `timeOfDay(iso)` = `HH:mm`.
  - `lengthOfTime(min)`: `<1` → "under a minute"; `1` → "one minute"; `<60` → "N minutes"; else hours: "an hour" / "N hours", plus " and " + `lengthOfTime(rest)` when rest>0 (e.g. "an hour and 5 minutes", "2 hours and one minute").
  - `daysSince(iso)` = dayNumber(today) − dayNumber(iso) (whole local days).
- Records have string ids made by `uid(prefix)`: prefixes `crav`, `brk`, `chk`, `meet`, `msg`. Native may use any unique string but keep prefixes for backup compatibility. All timestamps in stored records are ISO-8601 UTC strings (`new Date().toISOString()`); `on` fields are local-day strings `YYYY-MM-DD`.
- Back arrow "‹" (accessibility label "Back") on every screen returns to Home. Home tab stays lit inside all five screens. Native Cancel/Save rule: sheets with edits have Cancel + Save (see sheets). Escape (Mac) = Cancel/close.
- Row copy: a "do-row" is icon, label (bold), note (secondary line), trailing "›". Opening rows (expandable in place) show "+"/"–" instead of "›".

## 1. Colour roles (roles, not CSS)

- **Sponsor** = violet. **Sponsee** = green. **Spouse** = rose/red-pink (clearly distinct from the sponsor violet). Light/dark variants exist; the app accent for a person-screen is that person's colour.
- The Check-in screen takes the colour of whoever you are talking to (sponsor violet / sponsee green), plus a 3px band under the top bar. The Message screen takes the colour of the *current recipient* (sponsor/sponsee/spouse). Sent-message cards are edged in the recipient's colour. Notes tagged for a person wear that person's edge; untagged notes get none.
- Craving screen and Home tab accent = home hue (burnt orange/coral). Bounce and Meeting use the home hue too (they belong to a tab, not a person).
- Filled = "you have been here": a meeting you spoke at gets a heavier edge + filled "Shared" badge; a finished bounce day shows the words "all done" after the day's name (no colour change to the panel, no celebration).
- A drank craving card has a red left edge; a passed one has the plain accent edge.

## 2. Settings keys used by these screens

| key | type | default | used for |
|---|---|---|---|
| `sponsorName` / `sponseeName` / `spouseName` | string | `''` | display name; row labels; chips |
| `sponsorPhone` / `sponseePhone` / `spousePhone` | string | `''` | `tel:` rows, `sms:` links; shown as typed |
| `soberSince` | string `YYYY-MM-DD` or `''` | `''` | reset by "Count my days again from then" |
| `sponsorRules` | [string] | `["No white flour","No alcohol","No white sugar","No substances that trigger"]` | Settings → Rules (not shown on these screens) |
| `sponseeRules` | [string] | `[]` | same |
| `helpsList` | [string] | `["Tapping","A workout","Meditation"]` | craving "Something else that works" |
| `breathSound` | bool | `true` | breathing tones |

Rules for these lists: edited as text, one item per line; each line trimmed, blank lines dropped on save; **an empty list is a choice and is kept** (clearing never restores defaults). Rendered with `richText`: `**bold**`, `*italics*`, `_italics_` (underscore form only at word boundaries: start/space before, end/space/`.,;:!?` after). Escape first, format second (nothing typed becomes markup). Migration (keep): an old single `rules` setting seeds `sponsorRules` if `sponsorRules` is absent.

Settings people section (heading "People you can ring"): six fields saved on `change`, value trimmed: "Sponsor" (placeholder "What you call them"), "Their number" (placeholder "+43 …"), "Sponsee", "Their number", "Spouse", "Their number". Intro text: "Kept on this device like everything else, and used for one thing: the buttons at the top of the craving screen. Whoever has a number here is one tap away when it is bad. Leave them all empty and that screen offers to bring you back here instead." (Message screen also uses name/phone; this text predates it — native may update.) Anchor for jumps: `settings-people`.
Settings rules section: "Rules" — "What you have agreed. Two lists, because they are two different conversations — what you keep, and what you have asked of someone else. One rule to a line, with **bold** and *italics* if a word needs the weight." Sub-headings "With my sponsor" / "With my sponsee"; empty text "Nothing written down yet."; button "Change these". Rules sheet titles: "Rules with my sponsor" (note "What you have agreed to keep."), "Rules with my sponsee" (note "What you have asked of them."), "What else helps" (note "What works for you when a craving comes."); placeholder "One rule to a line."; hint "One to a line. **Two stars** makes a phrase bold, *one star* or _an underscore_ makes it italic. An empty list is kept empty — nothing comes back on its own."; buttons "Save" / "Cancel". Settings "What else helps" section: "Yours, on the craving screen under **Something else that works**. The app writes down breathing, meeting it head on, thinking it through and the shower; this is the rest of what works for you. One to a line, and **bold** and *italics* work here too." Anchor `settings-helps`; empty "Nothing written down yet."; button "Change these".

## 3. Stored records (exact JSON fields)

Backup JSON top-level keys: `cravings`, `meetings`, `checkins`, `breaks`, `messages` (arrays of the records below); settings ride in the backup too. A backup written before a store existed must restore without emptying that store (missing key = leave existing). The message **draft** is NOT in the backup and NOT in the messages store.

DB stores (IndexedDB v8; for native: one collection each) — each keyed by `id`:

**craving** (store `cravings`, since DB v3, index `startedAt`) — sorted newest `startedAt` first
```
{ id: "crav…", startedAt: ISO, endedAt: ISO|null, outcome: "passed"|"drank"|null,
  what: string (trimmed), createdAt: ISO, updatedAt: ISO }
```
Open = `endedAt` null. `endCraving` fills `endedAt` (patch.endedAt || existing || now) and `outcome` (patch.outcome || existing || "passed"); `what` replaced only if patch supplies it.

**break** (store `breaks`, DB v6, index `on`) — sorted newest `on` first
```
{ id: "brk…", on: "YYYY-MM-DD", what: string, cravingId: string|null,
  days: { "1": { note: string, done: { taskId: true } }, "2": {...}, "3": {...} },
  closedAt: ISO|null, createdAt: ISO, updatedAt: ISO }
```
`days` keys are the day number as string; `done` only has keys that are ticked (untick = delete key); `note` trimmed. Open = `closedAt` null. At most one open (startBreak returns the open one if present).

**checkin** (store `checkins`, DB v5, index `on`) — sorted newest `on` first
```
{ id: "chk…", who: "sponsor"|"sponsee", on: "YYYY-MM-DD",
  values: { fieldId: string }, notes: string (trimmed), createdAt, updatedAt }
```
One per (who, on). `saveCheckin` merges: `values` = existing.values overlaid with patch.values; `notes` replaced only if patch.notes given (trimmed). Field ids: sponsor — `abstinent`, `forMyself`, `forOthers`, `hiding`, `feeling`, `questions`; sponsee — `abstinent`, `forHimself`, `forOthers`, `okay`, `questions`. `abstinent` values: `"yes"`, `"no"`, sponsee also `"unknown"`; `""` means cleared. Text values stored trimmed.

**meeting** (store `meetings`, DB v4, index `on`) — sorted `on` desc, then `createdAt` desc
```
{ id: "meet…", on: "YYYY-MM-DD", where: string (trimmed), shared: bool,
  what: string (trimmed), createdAt, updatedAt }
```
Dated by the day, not the minute (a meeting on Tuesday written up Wednesday stays Tuesday).

**message** (store `messages`, DB v7, index `sentAt`) — sorted `sentAt` desc
```
{ id: "msg…", who: "sponsor"|"sponsee"|"spouse", text: string (trimmed, non-empty),
  how: "text"|"shared"|"copied", sentAt: ISO, on: "YYYY-MM-DD" }
```
No createdAt/updatedAt. `saveMessage` REJECTS an empty text with error message "There is nothing in the message." (default `who` "sponsor", `how` "copied").

**message draft** (localStorage key `ams-big-12s:message-draft`, synchronous, not in backup): `{ who: string, text: string (untrimmed), updatedAt: ISO }`. Empty/whitespace text = draft cleared (key removed). Loaded at boot only if text non-blank. Native equivalent must survive the app being killed in background (write synchronously/immediately on background) and must stay local-only (not synced/backed up).

## 4. Craving screen — "Right now"

Entry: Home's full-width urgent row (label "I have a craving", note = `cravingStateLine()`); Back "‹" → Home. Title "Right now"; subtitle = `cravingStateLine()`.

### 4.1 State line (`cravingStateLine`, also Home note)
Open craving → "One open, since HH:mm". Else no closed craving → "" (empty). Else days = daysSince(latest endedAt): `<1` "One earlier today"; `1` "None since yesterday"; else "None for N days". (latest = first closed row in newest-startedAt order.)

### 4.2 Top to bottom
1. **Live box** (only when a craving is open): label "Going since", the start time `HH:mm`, elapsed "<lengthOfTime(minutes)> so far" (minutes = round((now − startedAt)/60000), min 0; repaints on the minute — start a minute-aligned timer on appear, stop on leave). Buttons: primary "It has passed", quiet "Say how it ended".
2. **Start** (only when none open): full-width primary "I am having one now"; hint "Writing it down starts a clock, and gives you one more of these to look back on."
3. **Three-days offer row** (hidden unless `cravingNeedingPlan`): label "The three days", note "For the one on <shortDate(startedAt of that craving)>", "›". Tap → Starting again screen with bounce sheet pre-filled from that craving (§5.5).
4. Heading "Do this now" — panel of five opening rows (§4.4).
5. Heading "Or reach somebody" — panel: ring rows (§4.5), then two fixed rows:
   - "Say something to them" / note "Speak it into the phone when ringing is too much" → opens Message screen with no preset person (§8).
   - "Write down what is going on" / note "It goes on the list for your sponsor" → opens the note sheet new with tag `sponsor`.
6. Heading "Or say it out loud" — panel of prayers (§4.6); heading + panel hidden when neither prayer resolves.
7. Heading "Or read a little" — passage card: label "From the book", passage text, where-line (§4.7). Then one do-row "More About Alcoholism" / "The chapter on exactly this" → opens reader at section `ch03`, paraIndex 0 (this IS reading, so it records position). Row hidden when section `ch03` is missing or has no paragraphs.
8. Heading "The ones before this", summary hint (§4.3), card list (§4.8).

Nothing on the page navigates except the explicitly "going somewhere" rows (ring `tel:`, Say something, Write down, chapter, passage, three-days offer). Every move and prayer opens **in place**. On every arrival at the screen all open rows are collapsed (`movesOpen`, `prayersOpen` cleared). The book passage and chapter are below the doing — never move them to the top.

### 4.3 Summary wording (`cravingSummaryLine`)
Let `total` = all rows (open included), `closed` = rows with endedAt, `passed` = closed rows whose outcome !== 'drank' (so null/"passed" count as passed), `longest` = max cravingMinutes over closed rows (rounded minutes; null if endedAt<startedAt).
- total 0 → "Nothing written down yet. The first one you sit through is worth having on this list."
- closed 0 (one open) → "This is the first one written down."
- closed 1 → passed 1: "One written down, and it passed." ; else "One written down."
- closed>1 and passed == closed → "<closed> written down, and every one of them passed."
- else → "<closed> written down, <passed> of them passed."
- if longest ≥ 1 → append " The longest ran <lengthOfTime(longest)>."
Never exclude drank rows from `closed`; "every one of them passed" only while true.

### 4.4 Moves (`CRAVING_MOVES`, in this order; Martin's own register — rewritable)
Row = icon, label, note, trailing "+"/"–" (Breathe has "›"). Tap toggles open in place (body shown under the row) except Breathe, which opens the breathing sheet.
1. `breathe` — "Breathe" / "Four in, hold four, six out" → breathing sheet (§4.9).
2. `headon` — "Meet it head on" / "Do not argue with it — look straight at it"; body: "Do not argue with it, and do not try to think about something else. That is a fight on its ground, and it wins there. Name it instead. This is a craving. It started, so it will stop. Every one before it did, and the list at the bottom of this screen is the proof of that rather than a promise about it."
3. `whatif` — "Think it through — what happens if" (i.e. "Think it through — what happens if") / "Past the first one, to the morning after"; body: "Play the whole thing forward. Not the first one — the second, the fourth, the morning, the call you would have to make, the count back to day one. A craving only ever shows you the first one. Make yourself watch the rest of it."
4. `shower` — "Get in the shower" / "Cold if you can stand it"; body: "Cold if you can stand it, warm if you cannot. It is not a trick. A body doing something else is a body that has stopped rehearsing, and ten minutes is usually enough for the worst of it to move."
5. `own` — "Something else that works" / note "Yours, and changed in Settings"; body = `helpsList` rendered as a bullet list with `richText`. If the (blank-line-filtered) list is empty: note becomes "Nothing written down yet — add yours in Settings" and the body is a small quiet button "Add them in Settings" → Settings at `settings-helps` (the button must not toggle the row).
Icons (SF Symbols in native): breathe=concentric circles, headon=eye, whatif=fork/branch, shower=drop, own=star.

### 4.5 Ring rows (`RING_PEOPLE`: sponsor, sponsee, spouse in that order)
For each role with a non-empty trimmed `…Phone`: a link row (opens phone dialler): label "Ring <name>" where name = `…Name` trimmed else lower-cased role label ("your sponsor"/"your sponsee"/"your spouse"); note "<Your sponsor|Your sponsee|Your spouse> · <phone exactly as typed>"; href `tel:` + phone with everything except `+` and digits stripped. Phone icon.
If NO role has a number: one button row — label "Add a number to ring", note "Sponsor, sponsee or spouse — it stays on this device" → Settings at `settings-people`.
(A name with no number gives no ring row.)

### 4.6 Prayers
Two rows (`CRAVING_PRAYERS`): "The third-step prayer" (step `step03`) and "The seventh-step prayer" (step `step07`). Wording is NEVER hard-coded: resolved via the step's `work.prayerRef` → section paragraph in the book. Row note = the section title; "+"/"–" toggles; body = the prayer paragraph text + small quiet button "Read it in place" (opens reader at that paragraph with `highlight` and `justLooking`, so reading position is not moved). A prayer whose paragraph cannot be resolved is dropped; if both dropped, heading+panel hide.

### 4.7 Passage card
Chosen at random from `data/daily.json` → `craving[]` (11 entries; fields `text, sectionId, sectionTitle, paraIndex, anchor`), never the same text twice running (remember last; if only one choice, allow repeat). Resolved against the live book via the anchor (`resolvePassage`; paraIndex null if this text copy lacks it). Card shows passage text; where-line "<sectionTitle> · tap to read it in place", or "<sectionTitle> — not in the text now loaded" with the card disabled when unresolved. Tap → reader at section/paragraph, `highlight: true`, `justLooking: true`. Card hidden if the list is empty. Re-picked on every screen render (arrival, after start/pass/save). (Passage text is book text — load from the data file; do not retype.)

### 4.8 Craving history list
Closed rows only, newest first, **first 10**; footer hint when more: "Showing the last 10 of <closed.length>." Each card (button): date `shortDate(startedAt)`; second line `HH:mm` of startedAt + (" · <lengthOfTime(minutes)>" when minutes known); outcome word "Drank" or "Passed" (anything not 'drank' = "Passed"); and below it the `what` text if present. Drank card has the red edge. Tap → craving sheet (§4.10) for that row. The open craving is not in this list.

### 4.9 Breathing sheet ("Breathe")
Sheet title "Breathe". Bare: ring with phase word + count inside, note line, chip "Sound on"/"Sound off" (toggle persists `breathSound`), buttons primary "Start"/"Stop" and quiet "Close".
- Initial: phase "Ready", count empty, note "In for four, hold for four, out for six. Follow the ring.", button "Start", ring in rest state.
- Cycle (`BREATH_CYCLE`): `in` "In" 4 s → `hold` "Hold" 4 s → `out` "Out" 6 s; 14 s per breath; whole seconds only; counts DOWN from the phase length (4,3,2,1 / 4,3,2,1 / 6,5,4,3,2,1).
- Start: reset to phase 0, count 4, button text "Stop", paint, play tone for `in`, schedule ONE timeout of 1 s (never an interval). Each tick: count−1; at 0 advance phase; after `out` wrap to `in` and `breathCycles += 1`; set count to new phase length; play a tone **only on the turn of the phase** (never one a second); repaint; reschedule.
- Paint: phase word = label; count = remaining; ring state class `is-in`/`is-hold`/`is-out` (ring grows on in, stays big on hold, shrinks on out); ring transition duration = phase seconds (ring and count cannot drift). Note: if `breathCycles` > 0 → "<n> breath" / "<n> breaths so far" ("1 breath so far"? — exact: `breathCycles + (1 ? ' breath' : ' breaths') + ' so far'`); else "Follow the ring. Stop whenever you like."
- Stop (tap "Stop"): cancel the timer; button → "Start"; phase "Stopped"; count empty; ring reset; note: cycles>0 → "<n> breath(s). Start again whenever." else "Start again whenever you like."
- The clock MUST also stop when the sheet closes (by any route) and when the app goes to background/hidden — otherwise ring and count disagree on return. Reduced Motion: ring flattened (no scaling); words and count carry the exercise.
- Tones (`BREATH_TONES`, sine wave): in = 392 Hz, hold = 523.25 Hz, out = 293.66 Hz. Envelope: gain ramped exponentially 0.0001 → 0.09 over 0.05 s, then → 0.0001 by 0.55 s; oscillator stopped at 0.6 s (never a square edge — no clicks). Played only if `breathSound` is on. Generated, no bundled audio. Audio session must be activated from the Start tap (user gesture). Toggling sound ON mid-exercise plays the current phase's tone immediately. Silent when off — absolutely.
- Chip "Sound on" (active/filled) / "Sound off" (aria-pressed true/false).

### 4.10 Craving sheet (end / edit)
Title: "How did it end?" when the row is open; "This one" when closed. Line: "Started <shortDate(startedAt)>, <HH:mm>" + (closed: " · ended <HH:mm of endedAt>"). Two outcome chips (exactly one active): "It passed" (`passed`, default for open rows / null outcome) and "I drank" (`drank`). Text box placeholder "What was going on? A line is enough." (prefilled with `what`). Buttons: primary "Save", danger "Delete" (always shown), quiet "Cancel".
- Save → `endCraving(id, {outcome: lit chip, what: box text})` (closes the open row if it was open, setting `endedAt` = now); close sheet; re-render screen; then `offerThreeDays(saved)`.
- Delete → confirmation "Delete this record? The list is worth more whole than tidy." (OK/Cancel); on OK delete, close, re-render.
- Cancel closes with no change. Editing a closed row never changes `endedAt`.

### 4.11 One-tap actions
- "I am having one now" → `startCraving()` (returns the existing open row instead of writing a second — **at most one open craving**; `openCraving()` = the newest unclosed row when several exist after restore) then re-render.
- "It has passed" → `endCraving(open.id, {outcome:'passed'})`, re-render, toast "That is one more that passed." (toast ~2.6 s). No sheet.
- "Say how it ended" → craving sheet on the open row.

### 4.12 The three-days offer (cravings × breaks)
- After saving a craving as `drank` (sheet Save), if `cravingNeedingPlan()` returns THAT same just-saved craving (`wanted.id === craving.id` — editing an old drank row later must not reopen it), show **drank sheet** (once).
- `cravingNeedingPlan(today)`: null if any break is open; take the most recent closed (has `endedAt`) craving with outcome 'drank' (first in list order = newest startedAt); null if a break exists with `cravingId` equal to it; null if dayNumber(today) − dayNumber(its `endedAt`) > 2 (i.e. offered only on the day it ended and the next 2 days = three days); else that craving. Declining leaves **no record**; the break's `cravingId` link is the only off-switch (no "dismissed" flag).
- **Drank sheet** (title "The three days"): line "Written down at <HH:mm of endedAt>."; hint "There is a page for the days after this one — three days of small things to do, the book on the same screen, and somewhere to write. It keeps, if now is not the time."; buttons primary "Open it" (→ Starting again screen + bounce sheet prefilled from the craving), quiet "Not now" (closes; nothing more said).
- Nothing about this reaches the Home screen's state lines.

## 5. Starting again — bounce screen

Entry: Home's quiet full-width row "I have broken my abstinence" (note "Three days, and what to do with them", or when a break is open "Day <n> — the three days are open" with a highlighted state), or via the offer rows above. Title "Starting again"; Back → Home. Nothing on the page scolds; no red.

### 5.1 Subtitle
Open break: day = `breakDay` ≤ 3 → "Day <d> of three"; else "<d> days on · <formatDay(on)>". No open break → "".
`breakDay(row, today)` = max(1, dayNumber(today) − dayNumber(row.on at local midnight) + 1) (day one = the day it happened, inclusive; keeps counting past 3, plan does not pretend to run).

### 5.2 No break open (`#bounce-none`)
Panel note: "If it has happened, it has happened. What is left is the next three days, and there is a way through them that is better than working it out on your own at four in the morning." Primary full-width "It happened". Hint: "Nothing is announced and nothing is sent. It starts three days of plain instructions with somewhere to write, and asks whether to count your days again from today."

### 5.3 Break open (`#bounce-open`), top to bottom
1. If the break has `cravingId` that resolves to a craving: do-row "From the craving you wrote down" / note "<shortDate(startedAt)>, <HH:mm>" + (craving.what ? " · <what>" : ""); tap → Craving screen. Hidden otherwise.
2. Field "What happened?" (3-row text box; placeholder "Plainly. Not why you are a failure — what happened."), prefilled from `break.what`; saved on `change` (leaving the field) — no Save button.
3. Three day panels (BOUNCE_PLAN), each: heading "Day <n>" + secondary "<title>" ; the task lines as tappable checkable rows (tick toggles `days[n].done[taskId]`, saved immediately, re-render); then a field labelled "Day <n> — anything worth writing down" (2 rows), saved on `change` as `days[n].note` (trimmed). Panel states: `is-now` when n == current day, `is-past` when n < current day, `is-complete` when every task of that day is ticked — which only appends the words "all done" after the day's title (e.g. "Day 1 · Today · all done"; the dot separator is rendered by styling with spaces either side — spec: show "all done" quietly, no badge, no colour change on the panel).
4. Heading "From the book" — panel of reading rows (BOUNCE_READING): do-rows with label = live section title, note = `why`, "›"; tap → reader at that section, paraIndex 0 (this counts as reading). A row whose section is missing/empty in this copy of the text is skipped.
5. Buttons: quiet "Copy this out" (→ copy sheet §5.6), quiet "The three days are done" (confirm "Close these three days? What you wrote is kept." → `closeBreak` sets `closedAt` = now; re-render; toast "Closed. What you wrote is kept.").

A break stays open until closed by hand, even past day 3.

### 5.4 History — heading "Before this"
Empty state (shown when no closed break): "Nothing written down. Long may it stay that way." Otherwise the **closed** breaks only, newest first, first 10: card with `formatDay(on)`, "<daysSince(on)> days ago" (always plural, e.g. "1 days ago" as in web — note this wart; native may say "1 day ago" if Martin agrees), and the `what` text if present. Tap → copy sheet for that break. (No "Showing last 10 of" footer here.)

### 5.5 Bounce sheet ("It happened")
Opened from "It happened" (no craving) or from an offer (with craving). Title "It happened". Line: "Nothing here is announced or sent. It is written down so that the next three days have a shape." If from a craving, hint (visible): "Taken from the craving you wrote down at <HH:mm of craving.startedAt>. Change it if that is not the day." Date field "When" (default today, or local day of the craving's `startedAt`; max = today). Chip, default ON: "Count my days again from then". Hint: "Leave that off and the day count stays as it is — it is your count, not the app's." Buttons primary "Start the three days", quiet "Cancel".
- Save: `startBreak(on, cravingId|null)` (returns the already-open break if any); if chip ON then `saveSettings({soberSince: on})` — **never reset the day counter silently** (chip is the explicit ask; OFF leaves soberSince untouched). Close sheet, render. The chip resets to ON each time the sheet opens.

### 5.6 Copy sheet content for a break (`breakAsText`, options: `what`, `craving` (only offered when the linked craving has text), `notes`, all default ON; labels "What happened", "What led to it", "What you wrote on each day"; sheet title "Starting again · <formatDay(on)>")
Plain text, lines joined by "\n":
```
Starting again — <dayText(on)>
<blank>
What happened            (if row.what and opts.what !== false)
<what>
<blank>
What led to it           (if linked craving has `what` and opts.craving !== false)
<craving.what>
<blank>
Day 1                    (for each plan day 1..3)
[x] <task text>          ("[x] " done / "[ ] " not done)
...
<blank>
<note>                   (only if day note exists and opts.notes !== false; preceded by a blank line)
<blank>
...
Copied from AMS Big 12S on <dayText(today)>.
```
Shows what is NOT done as well as what is.

### 5.7 BOUNCE_PLAN (verbatim; Martin's register; the doctor line stays FIRST on day 1 and is a fact, not a warning)
- Day 1, title "Today": tasks (ids): `doctor` "If you are physically unwell, ring a doctor first. Coming off drink can be dangerous, and this app is not the thing that helps with that." · `tell` "Tell your sponsor. Today, not tomorrow." · `eat` "Eat something. Drink water. Sleep if you can." · `meeting` "Get to a meeting, or ring somebody from one." · `write` "Write down what happened. Not why you are a failure — what happened."
- Day 2, title "Tomorrow": `tell` "Ring your sponsor again. Once is not the same as twice." · `read` "Read The Doctor’s Opinion. It is about the body, and the body is what yesterday was about." (curly apostrophe) · `before` "Write down what came before the drink — the hour, the day, the week." · `meeting` "Get to a meeting."
- Day 3, title "The day after that": `tell` "Ring your sponsor." · `read` "Read How It Works, from the beginning." · `learn` "Write down one thing you will do differently, and one thing you will ask for help with." · `rhythm` "Back to the daily rhythm: the tenth step tonight."
- BOUNCE_READING (section id → why): `doctors-op` "What drink does to a body like yours" · `ch03` "The mind on the way to the first one" · `ch05` "The whole of it, from the beginning".
Task ids are stored in `days[n].done`; keep them exactly (ids repeat across days — they are scoped by the day key).

## 6. Before we talk — check-in screens (sponsor and sponsee)

Entry: Home tiles "I’m meeting my sponsor" (note "<n> still to raise" or "Nothing waiting") and "I’m meeting my sponsee" (same). Opens for today, who ∈ {sponsor, sponsee}. Screen takes that person's colour. Back → Home. Header: title = spec.title ("Talking to my sponsor" / "Talking to my sponsee"); subtitle "Today" or `formatDay(day)` when viewing a past day; a top-bar button "Today" (label "Back to today") only when viewing a past day → reopens today.

### 6.1 Top to bottom
1. Heading "Before we talk" (`spec.heading`, same for both).
2. Panel of fields (spec fields, then notes). **No Save button**: text fields save when left (`change`), choice chips save immediately. A form filled in before a phone call must not be losable by putting the phone down.
3. Heading "To bring up": the notes tagged for this person and not yet discussed (`tag == who && discussedAt == null`), each shown with the normal note card (same card as Notes tab; ticking "talked about" works here and re-renders). Empty text: sponsor "Nothing waiting for your sponsor. Mark a note for them and it turns up here."; sponsee "Nothing waiting for your sponsee. Mark a note for them and it turns up here." (the empty paragraph is shown only when none waiting).
4. Buttons row: quiet "Write one down" (note sheet new with tag = who), quiet "Copy this list" (only if any waiting; copies `copyTalkList(waiting, who)` straight to clipboard: heading "To talk about with my sponsor" / "…my sponsee", blank line, per note "• <body>" and, if it hangs off a passage, "  <section title> — “<first 14 words>”"; toast "List copied" / "Could not copy" / "Copying is not available here").
5. Quiet full-width "Copy this page out" → copy sheet (§6.4).
6. Heading "Before today": history = this person's check-ins excluding the viewed day and excluding empty ones (`checkinIsEmpty`: no notes and no non-blank value), newest first, **first 10**; footer "Showing the last 10 of <n>."; empty (none) shows "Nothing written down yet. Today is the first." Card: `formatDay(on)`, gist line, notes text if any. Tap → opens that day.

### 6.2 Questions (`CHECKIN_SPECS`) — asymmetric on purpose, do NOT merge
Sponsor (about me): choice `abstinent` "Am I abstinent?" [Yes | No]; text `forMyself` "What have I done for myself today?"; `forOthers` "What have I done for others today?"; `hiding` "Do I hide anything?"; `feeling` "How do I feel?"; `questions` "Do I have any questions?".
Sponsee (about them): choice `abstinent` "Is he abstinent?" [Yes | No | Don’t know] (value `unknown`, curly apostrophe); text `forHimself` "What has he done for himself?"; `forOthers` "What has he done for others?"; `okay` "Is he okay?"; `questions` "Any questions?".
Both close with notes field `notes`, label "Notes from the meeting", 4 rows (text fields are 2 rows). Choice chips: tapping the lit chip clears it (value ""), no third "no answer" button.

### 6.3 Gist line (`checkinSummary`)
Parts joined with " · ": the abstinent answer as "<label> <choice label>" (e.g. "Am I abstinent? Yes") if chosen; "<n> answer"/"<n> answers" = number of non-blank text fields (excluding abstinent); "notes from the meeting" if notes non-blank.

### 6.4 Copy sheet and `checkinAsText`
Sheet title "<spec.title> · today" or "<spec.title> · <formatDay(day)>". Option "Notes from the meeting" (checked) offered only when notes exist. Under-preview note: empty day → "Nothing has been written for this day yet — only the questions would go."; else "About <n> words.".
Text: `<spec.title> — <dayText(day)>`, blank; for each spec field with non-blank value: label line, value line (choice shows its label, not its value), blank; fields with no answer are skipped and counted; then notes block (label "Notes from the meeting", text, blank) if notes and opts.notes !== false; then if any unanswered: "<n> question not answered yet." / "<n> questions not answered yet."; blank; "Copied from AMS Big 12S on <dayText(today)>.".
Generic **copy sheet** (used by check-in, meeting, bounce): title; hint "Only what you tick goes, and nothing is sent by this app — it is put on the clipboard for you to paste wherever you like."; checkbox rows (one per option); label "What will be copied"; read-only live preview; size line (default "About <n> words."); buttons primary "Copy" (clipboard; closes sheet; toast "Copied" or `config.copied`; failure toast "Could not copy"; no-clipboard toast "Select the text above and copy it"), quiet "Share…" (only if the platform has a share sheet; closes on success), quiet "Close". Composers live in the store layer, never scrape the screen.

## 7. A meeting

Entry: Home tile (note `meetingStateLine`: no meetings "", last today "One today", yesterday "The last was yesterday", else "The last was <n> days ago"). Title "A meeting"; subtitle = that line. Back → Home.

### 7.1 Top to bottom
1. Heading "To bring up": notes with `tag == 'meeting'` not discussed (same note card, can be ticked off here). Empty: "Nothing waiting. Mark any note **for a meeting** and it turns up here." Buttons: quiet "Write one down" (note sheet with tag `meeting`), quiet "Copy this list" (only if waiting; heading "To bring up at a meeting").
2. Heading "Were you there?" — primary full-width "I was at one" → meeting sheet (new).
3. Heading "Where you have been": summary hint (below) and card list: **first 12** rows (sorted on desc, createdAt desc); footer "Showing the last 12 of <n>." when more. Card: `meetingDayText(on)`, `where` (if any), filled badge "Shared" when `shared`, `what` text if any. Shared cards get the heavier edge. Tap → meeting sheet (edit).
4. Quiet full-width "Copy these out" → copy sheet "Where you have been" with options: "Only the last thirty days" (ON); "What was worth keeping" (ON; only offered if any meeting has `what`); "What is still waiting to be brought up (<n>)" (OFF; only if n>0 notes waiting for 'meeting'). Under-preview: "About <n> words." or, with no meetings, "No meetings written down yet — only the count would go, and it is nought."

### 7.2 Summary (`meetingSummaryLine`; shared with the copy)
`total`, `recent` = rows whose `on` ≥ today−29 days (last thirty days inclusive), `shared` = rows with shared true.
- total 0 → "Nothing written down yet. Nobody remembers in March how many they got to in January."
- else "One written down" (total 1) or "<total> written down" + ", <recent> in the last thirty days." + (shared>0 → " You spoke at one of them." (1) or " You spoke at <n> of them.").
No targets, no streaks, no 90-in-90, no quota.

### 7.3 Meeting sheet
Title "A meeting" (new) / "This meeting" (existing). Fields: "When" date (default today, max today); "Which one" text, placeholder "Where it was, or what it is called"; chips of **usual places** (`usualPlaces(6)`: distinct non-empty `where` values case-insensitively, newest first, max 6; tap fills the field); toggle chip "I shared" (off by default; on = `shared` true, active style); "Worth keeping" text (3 rows), placeholder "Something someone said, or something you want to think about.". Buttons primary "Save", danger "Delete" (only for an existing row), quiet "Cancel". Save → `saveMeeting` (trimmed fields; `on` default today), close, re-render. Delete confirm: "Delete this one? It comes off the count as well." No schedule store — places are derived.

### 7.4 Copy text (`meetingsAsText`; options `recent` (default true), `what` (true), `raise` (false))
```
Meetings
<blank>
<meetingSummaryLine()>
<blank>
The last thirty days:      (if recent) — or "All of them:" when not recent and there are rows
<blank>                    (when either heading line was written)
<meetingDayText(on)> · <where> · shared      (parts only when present)
    <what>                 (4-space indent; only if opts.what !== false)
Nothing in that stretch.   (if no rows)
<blank>
To bring up:               (only if opts.raise and notes waiting)
• <note body>
<blank>
Copied from AMS Big 12S on <dayText(today)>.
```

## 8. Say something — message screen

Entry: Home tile "I want to say something to someone" (note `messageStateLine`), Craving "Say something to them" row, or "Say it again" from a past message. Title "Say something"; subtitle `messageStateLine()`; Back → Home (leaving the screen flushes the draft immediately).

### 8.1 State line
No messages: "Nothing sent yet". Else days = daysSince(latest sentAt): `<1` "You wrote to <who> today" (who = `messageWhoText`: configured name else lower-cased role label, e.g. "your sponsor"); `1` "The last was yesterday"; else "The last was <n> days ago".

### 8.2 Who you can write to (derived, not configured)
Roles in order sponsor, sponsee, spouse with labels "Your sponsor", "Your sponsee", "Your spouse"; included when name OR phone non-empty (trimmed). A name alone suffices (share sheet needs no number; only a text message does). 

### 8.3 Top to bottom
- **Nobody set up** (no people): single do-row "Add someone to write to" / "Sponsor, sponsee or spouse — it stays on this device" → Settings at `settings-people`; compose area hidden.
- **Compose area** (when at least one person):
  1. Heading "Who to": chips (one per known role), label = name else role label ("Your sponsor"…); active chip filled. Current role is `messageWho`; if the chosen role no longer exists, fall back to the first known (or sponsor). Screen takes that person's colour. Switching person KEEPS the words in the box (flush + re-save draft with new role), re-renders send rows.
  2. Heading "What to say": big multi-line box (7 rows min, grows with content, min height 150 pt), placeholder "Tap the microphone key on your keyboard and just talk." Typing: grows the box, saves draft after 400 ms debounce, updates hint + sms link on every keystroke (but does NOT rebuild the send rows).
  3. Hint under the box: box non-empty → "<n word(s)> · it saves as you go" (`1 word` / `N words`); empty → "Nothing is sent by the app itself. You choose which way it leaves, and it saves as you go."
  4. Label "Somewhere to start": opener chips (verbatim, in order): "Can we talk when you get a minute?" · "I am struggling tonight." · "Just checking in." · "Thank you for earlier." Tap APPENDS: existing text (trailing whitespace trimmed) + "\n" + opener + " "; if the box is empty, just opener + " "; focus box with cursor at end. Never replaces. They are openers, not messages.
  5. Heading "How to send it" — panel of send rows (§8.4).
- Heading "What you have sent": summary hint + list (§8.5). Always shown.

### 8.4 Send rows — built conditionally; a button that cannot work is not shown
1. If the current person has a phone: "Send it to <who> as a text" / note = phone (as typed). `sms:` + phone stripped to `+`/digits + `?body=` + percent-encoded text. (Native: open Messages composer with recipient + body.) If the box is empty on tap: do not open; toast "There is nothing in the box yet." Otherwise open and record `how: 'text'` immediately (the tap is the last thing the app sees).
2. If the platform has a share sheet: "Send it another way" / "WhatsApp, Signal, mail — whatever you use". Empty → toast "There is nothing in the box yet.". Else open share with the trimmed text; record `how: 'shared'` only when share completes; if the user backs out/cancels, record nothing.
3. Always: "Copy it" / "To paste wherever you like". Empty → toast "There is nothing in the box yet."; else copy trimmed text to clipboard; success → record `how: 'copied'`; failure → toast "Could not copy"; no clipboard → toast "Select the text above and copy it".
4. If the person has a name but NO phone: "No number for <who>" / "Add one and you can text them from here" → Settings at `settings-people`.

### 8.5 Recording a message (`recordMessage(how)`)
Trimmed text must be non-empty (else return). Cancel pending draft timer; `saveMessage({who: messageWho, text: trimmed, how})` → writes `{id, who, text, how, sentAt: now, on: today}`; then clear the draft (remove key); clear the box; re-render (sub line, list); update Home if it is the screen underneath. Toast: how == 'text' → "On its way to your texts, and kept here."; else "Kept here as well.". Errors → toast of the error message. A record is written only when the message actually leaves. An empty box writes nothing. **A draft is never in the list.** The app never learns whether it arrived.

### 8.6 What you have sent
Summary (`messageSummaryLine`): none → "Nothing sent from here yet."; else "One sent from here" (1) or "<n> sent from here" + ", <recent> in the last thirty days." where recent = `one` for exactly 1 else the number; recent = rows with `on` ≥ today−29. (Heading is "What you have sent" — never any claim of delivery.) List = **first 10** (newest `sentAt`), footer "Showing the last 10 of <n>.". Card (edged in recipient colour): recipient `messageWhoText(who)`; `shortDate(sentAt) · HH:mm`; how word `messageHowText`: `text` → "By text", `shared` → "Shared", `copied` → "Copied", anything else "Taken out of the app"; then the full text. Tap → past-message sheet.

### 8.7 Past-message sheet
Title "What you sent <messageWhoText(who)>"; line "<shortDate> · <HH:mm> · <how word lower-cased>" (e.g. "by text"); read-only box with the text. Buttons: primary "Say it again", quiet "Delete", quiet "Close". Opening it first flushes the current draft (so the draft can be restored). "Say it again": close; open message screen for that recipient; append the old text UNDER whatever is in the box (existing trimmed-right + "\n" + old text; if empty just the old text), grow box, save draft (role + text). Never overwrite the newer words. Delete → confirm "Delete this one? It comes off the record as well."; on OK delete, close, re-render.

### 8.8 Draft lifecycle
`openMessage(who?)`: if `who` given → that role; else if draft exists with `who` → that role; else stay on last (default sponsor). Box prefilled with draft text (or empty). Draft written: 400 ms after typing, on opener tap, on person change, on app background (`visibilitychange`/`pagehide`), on leaving the screen, before the past-message sheet opens. Draft cleared when text is blank or after a successful record. Not in backup, not in the messages store.

## 9. Derived helpers — exact semantics

- `waitingFor(tag)` (Home notes): count of notes with that tag and `discussedAt` null. Note fields used here: `id, body, tag ('' | 'sponsor' | 'sponsee' | 'meeting'), discussedAt, sectionId, paraIndex, stepId, createdAt, updatedAt`.
- `cravingMinutes(row)` = round((endedAt − startedAt)/60000), null if either missing or negative.
- `dayNumber(date)` = whole local days since a fixed epoch (used only for differences).
- `lastActivity` (Home "last used") counts craving and meeting `updatedAt||createdAt` — keep that behaviour if Home is ported by another lane.
- Bounce offer/craving link: `breakForCraving(cravingId)` = first break with that `cravingId`; `cravingForBreak(row)` = craving with `row.cravingId`.

## 10. Surprises and traps for the port

- Plural wart: bounce history says "1 days ago" (web `daysSince + ' days ago'`).
- Craving history shows only CLOSED rows; the open one lives only in the live box. Open-row note: restored data could have several open rows — show the newest only; closing one leaves others open (web behaviour).
- `cravingNeedingPlan` uses `endedAt` of the drank craving (not `startedAt`) for the 3-day window, but the bounce sheet's default date uses `startedAt`.
- Breath note string: `breathCycles + ' breath'|' breaths' + ' so far'`; the idle/stop notes are different strings (see §4.9).
- Message `how` is `"text"` while the label is "By text" and the toast for text says "On its way to your texts, and kept here."
- Prayers and the craving passage are never hard-coded: they come from the book data via section ids (`step03`/`step07` `work.prayerRef`, `daily.json → craving`, `ch03`, `doctors-op`, `ch05`). If the text is absent the rows hide or disable — design the native book layer to provide `getSection`, `resolveStepRef`, and `resolvePassage` for this lane.
- `breathSound` is the only setting changed from a sheet rather than Settings (deliberately — that is where you decide you want it quiet).
- Message-draft `who` may name a role that has since been removed from Settings; fall back to the first known role (or sponsor).
- Settings "People you can ring" intro text still says the numbers are used "for one thing"; since 2.19 names/numbers also drive the message screen. Wording left as in web; Martin may want it updated.

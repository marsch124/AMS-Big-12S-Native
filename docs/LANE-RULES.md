# Rules for lane helpers (Big 12S native 3.0)

**Where:** only your own working copy (`../AMS-Big-12S-Native-wt-<lane>`), only your branch `wt-<lane>`. Never touch main, the other copy, the web app folder (read-only), simulators, or anything of Martin's.

**Files you may write:** your lane's stub file (`App/Sources/StepsScreens.swift` or `App/Sources/PeopleScreens.swift`) and NEW files whose names start with your lane's words (Steps…/Tradition… · Craving…/Bounce…/Meeting…/Checkin…/Message…/People…), plus `Tests/<Lane>Tests.swift`. Do NOT edit the core files (Store, Model, JSONValue, BookData, Theme, RootView, Notes, Reader, Settings, Home). If you need a helper the core lacks, write it as an `extension` in your own files. Keep the stub type names and initialisers exactly (`StepScreen(stepId:)`, `CheckinScreen(who:)`, `MessageScreen(who:)` …) — RootView routes to them.

**Core you build on (read these files first):**
- `Store.shared` (`@EnvironmentObject var store: Store`): `rows(.kind)`, `row(.kind, id)`, `save(.kind, rec)` (adds or replaces by id; stamps `_mt`, `createdAt`, `updatedAt`), `remove(.kind, id, toast: "…")` (gives Undo), settings `text/list/flag/number(key)`, `set(key, value)`, `textBinding(key)`, `data.stepPrefs` + `setStepPrefs { $0.set(...) }`, `showToast`, `tick` (changes each minute).
- `Rec`: a row's JSON fields — `s("k")`, `sOpt`, `i`, `n`, `b`, `strings`, `obj`, `set("k", value)`. Keep the web app's field names exactly (backups go both ways).
- `Library.shared`: `section(id)`, `stepList`, `step(id)`, `traditionList`, `tradition(id)`, `resolve(BookRef)` (nil = say it is missing; never open a guess), `paragraph(ref)`, `place(sectionId)`, `cravingPassage()`, `passage()`. `BookRef(jv)` reads `{sectionId, anchor, paraIndex, label, why}`.
- `Notes` rules + `NoteCard(note:onEdit:)` + `NoteEditor(note:, stepId:, traditionId:, questionId:, presetTag:)`.
- `Router` (`@EnvironmentObject var router: Router`): `open(.route)`, `read(sectionId, para:)`. Routes are in RootView.swift.
- `Theme` colours (one per part / per person: `Theme.person(who)`), `Card(edge:)`, `ColourTile`, `MainButtonStyle(color:)`, `copyOut(text, said:)`, `Day.iso()/shift/long/short/number`, `ISO.string()/parse`, `uid(prefix)`.

**Look (Martin's rules):** Apple's own style, SF Symbols only (never emoji), compact (Apple standard text sizes, small padding), colourful — your part's colour on headings, buttons and marks; the main button is full colour, never grey; every sheet where something is changed has Cancel and Save (or Done). A mark or colour means ONE thing. A button that is only a symbol gets a word unless everyone knows it (+, gear). Content gets `.frame(maxWidth: 700)` centred so iPad reads well; iPhone and iPad, day and night.

**Words:** this is a recovery app Martin really uses. Use the web app's words verbatim (from the spec), its careful tone. Never write book text from memory — every quote comes from `Library` via a reference. Fix plain plural slips ("1 days" → "1 day").

**Identifiers:** every button, field and list row a test might need gets `.accessibilityIdentifier("…")`.

**Build and test in your copy:** `xcodegen generate` then
`xcodebuild build -project AMSBig12S.xcodeproj -scheme AMSBig12S -destination 'generic/platform=iOS Simulator' -derivedDataPath build CODE_SIGNING_ALLOWED=NO`
Must say BUILD SUCCEEDED. Every new rule (counting, summaries, which row is open, copy-out text) gets one small unit test in `Tests/<Lane>Tests.swift` (`@testable import AMSBig12S`); make sure it COMPILES (`xcodebuild build-for-testing … -destination 'generic/platform=iOS Simulator'`), do not run simulators. Do not commit the .xcodeproj (gitignored).

**Finish:** `git add -A && git commit` on your branch (message ends with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`). Report once, ≤25 lines: what is built, files, the exact headings/buttons shown, anything left out and why, and the test names.

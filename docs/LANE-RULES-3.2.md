# Lane rules — Big 12S 3.2 (36 picks, six lanes)

Read `docs/LANE-RULES.md` first: everything there still holds (look, words, identifiers, build command, tests, commit, never touch other copies / web folder / simulators / Martin's data). This file adds what is new.

**Your copy:** `/Users/martinschabbauer/Developer/AMS-Big-12S-Native-wt-<lane>` on branch `wt-<lane>`. Build there with `-derivedDataPath build` (inside your copy).

**Groundwork already on your branch (use it, don't rewrite it):**
- `Reminders` (Reminders.swift): `Reminders.daily` (passage, step 11 morning/evening, step 10) shown in Settings › Reminders; `Reminders.once(id:at:body:route:)`, `Reminders.weekly(id:weekday:hour:minute:body:route:)`, `Reminders.cancel(id)`, `Reminders.set(_:on:time:)`, `Reminders.isOn/time`. Tapping one opens its `route`.
- `Links.open(url)`: `big12s://craving | today | step/<id> | tradition/<id> | meeting | read/<sectionId>/<para> | notes | gratitude`. The app handles `.onOpenURL`.
- New lists (`Kind`): `.gratitude`, `.groups`, `.service`, `.highlights` — rows via `store.save/remove/rows` like the others. Routes `.gratitude`, `.groups`, `.service` with stub screens (GratitudeScreen.swift, MeetingGroupsScreens.swift).
- `Router.shared.cameFrom` — set when `router.read(...)` takes you into the book from another tab (tab + its path).
- `CravingLive.sync(store)` is called after every save (CravingLive.swift, empty).
- `store.data.devices` (last write per device) is already shown in Settings.

**Owners — write ONLY your files.** A file not listed for you is read-only for you. New files must start with your lane's word.
| lane | picks | your files |
|---|---|---|
| system | 1, 2, 3, 6 | NEW widget extension target in `project.yml` + `Widgets/` folder; `CravingLive.swift`; new `System*.swift` (App Intents, Siri phrases, icon menu). `project.yml` is yours alone. |
| craving | 4, 7, 8, 34, 37 | `PeopleScreens.swift`, `PeopleRules.swift`, `PeopleParts.swift`, `CravingTones.swift`, `GratitudeScreen.swift`, `HomeScreen.swift`, new `Craving*.swift`/`Gratitude*.swift` |
| reader | 9–15, 17, 23, 46 (Read tab only) | `ReaderScreen.swift`, `ContentsScreen.swift`, new `Reader*.swift` |
| notes | 18, 19, 20, 30, 31, 32, 33, 36, 46 (Notes tab only) | `NotesScreen.swift`, `MeetingViews.swift`, `CheckinViews.swift`, `MessageViews.swift`, `BounceViews.swift`, `MeetingGroupsScreens.swift`, the `person(...)` rows of `SettingsScreen.swift` only, new `Notes*.swift`/`Groups*.swift`/`Service*.swift`/`Contact*.swift` |
| steps | 25, 26, 27, 28 | `Steps*.swift` |
| app | 44, 46 (the frame), 47, 48 | `RootView.swift`, `Big12SApp.swift`, the "Your data"/backup section of `SettingsScreen.swift` only, new `App*.swift`/`Onboarding*.swift`/`Monthly*.swift` |

Nobody touches Store/Model/JSONValue/BookData/Theme/Reminders/Links except through extensions in their own files.

**Every lane, pick 49:** in your own files, make tap targets at least 44 pt and let text grow with the iPhone's text size (use text styles like `.body`, `.subheadline`, never fixed point sizes for reading text except the book itself, which has its own size setting; allow wrapping instead of truncation where words matter).

**Report** (≤25 lines): per pick number, what was built and the exact on-screen words; files; anything left out and why; tests added.

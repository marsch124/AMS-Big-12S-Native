import SwiftUI

/// What's new — every version, newest first. 3.0 is the native app; 2.43 and older are the web app it came from.
struct WhatsNewScreen: View {
    private struct Version: Identifiable {
        let id: String
        let heading: String
        let lines: [String]
        init(_ v: String, _ title: String, _ lines: [String]) { id = v; heading = "\(v) — \(title)"; self.lines = lines }
    }

    private static let current: [(String, [String])] = [
        ("3.4 — 21 December 2026", [
            "Walk Through's Board now shows your \"Three good things today\": how many of the three you have written (for example 2 of 3), a small line of the last seven days, and today's passage.",
            "When all three are written, the step \"Big 12S — Today\" in Walk Through ticks itself. It never asks you for anything and says nothing about cravings.",
            "It is a small file the app keeps in iCloud for Walk Through. Nothing you wrote leaves your own iCloud, and nothing else in the app changed.",
        ]),
        ("3.3.2 — 8 December 2026", [
            "The All keys window now fits the screen. Before, it was cut off on the left and right on an iPhone, and cut on the right on an iPad standing upright beside the side bar. Now on an iPhone the cards stand one under the other and scroll if they are tall; on a wide iPad they stand in two columns as before.",
            "Nothing else changed, and nothing you wrote is touched.",
        ]),
        ("3.3.1 — 3 December 2026", [
            "The key for the All keys window is now Shift-Command-? (⇧⌘?), the same key as in every one of my apps. Before, it was written as ⌘?. Hold ⌘ on an iPad with a keyboard and choose Show All Keys to see it.",
            "In the window the cursor starts in the search box. Tab goes to Help. Return = Done, Esc closes.",
            "Nothing you wrote is changed, and the iPhone looks as it did.",
        ]),
        ("3.3 — 3 December 2026", [
            "On an iPad with a keyboard, press ⌘? (or hold ⌘ and choose Show All Keys) and one window lists every key in small cards: Go to, Write and find, Help. Each key stands right after its words, and a search box on top finds one.",
            "Help in that window opens How it works; Done closes it. The keys cannot be changed, so there is no settings button.",
            "Nothing you wrote is changed, and the iPhone looks as it did.",
        ]),
        ("3.2 — 29 November 2026", [
            "This is the biggest round since the native app began: 36 things, grouped below by what they help with.",
            "Nothing you wrote is changed. Everything new sits beside what was there.",
        ]),
        ("3.2 · When it is bad", [
            "Press and hold the app icon on your Home Screen and choose I have a craving, and the craving page opens at once.",
            "The same button, I have a craving, can sit in Control Center and on the Lock Screen.",
            "While a craving is open, the Lock Screen shows a small card, A craving · so far, with a clock counting up. A tap opens the craving page.",
            "Say “I have a craving in Big 12S” to Siri and the craving page opens.",
            "Breathe now taps softly on your hand as you breathe in and out, and stays still while you hold. The new chip Taps on / Taps off switches it.",
            "Twenty minutes after a craving starts, a reminder asks, “How did it end? Say it in a word when you can.” It goes away when you close the craving.",
            "When there are three cravings or more, a quiet chart called When they come shows how many came in the morning, afternoon, evening and night. It only counts; it never judges.",
            "Next to Ring, each person you can reach has FaceTime.",
            "A new page, Three good things, has three short lines for today. It saves as you type, and earlier days are kept below.",
            "Today has a new card, Three good things today, in gold, that says how many of the 3 you have written.",
        ]),
        ("3.2 · Reading", [
            "Select words and choose Highlight, then one of five colours: Yellow, Green, Blue, Pink or Purple. Tap a highlight to change its colour or choose Remove highlight.",
            "The Read tab has a new list, Highlights, with the words and the colour of each. A tap opens the page; swipe to Remove.",
            "On an iPad held sideways, two pages show side by side, like an open book. The bottom line then says Pages 3–4 of 12.",
            "Read aloud, at the top of the page, reads the chapter to you. You can Pause it, set the Speed to Slower or Normal, and Stop it.",
            "When you came into the book from a step, a note, the craving page or another tab, a button at the bottom says Back to Step 4 (or Notes, Today, Search…) and takes you back there.",
            "Text options has a new part, Page colour: Follow day and night, Paper (warm cream) or Night.",
            "A slider at the bottom lets you jump anywhere inside the chapter.",
            "Select words and choose Share as picture to make a card with the passage and Alcoholics Anonymous, 1939, ready to send.",
            "At the end of a personal story, Mark as read ticks it. Ticked stories show a blue tick on the Read tab; tap the tick to take it back.",
            "Search now looks in the book and in your own notes together: the results are in two parts, Your notes and In the book.",
            "On an iPad, Read has three columns: the contents on the left, the page in the middle, and on the right the notes and highlights of this chapter. Columns shows or hides them.",
        ]),
        ("3.2 · Notes", [
            "On an iPad, Notes has three columns too: the filters, the list, and the note itself.",
            "Swipe a note to the right and it is Talked about (or Back on the list). Swipe it to the left and it is deleted, with Undo.",
            "Each list now has a button, Arrange — drag to put them in order. Press the three lines at the right of a note and drag it. The top one comes first in the call, and in Copy this list.",
            "Your spouse has a tag, filter and list of their own, in crimson, next to Sponsor, Sponsee and Meeting. On a note, Bring this up with has a new chip: My spouse.",
        ]),
        ("3.2 · Steps", [
            "Step 4 has a button, Print or save as PDF. The three tables come out in their classic columns, on A4 sideways, dated today, and you see it before it goes anywhere.",
            "Step 10 has a switch, Remind me each evening, with the time you choose.",
            "Step 11 has two cards, In the morning and In the evening. Each shows the book’s own words, a link into the book, and a switch, Remind me in the morning or Remind me in the evening.",
            "A question you have answered more than once shows a small clock chip, n earlier. It opens Your answers over time, every answer with its date, the newest marked latest.",
        ]),
        ("3.2 · Meetings and people", [
            "A new page, Your groups, keeps the groups you go to every week: day, time, place and address.",
            "Each group can ring a reminder before it starts: 15 minutes, 30 minutes or an hour. The meeting page says which one is next.",
            "Each group has Directions, which opens the address in Maps, and Add to Calendar.",
            "A new page, Service, keeps what you have taken on, such as Chair, Coffee or Key holder. It is in three parts: Now, Still to start and Earlier.",
            "In Settings, under each person’s name and number, From Contacts fills them in from your address book.",
        ]),
        ("3.2 · Every day", [
            "Settings has a new part, Reminders. You pick a time for today’s passage, for step 10 in the evening, and for step 11 in the morning and in the evening. A tap on a reminder opens its page.",
            "Reminders are kept on the device you set them on, so your phone can ring and your iPad stay quiet.",
            "A welcome of three screens shows once, the first time. Settings has Show the welcome again.",
        ]),
        ("3.2 · Your data", [
            "Settings shows, for each device, when it last wrote, for example “iPhone last wrote 2 hours ago”.",
            "Once a month, the first time you open the app, a readable PDF of everything you wrote is saved into the BU folder. It holds Notes, Step work, Cravings, Meetings, Check-ins, Gratitude and Service.",
            "Make the readable PDF now makes one whenever you like. Under it, Last says when the last one was made.",
        ]),
        ("3.2 · iPad and ease", [
            "On an iPad with a keyboard: ⌘N is a new note, ⌘F searches the book, ⌘1 to ⌘5 open the five tabs, and ⌘, opens Settings.",
            "On a wide iPad, Today is wider and shows three tiles in a row.",
            "Buttons and rows are now at least as tall as a fingertip.",
            "Text grows with the text size you chose in your iPhone’s own settings.",
        ]),
        ("3.2 · Look", [
            "The S12 on the app icon is now set in Apple’s own typeface, SF Pro.",
            "Highlights come in five colours, and your gratitude is gold. Both are listed in How it works, under Signs in this app.",
        ]),
        ("3.1 — 29 November 2026", [
            "Your data now lives in a folder you choose in iCloud Drive, in a file called big12s.json.",
            "Backups and the daily safety copies go in a subfolder of that folder called BU.",
            "On each device, first your iPhone and then your iPad, the app asks once with a card on Today called Choose where your data lives.",
            "You pick the folder in Files, because Apple only lets an app into a folder you picked yourself.",
            "Until you pick it, the app keeps working in its own hidden iCloud space.",
            "When you pick the folder, everything already written in the hidden space is brought into it, merged, and nothing is lost.",
            "Settings has a new part called Where your data lives, which shows the folder and has Choose another folder.",
            "Create backup now saves straight into BU as ams-big-12s-backup and the date, and tells you so.",
            "Bring in a backup from the web app is unchanged: in the web app choose Settings, then Create backup, and pick that file here, because it is not automatic.",
            "The app icon is the web app’s book again, a cream book with a dark bookmark on brown, now with S12 on the cover.",
        ]),
        ("A new app", [
            "Big 12S is now a real app on your iPhone and iPad, not a web page. It opens at once, works without a connection, and never loses its place because a browser cleared something.",
            "Your notes, bookmarks, step work, cravings, meetings, check-ins and messages are kept in your own iCloud Drive, in one file called big12s.json. iPhone and iPad share it, so what you write on one is on the other.",
            "There is no account, no sign-in and no server. Nobody else can see what you write.",
        ]),
        ("Bring your web app in", [
            "Settings › Bring in a backup from the web app reads the backup file your web app made and adds it to what is here. Notes, bookmarks, step work, cravings, meetings, check-ins, messages, your place and your settings all come across.",
            "Bringing a backup in never removes anything. If a note exists in both places, the newer one wins. A safety copy is made first.",
            "Create backup makes a file in the web app’s own shape, so either app can read it back.",
            "The web app’s look themes (Morning, Light, Sepia, Dark) do not come across. The app follows your iPhone: day is day, night is night.",
        ]),
        ("The front page", [
            "Colour tiles. I have a craving is one row of its own at the top, in coral. Under it: Continue reading, today’s passage, and six tiles — I want to read, I’m going to a meeting, I’m meeting my sponsor, I’m meeting my sponsee, I want to say something to someone, I want to write something down.",
            "Each part has its own colour, and each person has one: sponsor purple, sponsee amber, spouse crimson. The same colour follows them everywhere.",
            "The tiles that name a person show the name you gave them in Settings. “Going on now” shows on the craving row while one is open.",
            "Five tabs along the bottom: Today, Read, Steps, Notes, Search. On the iPad they can sit in a sidebar.",
        ]),
        ("Reading", [
            "Pages you swipe, like Apple Books. The chapter is laid out in pages that fit your screen, and turning the device or changing the text size lays it out again, on the same paragraph.",
            "Select words and choose Add note or Bookmark. The note is kept against that paragraph and finds it again by its opening words.",
            "A paragraph with a note carries a small orange note mark in the margin. Tap it and that paragraph’s notes open, with a button to add another.",
            "The bookmark at the top is empty or filled. Tap it to mark or unmark the page you are on.",
            "Text options (the text-size button): size, spacing (Tight, Normal, Airy) and typeface (Book or Plain), with a real passage as the preview.",
            "Your place is kept as you turn pages, and the bottom line says Page 3 of 12 and how far through the chapter you are. At the end of a chapter, one button takes you on to the next.",
            "Search is its own tab: two letters or more, quotes and capitals do not matter, every paragraph that holds the words, with the words marked. A tap opens the page with that paragraph lit in yellow for a moment.",
            "The 1939 text is the same as before, word for word.",
        ]),
        ("Everything else is carried over", [
            "Notes — filters All, Sponsor, Sponsee, Meeting, Steps and Reflections, each with its count of what is still waiting. Mark as talked about, copy the list before a call.",
            "The Twelve Steps with their explanations, passages from the book, questions and the work each step asks for. The Twelve Traditions, named by topic, with the 1939 sentence each grew from and the log of where they held.",
            "I have a craving — the clock, Breathe with soft tones, meet it head on, think it through, the shower, your own list, people to ring, the prayers, the ones before this, and the three days offered after a drink.",
            "Starting again, a meeting, before we talk (sponsor and sponsee), say something to someone, the 24-hour clock, the day count, your rules and your own list of what helps.",
            "Nothing scolds, nothing congratulates, and the app still sends nothing by itself.",
        ]),
        ("Looking after your data", [
            "Every change is merged row by row, so your iPhone and iPad never overwrite each other. Two devices writing at the same moment are joined, not lost.",
            "Something you remove is removed on every device, and the removal is remembered for 60 days so it reaches them all. Undo puts it back exactly.",
            "A safety copy is made each day you change something. The last 30 are kept, and each one is read back before it counts. Settings shows them; putting one back adds what it holds and removes nothing written since.",
            "A file the app cannot read is never written over. It is set aside first.",
            "Settings says where your data is kept, whether iCloud is up to date, and has a Sync now button.",
        ]),
        ("Help inside the app", [
            "Settings now has How it works, a one-minute guide to every part with a section called Signs in this app, and What’s new (this list).",
            "The version number is shown in Settings, under About.",
        ]),
    ]

    private static let web: [Version] = [
        Version("2.43", "The top back where it was", ["The titles and back buttons at the top of every screen are back in their old place. Version 2.42 had moved them lower, and you preferred it the way it was."]),
        Version("2.42", "Out of the blur at the top", ["Titles and back buttons were moved a little lower on the phone, clear of the blur under the clock. Undone in 2.43."]),
        Version("2.41", "Looked at on every screen", ["The app is now checked by being looked at as well as used: every screen at three sizes, empty and full, in all three themes.", "It complains if cards touch, anything runs off the edge, text is cut off silently, tap targets overlap or are too small. It found four faults, all fixed — among them two wrong colours in the dark on Say something and Before we talk."]),
        Version("2.40", "The space that was missing", ["Where you stopped and today’s passage were touching on the home screen. They now have the same space as every other pair of cards."]),
        Version("2.39", "The sideways line, only when it is true", ["Reading an inventory back scrolls sideways when the columns do not fit. The line that says so now checks the screen it is on, so turning the phone on its side no longer leaves it saying so wrongly."]),
        Version("2.38", "The front page, in the order you use it", ["The home screen opens with where you stopped, then today’s passage, then the reasons you might have come.", "The day count left the front page and lives in Settings, under Counting the days, next to the date it is worked out from. Nothing about the counting changed."]),
        Version("2.37", "Keeping the work", ["The web app now asks the browser to keep its data rather than treat it as disposable, and Backup and restore says whether it agreed. Adding the app to the Home Screen makes a yes far likelier.", "Neither replaces making a backup file."]),
        Version("2.36", "The book’s own paper", ["In every theme the book page is now a warm paper against the cooler rooms around it, as Dark always had. The three read the same way."]),
        Version("2.35", "Where a Tradition starts", ["Each Tradition page now opens with the 1939 sentence it was later built on, instead of a box explaining what the book does not have.", "Example: the Foreword’s “no fees nor dues whatsoever” over Tradition 7."]),
        Version("2.34", "Two kinds of day", ["Light and Morning became two distinct looks: Morning warm and lit from one side, Light cool, nearly white and even."]),
        Version("2.33", "Controls that know it is dark", ["The checkbox, date field, dropdowns and scrollbars are drawn dark in Dark. Keep screen awake had been a solid white square."]),
        Version("2.32", "Settings, in one screen", ["Settings was twelve sections all open. It became an index of eleven rows, in the order you reach for them, and you open the one you want."]),
        Version("2.31", "Rooms, not pages", ["Every screen stands on a wash of its own colour, with white cards on top, so nothing you read sits on a tint. The colours became brighter, and the top bar joins in."]),
        Version("2.30", "The one exception in Sepia", ["On the craving screen the five rows keep their five colours in every theme. The colour is there so five rows need not be read one at a time at the worst moment."]),
        Version("2.29", "Colours you can actually read", ["A person’s colour used as small text (the Sponsee pill, headings, the note under a paragraph) was too faint in the dark. People now have their own readable shade, and several other fixes came from checking properly."]),
        Version("2.28", "Every screen, finished", ["Saying something wears whoever it goes to: Karl violet, Tom green, Anna crimson. Your spouse has her own colour, and every sent message is edged in who it went to.", "On Starting again, a finished day shows the words “all done”."]),
        Version("2.27", "Two edges that were never there", ["Talking to your sponsor is violet, to your sponsee green, with a band of it under the title.", "A meeting you spoke at is marked more heavily, and Shared is a filled badge. Turning up is what counts."]),
        Version("2.26", "The page, the contents and the search", ["A note kept for somebody wears their colour down the edge of the paragraph on the page, and in the contents and search.", "The colour is on your marks in the margin, never on the 1939 text."]),
        Version("2.25", "One colour per person", ["A note’s colour says who it is for: violet for your sponsor, green for your sponsee, the same as the home tiles. The filter lights in the same colour. A note for nobody takes no edge."]),
        Version("2.24", "Colour where it earns its place", ["Headings are ink again; colour belongs in chips and counts.", "The craving screen gives each way out its own colour: Breathe, meet it head on, think it through, the shower, your own list."]),
        Version("2.23", "Morning", ["A new default look: warm white, first light behind the home screen, and colour wherever the book is not. Every tab has its own colour: Home orange, Read blue, Steps and Traditions violet, Notes green."]),
        Version("2.22", "Start here", ["How this works opens with Start here: why the app exists, that nothing you write leaves the phone, how the rest is arranged, and an ordinary week in six lines."]),
        Version("2.21", "The Twelve Traditions", ["The Steps tab carries both twelves, with a switch that remembers which you were working.", "The Traditions’ own wording is not here, deliberately: it belongs to A.A. World Services. Each is named by topic and grounded in the 1939 book."]),
        Version("2.20", "When it is bad", ["I have a craving became a row of its own at the top of the home screen. The screen it opens leads with what to do; the book sits below.", "Breathe — four in, hold four, six out — with a ring to follow."]),
        Version("2.19", "Saying something to them", ["A place to say a thing to your sponsor, your sponsee or the person you live with. One big box, meant to be spoken into with the keyboard’s own microphone, and you can change the words before anyone sees them.", "It is on the front page and on the craving screen beside the numbers to ring."]),
        Version("2.18", "The craving log and the three days", ["A craving saved as ending in a drink offers the page for the three days after, once, and it takes a no. A quiet row on the craving screen keeps it within reach."]),
        Version("2.17", "Starting again", ["If abstinence breaks, a page for the three days after it. Nothing on it scolds. Each day has things to tick and somewhere to write, and day one leads with the doctor.", "The book on the same page."]),
        Version("2.16", "Copying the meetings out", ["Copy these out at the foot of the meeting page: where you have been, as plain text. The last thirty days or all, what was worth keeping, and what is still waiting to be brought up.", "The two copy sheets became one shape — tick what goes, read it first."]),
        Version("2.15", "Taking the page to the meeting", ["Copy this page out on either conversation page turns the day into plain text for before or after the call. You see it all first, and the notes can be left out.", "Unanswered questions are counted and said at the end. The app sends nothing itself."]),
        Version("2.14", "Before we talk", ["I’m meeting my sponsor and I’m meeting my sponsee open a page a day for that conversation. Each has its own questions — one about you, one about them — with Don’t know allowed on the sponsee’s side."]),
        Version("2.13", "Days running counts showing up", ["Days running counts days you opened the app, not days you wrote a step ten entry. A lower bar, on purpose.", "Days you already had something dated were counted in. Tapping the tile shows your longest run."]),
        Version("2.12", "A passing look stops counting", ["Fixed: reading today’s passage moved Continue reading to it. Going to a single passage no longer touches your place, and the reader says Not keeping your place while you are there."]),
        Version("2.11", "A little emphasis in the rules", ["Rules take light formatting: two stars for bold, one star or an underscore for italics. Everything else stays as typed."]),
        Version("2.10", "Reading without keeping your place", ["Behind the three dots on Continue reading: read without keeping your place. Nothing is written while it is on, and the reader says so at the top, where one tap puts it back."]),
        Version("2.9", "Two lists of rules, in Settings", ["Rules are two lists, with my sponsor and with my sponsee, and moved to Settings. What was already written stays on the sponsor list."]),
        Version("2.8", "The rules, and adjusting where you are", ["The rules you have agreed sit on the home screen under the day count, one to a line; an empty list removes the card.", "Continue reading can start a chapter again or forget your place."]),
        Version("2.7", "Whether you have been here, and who to ring", ["A line under the day count says how long since you read or wrote something. Opening the app does not count. Grey for a day or two, the accent after, red past a week. The day count itself is never coloured.", "Numbers for people to ring can be added."]),
        Version("2.6", "Counting the days", ["A day count on the home screen, set in Settings and counted inclusively: the day you set reads 1 day. Leave it empty and there is no counter at all, no nought."]),
        Version("2.5", "A 24-hour clock, and the version on the tab", ["No a.m. or p.m. anywhere: it all reads 18:35. The version number sits under the Settings tab."]),
        Version("2.4", "The version history folds away", ["The history is one line with the version you are running on the end of it. Everything inside opens one at a time."]),
        Version("2.3", "Meetings, and the last placeholder", ["I’m going to a meeting works: a note can wait for a meeting, and the list is ready to copy before you go.", "A record that you went: the day, which one, whether you spoke, and anything worth keeping."]),
        Version("2.2", "The craving screen", ["I have cravings has something behind it: a clock started and stopped with one tap each.", "The list leads with how many have passed and how long the longest ran. It can say you drank — a list that only records victories is not a record."]),
        Version("2.1", "A front page", ["The app opens on a home screen, not the contents. Today’s passage is the same all day and changes at midnight; ninety-four of them, each checked word for word against the 1939 text."]),
        Version("2.0", "The steps section, finished", ["All twelve steps with the work each asks for. The list no longer undercounts: answers, notes and work count together, each named in its own words, with the day you last worked it."]),
        Version("1.22", "All twelve have their work", ["Step twelve keeps who you have sat with and what came of it, dated from the first time. The count leads, and still in touch, not in touch or do not know."]),
        Version("1.21", "The defects step four named", ["Step six carries through what you wrote in step four, so you answer about your own defects. A defect written several times is asked about once, with how often it came up."]),
        Version("1.20", "A record of the telling", ["Step five keeps a record of each sitting, dated by the day it happened, with who and roughly what. A later sitting is a second one, not an edit; what you held back is folded away."]),
        Version("1.19", "Two lists, and things that move", ["Steps one and two keep two lists each. Anything can be moved across and keeps the date it was first written, so the page shows that your mind changed."]),
        Version("1.18", "A date on the decision", ["Steps three and seven show their passage with a link to read it in place, and record every date you took the step, newest first. The same day twice is refused."]),
        Version("1.17", "Keeping a daily practice", ["Steps ten and eleven have a fortnight strip, with days written on marked and the current run counted. Ten offers watchwords; eleven asks after three parts and saves a part-filled day."]),
        Version("1.16", "The amends list", ["Steps eight and nine are one list seen twice: names, harm and willingness, then what happened — planned, made, letter sent, withheld, or cannot be put right. Anyone named in step four is offered."]),
        Version("1.15", "All twelve written", ["Steps ten, eleven and twelve written. Continued, a daily reprieve that is not a cure. Prayer and meditation in three parts: morning, the pause, the evening review."]),
        Version("1.14", "One word of the text corrected", ["“Wé are going to know a new freedom” now reads We. The stray accent came from converting the EPUB. The word count still reconciles exactly: 106,067 of 106,067."]),
        Version("1.13", "Steps eight and nine", ["Passages on the list (six) and on amends (seven), including the except-when clause and whose consent, with the willingness line: ask until it comes, and leave the name on."]),
        Version("1.12", "Steps six and seven", ["The two shortest steps, written short on purpose with four passages each, because the 1939 text gives them 134 words between them. Step six points back at your own step four."]),
        Version("1.11", "The step four inventory", ["Step four’s three tables — resentments, fears, conduct — with the book’s columns. Fill in is one entry at a time, good for dictating; Read back lays them side by side, scrolling sideways."]),
        Version("1.10", "Steps four and five", ["Inventory (seven passages) and Told someone (seven passages), written together because the second is only as good as the first."]),
        Version("1.9", "Steps two and three", ["Came to believe (six passages) and Turned it over (five, including the prayer as the 1939 edition prints it).", "A navigation fix: opening a passage from a step and leaving it returns to the step."]),
        Version("1.8", "Answering the questions", ["Questions can be answered, and answering again keeps the first answer. The latest shows; earlier ones are kept, dated, open on request.", "A question that does not suit you can be put away, with its answers kept."]),
        Version("1.7", "Notes that fold", ["A long note folds to a few lines and opens on a tap; short ones are left alone. Your journal is now Notes on this step. Each note has its own Edit, and Mark as talked about works from the step."]),
        Version("1.6", "A journal on every step", ["Every step takes dated entries, never replaced. They are notes like any other: markable for your sponsor, searchable, in the same backup. New Steps filter on Notes; Reflections now means notes that did not come from a step."]),
        Version("1.5", "The twelve steps arrive", ["A fifth tab: all twelve steps, with the wording as the 1939 edition prints it. Step one is written up, with an explanation, links into the book and questions for a sponsor."]),
        Version("1.4", "Things to talk about", ["Write a note of your own with +. Mark any note for your sponsor or sponsee; the filters keep a count of what is waiting. Mark as talked about afterwards and the point stays, dated, at the bottom."]),
        Version("1.3", "Explaining itself", ["Settings gained How this works and a Version history. How this works says what you cannot see: your place is saved at four moments, notes find their passage by its words, and clearing site data erases everything."]),
        Version("1.2", "Hand-drawn icons", ["All eight icons were redrawn as line drawings that take the accent colour in every theme, with a small hop on the chosen tab (off if Reduce Motion is on)."]),
        Version("1.1", "The 1939 text", ["The complete first edition ships with the app: 43 sections, 1,453 paragraphs, 106,067 words, from the 2011 Dover republication. Dover’s own introduction and notes are excluded as still under copyright."]),
        Version("1.0", "First release", ["The reader, notes, bookmarks, search, backups and offline support. Four themes, serif or sans, adjustable size and spacing.", "Reading position tracked per paragraph, saved on opening, on leaving and on going to the background. Notes and bookmarks are anchored by a passage’s opening words."]),
    ]

    var body: some View {
        List {
            Section {
                Text("3.0 — 29 November 2026").font(.headline)
                Text("Big 12S on iPhone and iPad").font(.title3.weight(.semibold))
                Text("The web app (up to 2.43) is now a native app. What it did, it still does. Here is what is new, what changed and what was kept.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            .accessibilityIdentifier("whatsnew-3.0")
            ForEach(Array(Self.current.enumerated()), id: \.offset) { _, part in
                Section(part.0) {
                    ForEach(part.1, id: \.self) { Text($0).font(.subheadline) }
                }
            }
            Section {
                Text("Everything below is the web app’s history, newest first.").font(.footnote).foregroundStyle(.secondary)
            } header: { Text("Before 3.0 — the web app") }
            ForEach(Self.web) { v in
                Section(v.heading) {
                    ForEach(v.lines, id: \.self) { Text($0).font(.subheadline) }
                }
                .accessibilityIdentifier("whatsnew-\(v.id)")
            }
        }
        .navigationTitle("What’s new")
    }
}

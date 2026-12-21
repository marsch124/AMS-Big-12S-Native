import SwiftUI
import UIKit

/// A picture of the real screen (day and night versions live in the asset catalog under this name).
/// Shows nothing when the picture is not there yet; a tap shows it bigger.
struct GuidePicture: View {
    let name: String
    @State private var big = false

    var body: some View {
        if UIImage(named: name) != nil {
            Image(name)
                .resizable().scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .frame(maxHeight: 360)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .onTapGesture { big = true }
                .accessibilityLabel("Picture of the screen. Tap to see it bigger.")
                .accessibilityIdentifier("picture-\(name)")
                .fullScreenCover(isPresented: $big) { BigPicture(name: name) }
        }
    }
}

private struct BigPicture: View {
    let name: String
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color(.systemBackground).ignoresSafeArea()
            Image(name).resizable().scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .onTapGesture { dismiss() }
            Button("Close") { dismiss() }
                .buttonStyle(.borderedProminent).padding(16)
                .accessibilityIdentifier("picture-close")
        }
    }
}

/// How it works — read in a minute. Each part: a picture and a few lines of one sentence each.
struct GuideScreen: View {
    private struct Part: Identifiable {
        let id: String
        let title: String
        let color: Color
        let lines: [String]
    }

    private static let parts: [Part] = [
        Part(id: "today", title: "Today", color: Theme.today, lines: [
            "Tap I have a craving at the top whenever it is bad; it is always the first thing here.",
            "Press and hold the app icon on your Home Screen to reach I have a craving without opening the app first.",
            "Under it are where you stopped reading, today’s passage (the same all day), and a gold card, Three good things today.",
            "Below are six tiles for why you came; on a wide iPad they sit three in a row.",
            "A tile with a person on it shows the name you gave them in Settings.",
            "The gear at the top right opens Settings.",
        ]),
        Part(id: "craving", title: "Craving", color: Theme.craving, lines: [
            "Tap I am having one now to start a clock, and It has passed to stop it.",
            "While one is open, the Lock Screen shows A craving · so far, and 20 minutes after it started a reminder asks how it ended.",
            "Do this now has Breathe (four in, hold four, six out, with soft tones and soft taps you can switch off with Sound and Taps on), plus three things to think or do, and your own list.",
            "Or reach somebody: ring, FaceTime, say something to them, or write down what is going on for your sponsor.",
            "At the bottom are the ones before this, the chart When they come (from three cravings on), and if one ended in a drink, the three days are offered once.",
            "You can also open it from Control Center, from the Lock Screen button, or by telling Siri “I have a craving in Big 12S”.",
        ]),
        Part(id: "reader", title: "Reading", color: Theme.read, lines: [
            "Swipe to turn the pages of the 1939 book; the Read tab lists the chapters and your bookmarks.",
            "Select words, then choose Highlight (five colours), Add note, Bookmark or Share as picture.",
            "A small orange mark in the margin means that paragraph has a note; tap it to open it. A highlighted passage can be tapped to change its colour or remove it.",
            "The text-size button sets size, spacing, typeface and Page colour (Follow day and night, Paper or Night); the slider at the bottom jumps within the chapter.",
            "Read aloud reads the chapter; Back to where you came from takes you back to your step, note or tab.",
            "The Read tab lists Bookmarks, Highlights and the chapters; a personal story you ticked as read shows a blue tick.",
            "On an iPad sideways you get two pages side by side, and a button, Columns, adds the contents on the left and this chapter’s notes and highlights on the right.",
            "The Search tab finds words in the book and in your notes together.",
        ]),
        Part(id: "notes", title: "Notes", color: Theme.notes, lines: [
            "Every note you wrote on a page, a step or a Tradition is here, with + for one of your own.",
            "Mark a note for your sponsor, your sponsee, your spouse or a meeting, and it waits on that list until you tick it as talked about.",
            "Swipe a note right for Talked about, left to Delete it.",
            "The filters across the top show how many are still waiting.",
            "Arrange — drag to put them in order lets you press the three lines and drag a note up or down; the top one comes first.",
            "Copy this list puts the waiting ones into a message, in that order.",
            "On an iPad, Notes has three columns: filters, list and the note.",
        ]),
        Part(id: "steps", title: "Steps", color: Theme.steps, lines: [
            "Each of the twelve steps has its wording, a plain explanation, passages in the book and questions to take to your sponsor.",
            "Every step also has its own work, such as the inventory for step four, the amends list for steps eight and nine, and the daily practice for ten and eleven.",
            "Step four can be printed or saved as a PDF; step ten has an evening reminder; step eleven has a morning card and an evening card, each with its own reminder.",
            "A question you answered more than once shows a clock chip, n earlier, which opens your answers over time.",
            "The list under each step says how much you have written, and when you last worked on it.",
            "Copy this step out lets you choose what goes, and shows it to you before it leaves.",
        ]),
        Part(id: "traditions", title: "Traditions", color: Theme.traditions, lines: [
            "Switch to Traditions at the top of the Steps tab.",
            "Each is named by its topic and starts from the 1939 sentence it grew from; its own wording is not printed here.",
            "Write down where a Tradition held, or did not, because both are worth keeping.",
        ]),
        Part(id: "meeting", title: "Meetings", color: Theme.meeting, lines: [
            "Your groups keeps the groups you go to every week, with a reminder, Directions and Add to Calendar; the meeting page says which is next.",
            "Service keeps what you have taken on, such as Chair or Coffee, in Now, Still to start and Earlier.",
            "Before you go, To bring up lists what you have marked for a meeting.",
            "Were you there? records the day, where, whether you shared, and anything worth keeping.",
            "Copy these out turns where you have been into plain text.",
        ]),
        Part(id: "checkin", title: "Before we talk", color: Theme.sponsor, lines: [
            "I’m meeting my sponsor, my sponsee or my spouse opens a page for that day, in that person’s colour.",
            "Each has its own questions, and your answers are saved as you go.",
            "To bring up lists what is waiting for them, and Copy this page out makes it text for before or after the call.",
        ]),
        Part(id: "message", title: "Saying something", color: Theme.message, lines: [
            "Choose who it is for, then write it, or speak it with your keyboard’s microphone.",
            "The app sends nothing itself: you send it by text, by sharing, or by copying it.",
            "What you have sent is kept below, edged in that person’s colour.",
        ]),
        Part(id: "bounce", title: "Starting again", color: Theme.craving, lines: [
            "If you have drunk, tap It happened to begin the three days after.",
            "Each day has things to tick and a place to write, and day one starts with the doctor.",
            "Nothing here scolds, and when the three days are done you close them and what you wrote is kept.",
        ]),
        Part(id: "reminders", title: "Reminders", color: Theme.settings, lines: [
            "Settings › Reminders has today’s passage, Step 10 — evening review, and Step 11 — morning and evening, each with a switch and a time.",
            "Other reminders come by themselves: 20 minutes after a craving starts, and before a regular group.",
            "A reminder is kept on the device you set it on, and a tap on it opens the right page.",
        ]),
        Part(id: "settings", title: "Settings & your data", color: Theme.settings, lines: [
            "Put in your people’s names and numbers (From Contacts fills them in), your first day, your rules and your own list of what helps.",
            "Reminders sets the time for today’s passage and for steps ten and eleven, on this device only.",
            "Each device shows when it last wrote, so you can see that your iPhone and iPad are in step.",
            "If you use my Walk Through app, its Board shows how many of your three good things are written today, and today’s passage.",
            "Once a month a readable PDF of what you wrote is saved in BU; Make the readable PDF now makes one at any time.",
            "Show the welcome again brings back the three welcome screens.",
            "On an iPad with a keyboard, ⇧⌘? shows every key in one window: two columns when there is room, one column under each other when there is not.",
            "Your data lives in a folder you choose in iCloud Drive, shared between your iPhone and iPad.",
            "You choose the folder once on each device, in Settings under Where your data lives.",
            "Bring in a backup from the web app, or Create backup to keep a file of your own.",
            "Backups and the daily safety copies go in the BU folder inside your folder.",
            "A safety copy is made each day; the last 30 are kept, and you can put one back.",
        ]),
    ]

    private struct Sign: Identifiable {
        let id = UUID()
        let mark: Mark
        let meaning: String
    }
    private enum Mark {
        case dot(Color), symbol(String, Color), text(String, Color), pill(String, Color), bar(Color)
    }

    private static let signs: [(String, [Sign])] = [
        ("Colours of the parts", [
            Sign(mark: .dot(Theme.today), meaning: "Indigo is Today."),
            Sign(mark: .dot(Theme.read), meaning: "Blue is reading."),
            Sign(mark: .dot(Theme.steps), meaning: "Purple is the Steps."),
            Sign(mark: .dot(Theme.traditions), meaning: "Brown is the Traditions."),
            Sign(mark: .dot(Theme.notes), meaning: "Orange is notes."),
            Sign(mark: .dot(Theme.meeting), meaning: "Green is meetings."),
            Sign(mark: .dot(Theme.craving), meaning: "Coral is craving and starting again. It is the one to find first."),
            Sign(mark: .dot(Theme.settings), meaning: "Grey is Settings, Search and writing something down."),
            Sign(mark: .dot(CravingRules.gratitudeColor), meaning: "Gold is Three good things."),
        ]),
        ("People", [
            Sign(mark: .dot(Theme.sponsor), meaning: "Purple is your sponsor, everywhere."),
            Sign(mark: .dot(Theme.sponsee), meaning: "Amber is your sponsee, everywhere."),
            Sign(mark: .dot(Theme.spouse), meaning: "Crimson is your spouse, everywhere."),
            Sign(mark: .dot(Theme.message), meaning: "Pink is saying something to someone."),
            Sign(mark: .pill("Spouse", Theme.spouse), meaning: "Crimson on a note: it is kept for your spouse."),
            Sign(mark: .pill("Sponsor", Theme.sponsor), meaning: "A tag on a note says who it is kept for. Sponsor, Sponsee or Meeting."),
            Sign(mark: .bar(Theme.sponsor), meaning: "A coloured edge on a note, or on a sent message, is that person’s colour."),
        ]),
        ("In the book", [
            Sign(mark: .symbol("note.text", .orange), meaning: "The orange note mark in the margin: this paragraph has notes. Tap it."),
            Sign(mark: .text("found", Color.yellow.opacity(0.45)), meaning: "Yellow behind a paragraph is the one you came to. It fades after a moment."),
            Sign(mark: .text("words", Color.yellow.opacity(0.45)), meaning: "Yellow behind words in Search is where they were found."),
            Sign(mark: .dot(.yellow), meaning: "A coloured highlight: yellow, green, blue, pink or purple. The colour is only yours; it means nothing else."),
            Sign(mark: .symbol("checkmark.circle.fill", Theme.read), meaning: "A blue tick beside a personal story: you have read it. Tap to take it back."),
            Sign(mark: .symbol("circle", .secondary), meaning: "An empty circle beside a story: not marked as read yet."),
            Sign(mark: .symbol("bookmark", .secondary), meaning: "An empty bookmark: this page is not marked."),
            Sign(mark: .symbol("bookmark.fill", .secondary), meaning: "A filled bookmark: this page is marked. Tap to remove it."),
            Sign(mark: .text("Page 3 of 12", .secondary), meaning: "Where you are in this chapter, with how far through it you are."),
        ]),
        ("On a note", [
            Sign(mark: .symbol("circle", Theme.sponsor), meaning: "An empty circle: not talked about yet."),
            Sign(mark: .symbol("checkmark.circle.fill", .secondary), meaning: "A tick: talked about. It turns grey and moves below the rest."),
            Sign(mark: .symbol("checkmark.circle", Theme.sponsor), meaning: "Swipe right: Talked about, in the person’s colour. On a note already ticked it says Back on the list, in grey."),
            Sign(mark: .symbol("trash", .red), meaning: "Swipe left: Delete, in red. Undo is at the bottom."),
            Sign(mark: .symbol("line.3.horizontal", .secondary), meaning: "In Arrange, the three lines at the right: press and drag to move the note."),
            Sign(mark: .text("passage gone", .orange), meaning: "Orange words under a note: the passage it pointed at is no longer in the text."),
        ]),
        ("Craving and the days after", [
            Sign(mark: .text("Going on now", Theme.craving), meaning: "A craving is open and the clock is running."),
            Sign(mark: .bar(Theme.craving), meaning: "A coral edge on a craving: it passed."),
            Sign(mark: .bar(.red), meaning: "A red edge on a craving: it ended in a drink. A record, not a verdict."),
            Sign(mark: .symbol("checkmark.circle.fill", Theme.craving), meaning: "On the three days, a filled tick is a thing you did."),
            Sign(mark: .symbol("circle", .secondary), meaning: "On the three days, an empty circle is not yet."),
            Sign(mark: .text("A craving · so far", Theme.craving), meaning: "The Lock Screen card while a craving is open, with a clock counting up."),
            Sign(mark: .symbol("clock", Theme.steps), meaning: "On a step question, n earlier: your earlier answers over time."),
            Sign(mark: .text("Shared", Theme.meeting), meaning: "A filled green Shared: you spoke at that meeting."),
        ]),
        ("Buttons and words", [
            Sign(mark: .text("›", .secondary), meaning: "Goes to another page."),
            Sign(mark: .text("+  –", .secondary), meaning: "Opens or closes in place."),
            Sign(mark: .pill("Chosen", Theme.read), meaning: "A filled chip is chosen. A pale one is not."),
            Sign(mark: .text("Undo", .yellow), meaning: "The dark bar at the bottom says what just happened. Undo takes it back."),
        ]),
    ]

    var body: some View {
        List {
            Section {
                Text("If things are bad right now, go back and tap I have a craving.")
                    .font(.body.weight(.semibold)).foregroundStyle(Theme.craving)
                Text("This is a one-minute guide. The pictures are the real screens; tap one to see it bigger.")
                    .font(.footnote).foregroundStyle(.secondary)
            } header: { Text("Start here") }
                .accessibilityIdentifier("guide-start")

            ForEach(Self.parts) { p in
                Section {
                    GuidePicture(name: "guide-\(p.id)")
                    ForEach(p.lines, id: \.self) { Text($0).font(.subheadline) }
                } header: {
                    Text(p.title).font(.headline).foregroundStyle(p.color).textCase(nil)
                }
                .accessibilityIdentifier("guide-\(p.id)")
            }

            Section {
                GuidePicture(name: "guide-signs")
            } header: { Text("Signs in this app").font(.headline).foregroundStyle(Theme.settings).textCase(nil) }
                footer: { Text("A mark or colour means one thing everywhere in this app.") }
                .accessibilityIdentifier("guide-signs")
            ForEach(Self.signs, id: \.0) { group in
                Section(group.0) {
                    ForEach(group.1) { s in
                        HStack(spacing: 12) {
                            markView(s.mark).frame(width: 78, alignment: .center)
                            Text(s.meaning).font(.subheadline)
                        }
                    }
                }
            }
        }
        .navigationTitle("How it works")
    }

    @ViewBuilder private func markView(_ m: Mark) -> some View {
        switch m {
        case .dot(let c): Circle().fill(c).frame(width: 18, height: 18)
        case .symbol(let n, let c): Image(systemName: n).font(.title3).foregroundStyle(c)
        case .text(let t, let c):
            Text(t).font(.caption.weight(.semibold)).foregroundStyle(c == Color.yellow.opacity(0.45) ? Color.primary : c)
                .padding(.horizontal, 4).background(c == Color.yellow.opacity(0.45) ? c : Color.clear)
                .lineLimit(1).minimumScaleFactor(0.7)
        case .pill(let t, let c):
            Text(t).font(.caption2.weight(.semibold)).padding(.horizontal, 8).padding(.vertical, 3)
                .foregroundStyle(c).background(c.opacity(0.14), in: Capsule())
        case .bar(let c): RoundedRectangle(cornerRadius: 2).fill(c).frame(width: 4, height: 24)
        }
    }
}

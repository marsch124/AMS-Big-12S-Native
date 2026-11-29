import SwiftUI

// LANE: people — the craving screen lives here; starting again (BounceViews), meetings (MeetingViews),
// before we talk (CheckinViews) and saying something (MessageViews) are in their own files.
// Spec: docs/spec/lane-people.md.

/// "Right now": the moves, the people, the prayers, the book, and the record of the ones before this.
struct CravingScreen: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var router: Router
    @Environment(\.openURL) private var openURL
    @State private var passage: JV? = Library.shared.cravingPassage()
    @State private var movesOpen: Set<String> = []
    @State private var prayersOpen: Set<String> = []
    @State private var breathing = false
    @State private var editing: Rec?
    @State private var offerFor: Rec?
    @State private var writing = false

    private let tint = Theme.craving
    private var cravings: [Rec] { store.rows(.cravings) }
    private var open: Rec? { People.openCraving(cravings) }
    private var plan: Rec? { People.cravingNeedingPlan(cravings: cravings, breaks: store.rows(.breaks)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            let sub = People.cravingStateLine(cravings)
            if !sub.isEmpty { Text(sub).font(.subheadline).foregroundStyle(.secondary).accessibilityIdentifier("craving-sub") }
            live
            if let wanted = plan {
                Button { router.open(.bounce); PeopleHandoff.cravingId = wanted.id } label: {
                    PeoplePanel { PeopleRow(symbol: "bolt", label: "The three days", note: "For the one on \(People.shortDate(wanted.s("startedAt")))", color: tint) }
                }
                .buttonStyle(.plain).accessibilityIdentifier("craving-offer")
            }
            PeopleHeading(text: "Do this now", color: tint)
            moves
            PeopleHeading(text: "Or reach somebody", color: tint)
            reach
            if !prayers.isEmpty {
                PeopleHeading(text: "Or say it out loud", color: tint)
                PeoplePanel { ForEach(prayers, id: \.label) { prayerRow($0) } }
            }
            PeopleHeading(text: "Or read a little", color: tint)
            passageCard
            if let ch = Library.shared.section("ch03"), !ch.paragraphs.isEmpty {
                Button { router.read("ch03", para: 0) } label: {
                    PeoplePanel { PeopleRow(symbol: "book", label: "More About Alcoholism", note: "The chapter on exactly this", color: tint) }
                }
                .buttonStyle(.plain).accessibilityIdentifier("craving-chapter")
            }
            PeopleHeading(text: "The ones before this", color: tint)
            Text(People.cravingSummaryLine(cravings)).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("craving-summary")
            history
            if CravingRules.showsChart(cravings) { CravingTimeChart(rows: cravings).padding(.top, 4) }
        }
        .peoplePage("Right now")
        .sheet(isPresented: $breathing) { CravingBreathSheet() }
        .sheet(item: $editing) { row in CravingEditSheet(row: row) { saved in
            passage = Library.shared.cravingPassage()
            if saved.s("outcome") == "drank", let w = People.cravingNeedingPlan(cravings: store.rows(.cravings), breaks: store.rows(.breaks)), w.id == saved.id { offerFor = w }
        } }
        .sheet(item: $offerFor) { c in CravingDrankSheet(craving: c) }
        .sheet(isPresented: $writing) { NoteEditor(note: nil, presetTag: "sponsor") }
    }

    // MARK: the live box and the start button

    @ViewBuilder private var live: some View {
        if let o = open {
            Card(edge: tint) {
                Text("Going since").font(.caption.weight(.semibold)).foregroundStyle(tint)
                Text(People.clock(o.s("startedAt"))).font(.title2.weight(.semibold))
                TimelineView(.periodic(from: .now, by: 30)) { ctx in
                    let m = max(0, Int((ctx.date.timeIntervalSince(ISO.parse(o.s("startedAt")) ?? ctx.date) / 60).rounded()))
                    Text("\(People.length(m)) so far").font(.subheadline).foregroundStyle(.secondary).accessibilityIdentifier("craving-elapsed")
                }
                HStack(spacing: 10) {
                    Button("It has passed") { pass(o) }.buttonStyle(MainButtonStyle(color: tint)).accessibilityIdentifier("craving-passed")
                    Button("Say how it ended") { editing = o }.buttonStyle(.bordered).tint(tint).accessibilityIdentifier("craving-how")
                }
            }
            .accessibilityIdentifier("craving-live")
        } else {
            Button("I am having one now") { start() }.buttonStyle(MainButtonStyle(color: tint)).accessibilityIdentifier("craving-start")
            Text("Writing it down starts a clock, and gives you one more of these to look back on.")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }

    private func start() {
        if People.openCraving(store.rows(.cravings)) == nil {
            store.save(.cravings, Rec(["id": .str(uid("crav")), "startedAt": .str(ISO.string()), "endedAt": .null, "outcome": .null, "what": .str("")]))
            CravingRules.scheduleReminder(start: Date())
        }
        passage = Library.shared.cravingPassage()
    }
    private func pass(_ o: Rec) {
        var r = o
        r.set("endedAt", ISO.string()); r.set("outcome", "passed")
        store.save(.cravings, r)
        CravingRules.cancelReminder()
        store.showToast("That is one more that passed.", action: "")
        passage = Library.shared.cravingPassage()
    }

    // MARK: the moves

    private struct Move: Identifiable { let id: String; let label: String; let note: String; let body: String; let symbol: String }
    private static let moves: [Move] = [
        Move(id: "breathe", label: "Breathe", note: "Four in, hold four, six out", body: "", symbol: "circle.circle"),
        Move(id: "headon", label: "Meet it head on", note: "Do not argue with it \u{2014} look straight at it",
             body: "Do not argue with it, and do not try to think about something else. That is a fight on its ground, and it wins there. Name it instead. This is a craving. It started, so it will stop. Every one before it did, and the list at the bottom of this screen is the proof of that rather than a promise about it.", symbol: "eye"),
        Move(id: "whatif", label: "Think it through \u{2014} what happens if", note: "Past the first one, to the morning after",
             body: "Play the whole thing forward. Not the first one \u{2014} the second, the fourth, the morning, the call you would have to make, the count back to day one. A craving only ever shows you the first one. Make yourself watch the rest of it.", symbol: "arrow.triangle.branch"),
        Move(id: "shower", label: "Get in the shower", note: "Cold if you can stand it",
             body: "Cold if you can stand it, warm if you cannot. It is not a trick. A body doing something else is a body that has stopped rehearsing, and ten minutes is usually enough for the worst of it to move.", symbol: "drop"),
        Move(id: "own", label: "Something else that works", note: "Yours, and changed in Settings", body: "", symbol: "star"),
    ]
    private var helps: [String] { store.list("helpsList").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty } }

    private var moves: some View {
        PeoplePanel {
            ForEach(Self.moves) { m in
                let isOpen = movesOpen.contains(m.id)
                let note = m.id == "own" && helps.isEmpty ? "Nothing written down yet \u{2014} add yours in Settings" : m.note
                Button {
                    if m.id == "breathe" { breathing = true }
                    else if isOpen { movesOpen.remove(m.id) } else { movesOpen.insert(m.id) }
                } label: {
                    PeopleRow(symbol: m.symbol, label: m.label, note: note, color: tint, trailing: m.id == "breathe" ? "\u{203A}" : (isOpen ? "\u{2013}" : "+"))
                }
                .buttonStyle(.plain).accessibilityIdentifier("move-\(m.id)")
                if isOpen && m.id != "breathe" {
                    VStack(alignment: .leading, spacing: 6) {
                        if m.id == "own" {
                            if helps.isEmpty {
                                Button("Add them in Settings") { router.open(.settings) }.buttonStyle(.bordered).tint(tint).accessibilityIdentifier("move-own-add")
                            } else {
                                ForEach(helps, id: \.self) { Text("\u{2022} ") + Text(PeopleRich.attributed($0)) }
                            }
                        } else { Text(m.body).font(.body) }
                    }
                    .padding(.horizontal, 14).padding(.bottom, 10).frame(maxWidth: .infinity, alignment: .leading)
                }
                Divider().padding(.leading, 50)
            }
        }
    }

    // MARK: reach somebody

    private var reach: some View {
        let called = People.roles.compactMap { r -> (String, String, String)? in
            let phone = store.text(r.role + "Phone").trimmingCharacters(in: .whitespacesAndNewlines)
            if phone.isEmpty { return nil }
            let name = store.text(r.role + "Name").trimmingCharacters(in: .whitespacesAndNewlines)
            return (name.isEmpty ? r.label.lowercased() : name, r.label + " \u{00B7} " + phone, People.dialDigits(phone))
        }
        return PeoplePanel {
            if called.isEmpty {
                Button { router.open(.settings) } label: {
                    PeopleRow(symbol: "phone", label: "Add a number to ring", note: "Sponsor, sponsee or spouse \u{2014} it stays on this device", color: tint)
                }.buttonStyle(.plain).accessibilityIdentifier("craving-ring-add")
                Divider().padding(.leading, 50)
            }
            ForEach(called, id: \.2) { c in
                HStack(spacing: 0) {
                    Button { if let u = URL(string: "tel:" + c.2) { openURL(u) } } label: {
                        PeopleRow(symbol: "phone", label: "Ring \(c.0)", note: c.1, color: tint, trailing: "")
                    }.buttonStyle(.plain).accessibilityIdentifier("craving-ring-\(c.2)")
                    Button { if let u = CravingRules.faceTimeURL(c.2) { openURL(u) } } label: {
                        Label("FaceTime", systemImage: "video").font(.subheadline.weight(.medium)).foregroundStyle(tint)
                            .padding(.horizontal, 10).frame(minWidth: 44, minHeight: 44)
                    }.buttonStyle(.plain).padding(.trailing, 6).accessibilityIdentifier("craving-facetime-\(c.2)")
                }
                Divider().padding(.leading, 50)
            }
            Button { router.open(.message(nil)) } label: {
                PeopleRow(symbol: "mic", label: "Say something to them", note: "Speak it into the phone when ringing is too much", color: tint)
            }.buttonStyle(.plain).accessibilityIdentifier("craving-message")
            Divider().padding(.leading, 50)
            Button { writing = true } label: {
                PeopleRow(symbol: "square.and.pencil", label: "Write down what is going on", note: "It goes on the list for your sponsor", color: tint)
            }.buttonStyle(.plain).accessibilityIdentifier("craving-write")
        }
    }

    // MARK: prayers (from the steps that carry them, never written out here)

    private struct Prayer { let label: String; let sectionTitle: String; let ref: BookRef; let index: Int; let text: String }
    private var prayers: [Prayer] {
        [("step03", "The third-step prayer"), ("step07", "The seventh-step prayer")].compactMap { id, label in
            let lib = Library.shared
            guard let ref = BookRef(lib.step(id)?["work"]?["prayerRef"]), let i = lib.resolve(ref), let s = lib.section(ref.sectionId) else { return nil }
            return Prayer(label: label, sectionTitle: s.title, ref: ref, index: i, text: s.paragraphs[i])
        }
    }
    @ViewBuilder private func prayerRow(_ p: Prayer) -> some View {
        let isOpen = prayersOpen.contains(p.label)
        Button { if isOpen { prayersOpen.remove(p.label) } else { prayersOpen.insert(p.label) } } label: {
            PeopleRow(symbol: "quote.opening", label: p.label, note: p.sectionTitle, color: tint, trailing: isOpen ? "\u{2013}" : "+")
        }.buttonStyle(.plain).accessibilityIdentifier("prayer-\(p.ref.sectionId)")
        if isOpen {
            VStack(alignment: .leading, spacing: 8) {
                Text(p.text).font(Theme.bookFont(size: 17, serif: true))
                Button("Read it in place") { router.read(p.ref.sectionId, para: p.index) }.buttonStyle(.bordered).tint(tint).accessibilityIdentifier("prayer-read")
            }
            .padding(.horizontal, 14).padding(.bottom, 10).frame(maxWidth: .infinity, alignment: .leading)
        }
        Divider().padding(.leading, 50)
    }

    // MARK: the passage

    @ViewBuilder private var passageCard: some View {
        if let p = passage {
            let ref = BookRef(p)
            let i = ref.flatMap { Library.shared.resolve($0) }
            let title = p["sectionTitle"]?.string ?? ""
            Button { if let ref, let i { router.read(ref.sectionId, para: i) } } label: {
                Card(edge: tint) {
                    Text("From the book").font(.caption.weight(.semibold)).foregroundStyle(tint)
                    Text(p["text"]?.string ?? "").font(Theme.bookFont(size: 17, serif: true)).foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(i == nil ? "\(title) \u{2014} not in the text now loaded" : "\(title) \u{00B7} tap to read it in place")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain).disabled(i == nil).accessibilityIdentifier("craving-passage")
        }
    }

    // MARK: the record (closed ones only, newest first, the last ten)

    @ViewBuilder private var history: some View {
        let closed = People.sortedCravings(cravings).filter { $0.sOpt("endedAt") != nil }
        ForEach(closed.prefix(10)) { r in
            let drank = r.s("outcome") == "drank"
            Button { editing = r } label: {
                Card(edge: drank ? .red : tint) {
                    HStack {
                        Text(People.shortDate(r.s("startedAt"))).font(.subheadline.weight(.semibold))
                        Text(People.clock(r.s("startedAt")) + (People.minutes(r).map { " \u{00B7} " + People.length($0) } ?? ""))
                            .font(.subheadline).foregroundStyle(.secondary)
                        Spacer()
                        Text(drank ? "Drank" : "Passed").font(.subheadline.weight(.semibold)).foregroundStyle(drank ? .red : tint)
                    }
                    if !r.s("what").isEmpty { Text(r.s("what")).font(.body).foregroundStyle(.primary) }
                }
            }
            .buttonStyle(.plain).accessibilityIdentifier("craving-row-\(r.id)")
        }
        if closed.count > 10 { Text("Showing the last 10 of \(closed.count).").font(.footnote).foregroundStyle(.secondary) }
    }
}

/// **bold**, *italics* and _italics_ in a typed list, and nothing else (typed text can never become anything more).
enum PeopleRich {
    static func attributed(_ s: String) -> AttributedString {
        (try? AttributedString(markdown: s, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(s)
    }
}

// MARK: - How did it end? / This one

struct CravingEditSheet: View {
    let row: Rec
    var saved: (Rec) -> Void
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var outcome = "passed"
    @State private var what = ""
    @State private var confirmDelete = false

    var body: some View {
        let closed = row.sOpt("endedAt") != nil
        NavigationStack {
            Form {
                Section {
                    Text("Started \(People.shortDate(row.s("startedAt"))), \(People.clock(row.s("startedAt")))"
                         + (closed ? " \u{00B7} ended \(People.clock(row.s("endedAt")))" : ""))
                        .font(.subheadline).foregroundStyle(.secondary)
                    HStack {
                        PeopleChip(label: "It passed", active: outcome == "passed", color: Theme.craving) { outcome = "passed" }.accessibilityIdentifier("outcome-passed")
                        PeopleChip(label: "I drank", active: outcome == "drank", color: Theme.craving) { outcome = "drank" }.accessibilityIdentifier("outcome-drank")
                    }
                }
                Section {
                    TextField("What was going on? A line is enough.", text: $what, axis: .vertical).lineLimit(3...8).accessibilityIdentifier("craving-what")
                }
                Section { Button("Delete", role: .destructive) { confirmDelete = true }.accessibilityIdentifier("craving-delete") }
            }
            .navigationTitle(closed ? "This one" : "How did it end?").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("sheet-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() }.accessibilityIdentifier("sheet-save") }
            }
            .alert("Delete this record? The list is worth more whole than tidy.", isPresented: $confirmDelete) {
                Button("Delete", role: .destructive) { store.remove(.cravings, row.id); if People.openCraving(store.rows(.cravings)) == nil { CravingRules.cancelReminder() }; dismiss() }
                Button("Cancel", role: .cancel) {}
            }
            .onAppear { outcome = row.s("outcome") == "drank" ? "drank" : "passed"; what = row.s("what") }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        var r = row
        if r.sOpt("endedAt") == nil { r.set("endedAt", ISO.string()) }
        r.set("outcome", outcome)
        r.set("what", what.trimmingCharacters(in: .whitespacesAndNewlines))
        store.save(.cravings, r)
        if People.openCraving(store.rows(.cravings)) == nil { CravingRules.cancelReminder() }
        let out = r
        dismiss()
        saved(out)
    }
}

/// Shown once, when an entry is saved as having ended in a drink. An offer, not a verdict; it takes a no.
struct CravingDrankSheet: View {
    let craving: Rec
    @EnvironmentObject var store: Store
    @EnvironmentObject var router: Router
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("The three days").font(.title3.weight(.semibold))
            Text("Written down at \(People.clock(craving.s("endedAt"))).").font(.subheadline).foregroundStyle(.secondary)
            Text("There is a page for the days after this one \u{2014} three days of small things to do, the book on the same screen, and somewhere to write. It keeps, if now is not the time.")
                .font(.body)
            Button("Open it") { PeopleHandoff.cravingId = craving.id; dismiss(); router.open(.bounce) }
                .buttonStyle(MainButtonStyle(color: Theme.craving)).accessibilityIdentifier("drank-open")
            Button("Not now") { dismiss() }.buttonStyle(.bordered).tint(Theme.craving).frame(maxWidth: .infinity).accessibilityIdentifier("drank-later")
            Spacer(minLength: 0)
        }
        .padding(20).presentationDetents([.medium])
    }
}

// MARK: - Breathe

struct CravingBreathSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scene
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var state = People.Breath()
    @State private var running = false
    @State private var started = false
    @State private var stopped = false
    @State private var ticker: Task<Void, Never>?
    @State private var taps = CravingRules.tapsOn

    private var big: Bool { running && state.id != "out" }

    var body: some View {
        VStack(spacing: 14) {
            Text("Breathe").font(.title3.weight(.semibold))
            ZStack {
                Circle().stroke(Theme.craving, lineWidth: 6)
                    .frame(width: 190, height: 190)
                    .background(Circle().fill(Theme.craving.opacity(0.12)))
                    .scaleEffect(reduceMotion ? 1 : (big ? 1 : 0.62))
                    .animation(running ? .easeInOut(duration: Double(state.seconds)) : .easeOut(duration: 0.4), value: big)
                VStack(spacing: 2) {
                    Text(running ? state.label : (stopped ? "Stopped" : "Ready")).font(.title2.weight(.semibold)).accessibilityIdentifier("breathe-phase")
                    if running { Text("\(state.left)").font(.system(size: 40, weight: .semibold, design: .rounded)).monospacedDigit().accessibilityIdentifier("breathe-count") }
                }
            }
            .frame(height: 210)
            Text(note).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center).accessibilityIdentifier("breathe-note")
            PeopleChip(label: store.flag("breathSound") ? "Sound on" : "Sound off", active: store.flag("breathSound"), color: Theme.craving) {
                store.set("breathSound", !store.flag("breathSound"))
                if store.flag("breathSound") { CravingTones.shared.wake(); if running { CravingTones.shared.play(state.id) } }
            }
            .accessibilityIdentifier("breathe-sound")
            PeopleChip(label: taps ? "Taps on" : "Taps off", active: taps, color: Theme.craving) {
                taps.toggle(); CravingRules.setTaps(taps)
                if taps && running { CravingRules.tap(state.id) }
            }
            .accessibilityIdentifier("breathe-taps")
            HStack(spacing: 10) {
                Button(running ? "Stop" : "Start") { running ? stop() : start() }
                    .buttonStyle(MainButtonStyle(color: Theme.craving)).accessibilityIdentifier("breathe-start")
                Button("Close") { dismiss() }.buttonStyle(.bordered).tint(Theme.craving).accessibilityIdentifier("breathe-close")
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .presentationDetents([.large])
        .onDisappear { halt() }
        .onChange(of: scene) { _, p in if p != .active { stop() } }
    }

    private var note: String {
        if running { return state.note }
        if stopped { return state.stoppedNote }
        return "In for four, hold for four, out for six. Follow the ring."
    }

    private func start() {
        halt()
        CravingTones.shared.wake()                      // the tap is the gesture that wakes the sound
        state = People.Breath(); running = true; stopped = false; started = true
        CravingTones.shared.play(state.id); CravingRules.tap(state.id)
        // One sleep at a time, never a stack of timers.
        ticker = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { break }
                if state.tick() { CravingTones.shared.play(state.id); CravingRules.tap(state.id) }
            }
        }
    }
    private func stop() { guard running else { return }; ticker?.cancel(); ticker = nil; running = false; stopped = true }
    private func halt() { ticker?.cancel(); ticker = nil; running = false }
}

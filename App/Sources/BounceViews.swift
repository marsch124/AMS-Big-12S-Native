import SwiftUI

/// "Starting again": the three days after abstinence breaks. Nothing here scolds.
struct BounceScreen: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var router: Router
    @State private var starting = false
    @State private var fromCraving: Rec?
    @State private var copying: Rec?
    @State private var confirmClose = false

    private let tint = Theme.craving
    private var open: Rec? { People.openBreak(store.rows(.breaks)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let row = open { openBody(row) } else { noneBody }
            PeopleHeading(text: "Before this", color: tint)
            let past = store.rows(.breaks).filter { $0.sOpt("closedAt") != nil }.sorted { $0.s("on") > $1.s("on") }
            if past.isEmpty {
                Text("Nothing written down. Long may it stay that way.").font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("bounce-history-empty")
            }
            ForEach(past.prefix(10)) { r in
                Button { copying = r } label: {
                    Card(edge: tint) {
                        HStack {
                            Text(Day.short(r.s("on"))).font(.subheadline.weight(.semibold))
                            Spacer()
                            Text(People.agoText(People.daysSinceDay(r.s("on")))).font(.subheadline).foregroundStyle(.secondary)
                        }
                        if !r.s("what").isEmpty { Text(r.s("what")).font(.body).foregroundStyle(.primary) }
                    }
                }.buttonStyle(.plain).accessibilityIdentifier("bounce-past-\(r.id)")
            }
        }
        .peoplePage("Starting again")
        .toolbar { ToolbarItem(placement: .principal) { VStack(spacing: 0) {
            Text("Starting again").font(.headline)
            if let row = open { Text(People.bounceSub(row)).font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("bounce-sub") }
        } } }
        .sheet(isPresented: $starting) { BounceStartSheet(craving: fromCraving) }
        .sheet(item: $copying) { r in
            let from = store.rows(.cravings).first { $0.id == r.s("cravingId") }
            var opts = [PeopleCopyOption(id: "what", label: "What happened", on: true)]
            if let f = from, !f.s("what").isEmpty { opts.append(PeopleCopyOption(id: "craving", label: "What led to it", on: true)) }
            opts.append(PeopleCopyOption(id: "notes", label: "What you wrote on each day", on: true))
            return PeopleCopySheet(title: "Starting again \u{00B7} \(Day.short(r.s("on")))", options: opts, compose: { o in
                People.breakAsText(r, craving: from, what: o["what"] ?? true, led: o["craving"] ?? true, notes: o["notes"] ?? true)
            }, color: tint)
        }
        .onAppear {
            // Arrived from the craving screen's offer: open the sheet with that day carried over.
            if let id = PeopleHandoff.cravingId {
                PeopleHandoff.cravingId = nil
                fromCraving = store.rows(.cravings).first { $0.id == id }
                if open == nil { starting = true }
            }
        }
    }

    private var noneBody: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("If it has happened, it has happened. What is left is the next three days, and there is a way through them that is better than working it out on your own at four in the morning.")
                .font(.body)
            Button("It happened") { fromCraving = nil; starting = true }.buttonStyle(MainButtonStyle(color: tint)).accessibilityIdentifier("bounce-start")
            Text("Nothing is announced and nothing is sent. It starts three days of plain instructions with somewhere to write, and asks whether to count your days again from today.")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private func openBody(_ row: Rec) -> some View {
        let day = People.breakDay(on: row.s("on"))
        if let from = store.rows(.cravings).first(where: { $0.id == row.s("cravingId") }) {
            Button { router.open(.craving) } label: {
                PeoplePanel { PeopleRow(symbol: "clock", label: "From the craving you wrote down",
                                        note: People.shortDate(from.s("startedAt")) + ", " + People.clock(from.s("startedAt")) + (from.s("what").isEmpty ? "" : " \u{00B7} " + from.s("what")), color: tint) }
            }.buttonStyle(.plain).accessibilityIdentifier("bounce-from")
        }
        Text("What happened?").font(.subheadline.weight(.semibold)).foregroundStyle(tint)
        BounceWhatField(row: row, tint: tint)
        ForEach(People.bouncePlan, id: \.day) { plan in dayPanel(row, plan, current: day) }
        PeopleHeading(text: "From the book", color: tint)
        PeoplePanel {
            ForEach(People.bounceReading, id: \.sectionId) { e in
                if let s = Library.shared.section(e.sectionId), !s.paragraphs.isEmpty {
                    Button { router.read(e.sectionId, para: 0) } label: { PeopleRow(symbol: "book", label: s.title, note: e.why, color: tint) }
                        .buttonStyle(.plain).accessibilityIdentifier("bounce-read-\(e.sectionId)")
                    Divider().padding(.leading, 50)
                }
            }
        }
        HStack(spacing: 10) {
            Button("Copy this out") { copying = open }.buttonStyle(.bordered).tint(tint).accessibilityIdentifier("bounce-copy")
            Button("The three days are done") { confirmClose = true }.buttonStyle(.bordered).tint(tint).accessibilityIdentifier("bounce-close")
        }
        .alert("Close these three days? What you wrote is kept.", isPresented: $confirmClose) {
            Button("Close") {
                if var r = open { r.set("closedAt", ISO.string()); store.save(.breaks, r); store.showToast("Closed. What you wrote is kept.", action: "") }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func dayPanel(_ row: Rec, _ plan: People.PlanDay, current: Int) -> some View {
        let complete = People.dayComplete(row, plan)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text("Day \(plan.day)").font(.headline).foregroundStyle(tint)
                Text(plan.title).font(.subheadline).foregroundStyle(.secondary)
                if complete { Text("\u{00B7} all done").font(.subheadline).foregroundStyle(.secondary) }
                Spacer()
                if plan.day == current { Text("Now").font(.caption.weight(.semibold)).foregroundStyle(tint) }
            }
            ForEach(plan.tasks, id: \.id) { t in
                let done = People.isDone(row, day: plan.day, task: t.id)
                Button { store.save(.breaks, People.toggled(row, day: plan.day, task: t.id)) } label: {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: done ? "checkmark.circle.fill" : "circle").foregroundStyle(done ? tint : .secondary)
                        Text(t.text).font(.body).foregroundStyle(done ? .secondary : .primary).multilineTextAlignment(.leading)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.buttonStyle(.plain).accessibilityIdentifier("bounce-task-\(plan.day)-\(t.id)")
            }
            BounceNoteField(row: row, day: plan.day, tint: tint)
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
        .opacity(plan.day < current ? 0.85 : 1)
    }
}

/// One day's own note, saved when you leave the field.
struct BounceNoteField: View {
    let row: Rec
    let day: Int
    let tint: Color
    @EnvironmentObject var store: Store
    @State private var text = ""
    @FocusState private var focus: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Day \(day) \u{2014} anything worth writing down").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            TextField("", text: $text, axis: .vertical).lineLimit(2...6).focused($focus)
                .padding(8).background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
                .accessibilityIdentifier("bounce-note-\(day)")
        }
        .onAppear { text = People.dayNote(row, day: day) }
        .onChange(of: focus) { _, f in
            if !f, let fresh = People.openBreak(store.rows(.breaks)) { store.save(.breaks, People.withNote(fresh, day: day, note: text)) }
        }
    }
}

/// "It happened": the date (carried over from a craving when it came from one) and whether to count the days again.
struct BounceStartSheet: View {
    let craving: Rec?
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date()
    @State private var reset = true

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Nothing here is announced or sent. It is written down so that the next three days have a shape.").font(.subheadline)
                    if let c = craving {
                        Text("Taken from the craving you wrote down at \(People.clock(c.s("startedAt"))). Change it if that is not the day.")
                            .font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("bounce-sheet-from")
                    }
                    DatePicker("When", selection: $date, in: ...Date(), displayedComponents: .date).accessibilityIdentifier("bounce-sheet-on")
                }
                Section {
                    PeopleChip(label: "Count my days again from then", active: reset, color: Theme.craving) { reset.toggle() }.accessibilityIdentifier("bounce-sheet-reset")
                    Text("Leave that off and the day count stays as it is \u{2014} it is your count, not the app\u{2019}s.").font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("It happened").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("sheet-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Start the three days") { save() }.accessibilityIdentifier("sheet-save") }
            }
            .onAppear { if let c = craving, let d = ISO.parse(c.s("startedAt")) { date = d } }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        let on = Day.iso(date)
        if People.openBreak(store.rows(.breaks)) == nil {
            var r = Rec(["id": .str(uid("brk")), "on": .str(on), "what": .str(""), "days": .obj([:]), "closedAt": .null])
            r["cravingId"] = craving.map { .str($0.id) } ?? .null
            store.save(.breaks, r)
        }
        // Never reset the day counter silently: only when the chip is on.
        if reset { store.set("soberSince", on) }
        dismiss()
    }
}

/// What happened, in the writer's own words; saved when you leave the field.
struct BounceWhatField: View {
    let row: Rec
    let tint: Color
    @EnvironmentObject var store: Store
    @State private var text = ""
    @FocusState private var focus: Bool
    var body: some View {
        TextField("Plainly. Not why you are a failure \u{2014} what happened.", text: $text, axis: .vertical)
            .lineLimit(3...8).focused($focus)
            .padding(10).background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))
            .accessibilityIdentifier("bounce-what")
            .onAppear { text = row.s("what") }
            .onChange(of: focus) { _, f in
                if !f, var fresh = People.openBreak(store.rows(.breaks)) {
                    fresh.set("what", text.trimmingCharacters(in: .whitespacesAndNewlines)); store.save(.breaks, fresh)
                }
            }
    }
}

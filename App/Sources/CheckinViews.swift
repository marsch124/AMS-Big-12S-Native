import SwiftUI

/// "Before we talk": one page a day for each person you talk to (sponsor, sponsee, spouse). It saves as you go;
/// there is no Save button, so a form filled in five minutes before a call cannot be lost by putting the phone down.
struct CheckinScreen: View {
    let who: String
    var day: String? = nil
    @EnvironmentObject var store: Store
    @State private var viewing = Day.iso()
    @State private var editingNote: Rec?
    @State private var writing = false
    @State private var copying = false

    private var tint: Color { Theme.person(who) }
    private var spec: People.CheckinSpec { People.checkinSpec(who) }
    private var today: Bool { viewing == Day.iso() }
    private var record: Rec? { People.checkin(store.rows(.checkins), who: who, on: viewing) }
    private var waiting: [Rec] { Notes.waiting(for: who) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Rectangle().fill(tint).frame(height: 3).clipShape(Capsule())
            PeopleHeading(text: spec.heading, color: tint)
            VStack(alignment: .leading, spacing: 12) {
                ForEach(spec.fields, id: \.id) { f in
                    if f.choices.isEmpty { CheckinTextField(label: f.label, value: People.value(record, f.id), rows: 2, tint: tint, id: "checkin-\(f.id)") { save(values: [f.id: $0]) }
                    } else { choice(f) }
                }
                CheckinTextField(label: People.checkinNotesLabel, value: record?.s("notes") ?? "", rows: 4, tint: tint, id: "checkin-notes") { save(notes: $0) }
            }
            .padding(12).background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
            .id(viewing)

            PeopleHeading(text: "To bring up", color: tint)
            ForEach(waiting) { n in NoteCard(note: n) { editingNote = n } }
            if waiting.isEmpty { Text(spec.empty).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("checkin-raise-empty") }
            HStack(spacing: 10) {
                Button("Write one down") { writing = true }.buttonStyle(.bordered).tint(tint).accessibilityIdentifier("checkin-write")
                if !waiting.isEmpty {
                    Button("Copy this list") { copyOut(Notes.talkList(waiting, tag: who), said: "List copied") }
                        .buttonStyle(.bordered).tint(tint).accessibilityIdentifier("checkin-copy")
                }
            }
            Button("Copy this page out") { copying = true }.buttonStyle(.bordered).tint(tint).frame(maxWidth: .infinity).accessibilityIdentifier("checkin-share")

            PeopleHeading(text: "Before today", color: tint)
            let past = store.rows(.checkins).filter { $0.s("who") == who && $0.s("on") != viewing && !People.checkinIsEmpty($0) }.sorted { $0.s("on") > $1.s("on") }
            if past.isEmpty { Text("Nothing written down yet. Today is the first.").font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("checkin-history-empty") }
            ForEach(past.prefix(10)) { r in
                Button { viewing = r.s("on") } label: {
                    Card(edge: tint) {
                        Text(Day.short(r.s("on"))).font(.subheadline.weight(.semibold))
                        Text(People.checkinGist(who, r)).font(.footnote).foregroundStyle(.secondary)
                        if !r.s("notes").isEmpty { Text(r.s("notes")).font(.body).foregroundStyle(.primary) }
                    }
                }.buttonStyle(.plain).accessibilityIdentifier("checkin-past-\(r.s("on"))")
            }
            if past.count > 10 { Text("Showing the last 10 of \(past.count).").font(.footnote).foregroundStyle(.secondary) }
        }
        .peoplePage(spec.title)
        .toolbar {
            ToolbarItem(placement: .principal) { VStack(spacing: 0) {
                Text(spec.title).font(.headline)
                Text(today ? "Today" : Day.short(viewing)).font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("checkin-sub")
            } }
            if !today { ToolbarItem(placement: .topBarTrailing) { Button("Today") { viewing = Day.iso() }.accessibilityLabel("Back to today").accessibilityIdentifier("checkin-today") } }
        }
        .tint(tint)
        .onAppear { if let day { viewing = day } }
        .sheet(item: $editingNote) { NoteEditor(note: $0) }
        .sheet(isPresented: $writing) { NoteEditor(note: nil, presetTag: who) }
        .sheet(isPresented: $copying) {
            let hasNotes = !(record?.s("notes") ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            return PeopleCopySheet(title: spec.title + " \u{00B7} " + (today ? "today" : Day.short(viewing)),
                options: hasNotes ? [PeopleCopyOption(id: "notes", label: People.checkinNotesLabel, on: true)] : [],
                compose: { People.checkinAsText(who, on: viewing, row: record, notes: $0["notes"] ?? true) },
                note: { _, text in People.checkinIsEmpty(record) ? "Nothing has been written for this day yet \u{2014} only the questions would go."
                                 : "About \(text.split(whereSeparator: \.isWhitespace).count) words." }, color: tint)
        }
    }

    private func save(values: [String: String] = [:], notes: String? = nil) {
        store.save(.checkins, People.merged(record, who: who, on: viewing, values: values, notes: notes))
    }

    private func choice(_ f: People.CheckinField) -> some View {
        let current = People.value(record, f.id)
        return VStack(alignment: .leading, spacing: 4) {
            Text(f.label).font(.subheadline.weight(.semibold)).foregroundStyle(tint)
            HStack {
                ForEach(f.choices, id: \.value) { c in
                    // Tapping the lit one clears it: an answer can be taken back without a third button.
                    PeopleChip(label: c.label, active: current == c.value, color: tint) { save(values: [f.id: current == c.value ? "" : c.value]) }
                        .accessibilityIdentifier("checkin-\(f.id)-\(c.value)")
                }
            }
        }
    }
}

/// One answer, saved when you leave the field.
struct CheckinTextField: View {
    let label: String
    let value: String
    let rows: Int
    let tint: Color
    let id: String
    let commit: (String) -> Void
    @State private var text = ""
    @FocusState private var focus: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.subheadline.weight(.semibold)).foregroundStyle(tint)
            TextField("", text: $text, axis: .vertical).lineLimit(rows...rows + 6).focused($focus)
                .padding(8).background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
                .accessibilityIdentifier(id)
        }
        .onAppear { text = value }
        .onChange(of: value) { _, v in if !focus { text = v } }
        .onChange(of: focus) { _, f in if !f, text != value { commit(text.trimmingCharacters(in: .whitespacesAndNewlines)) } }
    }
}

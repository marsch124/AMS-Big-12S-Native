import SwiftUI

/// "A meeting": what you wanted to say there, and the record that you went. The count is the point, and it is plain.
struct MeetingScreen: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var router: Router
    @State private var editingMeeting: Rec?
    @State private var addingMeeting = false
    @State private var editingNote: Rec?
    @State private var writing = false
    @State private var copying = false

    private let tint = Theme.meeting
    private var meetings: [Rec] { People.sortedMeetings(store.rows(.meetings)) }
    private var waiting: [Rec] { Notes.waiting(for: "meeting") }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            let sub = People.meetingStateLine(meetings)
            if !sub.isEmpty { Text(sub).font(.subheadline).foregroundStyle(.secondary).accessibilityIdentifier("meeting-sub") }
            PeopleHeading(text: "To bring up", color: tint)
            NotesWaitingList(tag: "meeting", waiting: waiting,
                             empty: Text("Nothing waiting. Mark any note ") + Text("for a meeting").bold() + Text(" and it turns up here."),
                             tint: tint, idPrefix: "meeting", edit: { editingNote = $0 }, write: { writing = true })
            PeopleHeading(text: "Your groups", color: tint)
            PeoplePanel {
                Button { router.open(.groups) } label: {
                    PeopleRow(symbol: "person.3", label: "Your groups", note: Groups.nextLine(store.rows(.groups)) ?? "Day, time and place of the ones you go to", color: tint)
                }.buttonStyle(.plain).accessibilityIdentifier("meeting-groups")
                Divider().padding(.leading, 50)
                Button { router.open(.service) } label: {
                    PeopleRow(symbol: "hands.sparkles", label: "Service", note: "Chair, coffee, keys \u{2014} what you have taken on, and when", color: tint)
                }.buttonStyle(.plain).accessibilityIdentifier("meeting-service")
            }
            PeopleHeading(text: "Were you there?", color: tint)
            Button("I was at one") { addingMeeting = true }.buttonStyle(MainButtonStyle(color: tint)).accessibilityIdentifier("meeting-add")
            PeopleHeading(text: "Where you have been", color: tint)
            Text(People.meetingSummaryLine(meetings)).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("meeting-summary")
            ForEach(meetings.prefix(12)) { r in
                Button { editingMeeting = r } label: {
                    Card(edge: tint) {
                        HStack(spacing: 8) {
                            Text(People.meetingDay(r.s("on"))).font(.subheadline.weight(.semibold))
                            if !r.s("where").isEmpty { Text(r.s("where")).font(.subheadline).foregroundStyle(.secondary) }
                            Spacer()
                            if r.b("shared") {
                                Text("Shared").font(.caption2.weight(.semibold)).padding(.horizontal, 7).padding(.vertical, 2)
                                    .foregroundStyle(.white).background(tint, in: Capsule())
                            }
                        }
                        if !r.s("what").isEmpty { Text(r.s("what")).font(.body).foregroundStyle(.primary) }
                    }
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(r.b("shared") ? tint : .clear, lineWidth: 1.5))
                }.buttonStyle(.plain).accessibilityIdentifier("meeting-row-\(r.id)")
            }
            if meetings.count > 12 { Text("Showing the last 12 of \(meetings.count).").font(.footnote).foregroundStyle(.secondary) }
            Button("Copy these out") { copying = true }.buttonStyle(.bordered).tint(tint).frame(maxWidth: .infinity).accessibilityIdentifier("meeting-share")
        }
        .peoplePage("A meeting")
        .sheet(isPresented: $addingMeeting) { MeetingEditSheet(row: nil) }
        .sheet(item: $editingMeeting) { MeetingEditSheet(row: $0) }
        .sheet(item: $editingNote) { NoteEditor(note: $0) }
        .sheet(isPresented: $writing) { NoteEditor(note: nil, presetTag: "meeting") }
        .sheet(isPresented: $copying) {
            let anyNotes = meetings.contains { !$0.s("what").isEmpty }
            var opts = [PeopleCopyOption(id: "recent", label: "Only the last thirty days", on: true)]
            if anyNotes { opts.append(PeopleCopyOption(id: "what", label: "What was worth keeping", on: true)) }
            if !waiting.isEmpty { opts.append(PeopleCopyOption(id: "raise", label: "What is still waiting to be brought up (\(waiting.count))", on: false)) }
            return PeopleCopySheet(title: "Where you have been", options: opts, compose: { o in
                People.meetingsAsText(meetings, waiting: waiting, recent: o["recent"] ?? true, what: o["what"] ?? true, raise: o["raise"] ?? false)
            }, note: { _, text in
                meetings.isEmpty ? "No meetings written down yet \u{2014} only the count would go, and it is nought."
                                 : "About \(text.split(whereSeparator: \.isWhitespace).count) words."
            }, color: tint)
        }
    }
}

struct MeetingEditSheet: View {
    let row: Rec?
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date()
    @State private var place = ""
    @State private var shared = false
    @State private var what = ""
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("When", selection: $date, in: ...Date(), displayedComponents: .date).accessibilityIdentifier("meeting-sheet-on")
                    TextField("Where it was, or what it is called", text: $place).accessibilityIdentifier("meeting-sheet-where")
                    let places = People.usualPlaces(store.rows(.meetings))
                    if !places.isEmpty {
                        PeopleFlow { ForEach(places, id: \.self) { p in PeopleChip(label: p, active: false, color: Theme.meeting) { place = p } } }
                    }
                    PeopleChip(label: "I shared", active: shared, color: Theme.meeting) { shared.toggle() }.accessibilityIdentifier("meeting-sheet-shared")
                }
                Section("Worth keeping") {
                    TextField("Something someone said, or something you want to think about.", text: $what, axis: .vertical)
                        .lineLimit(3...8).accessibilityIdentifier("meeting-sheet-what")
                }
                if row != nil { Section { Button("Delete", role: .destructive) { confirmDelete = true }.accessibilityIdentifier("meeting-sheet-delete") } }
            }
            .navigationTitle(row == nil ? "A meeting" : "This meeting").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("sheet-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() }.accessibilityIdentifier("sheet-save") }
            }
            .alert("Delete this one? It comes off the count as well.", isPresented: $confirmDelete) {
                Button("Delete", role: .destructive) { if let row { store.remove(.meetings, row.id) }; dismiss() }
                Button("Cancel", role: .cancel) {}
            }
            .onAppear {
                guard let row else { return }
                date = Day.date(row.s("on")) ?? Date(); place = row.s("where"); shared = row.b("shared"); what = row.s("what")
            }
        }
        .presentationDetents([.large])
    }

    private func save() {
        var r = row ?? Rec(["id": .str(uid("meet"))])
        r.set("on", Day.iso(date))
        r.set("where", place.trimmingCharacters(in: .whitespacesAndNewlines))
        r.set("shared", shared)
        r.set("what", what.trimmingCharacters(in: .whitespacesAndNewlines))
        store.save(.meetings, r)
        dismiss()
    }
}

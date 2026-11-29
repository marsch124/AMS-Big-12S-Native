import SwiftUI

/// Note rules, the web app's own (store.js): a note on a page has a sectionId; a step note a stepId;
/// an answer a stepId + questionId; a Tradition note a traditionId; a loose note none of these.
enum Notes {
    static func isStandalone(_ n: Rec) -> Bool { n.sOpt("sectionId") == nil }
    static func isStep(_ n: Rec) -> Bool { n.sOpt("stepId") != nil }
    static func isTradition(_ n: Rec) -> Bool { n.sOpt("traditionId") != nil }
    static func isLoose(_ n: Rec) -> Bool { isStandalone(n) && !isStep(n) && !isTradition(n) }
    static func isAnswer(_ n: Rec) -> Bool { isStep(n) && n.sOpt("questionId") != nil }

    static let tagShort = ["sponsor": "Sponsor", "sponsee": "Sponsee", "meeting": "Meeting"]
    static let filterLabels: [(String, String)] = [("all", "All"), ("sponsor", "Sponsor"), ("sponsee", "Sponsee"),
                                                   ("meeting", "Meeting"), ("steps", "Steps"), ("own", "Reflections")]
    static func tagColor(_ tag: String) -> Color {
        switch tag { case "sponsor": return Theme.sponsor; case "sponsee": return Theme.sponsee; case "meeting": return Theme.meeting; default: return Theme.notes }
    }

    /// Newest first (by when it last changed).
    @MainActor static func all() -> [Rec] {
        Store.shared.rows(.notes).sorted { ($0.s("updatedAt").isEmpty ? $0.s("createdAt") : $0.s("updatedAt")) > ($1.s("updatedAt").isEmpty ? $1.s("createdAt") : $1.s("updatedAt")) }
    }
    @MainActor static func waiting(for tag: String) -> [Rec] { all().filter { $0.s("tag") == tag && $0.sOpt("discussedAt") == nil } }

    static func firstWords(_ text: String, _ n: Int) -> String {
        let words = text.split(whereSeparator: \.isWhitespace)
        return words.count <= n ? text : words.prefix(n).joined(separator: " ") + "…"
    }

    /// Where a note points in the book now (found again by its opening words), or nil (it is loose or orphaned).
    static func place(_ n: Rec) -> (sectionId: String, para: Int)? {
        guard let s = n.sOpt("sectionId") else { return nil }
        let ref = BookRef(sectionId: s, anchor: n.s("anchor"), paraIndex: n.i("paraIndex"))
        return Library.shared.resolve(ref).map { (s, $0) }
    }
    static func isOrphan(_ n: Rec) -> Bool { !isStandalone(n) && place(n) == nil }

    static func date(_ iso: String) -> String { ISO.parse(iso)?.formatted(.dateTime.day().month(.abbreviated).year()) ?? "" }

    /// "To talk about with my sponsor" — the list as it goes into a message or a note app.
    @MainActor static func talkList(_ notes: [Rec], tag: String) -> String {
        let heading = tag == "meeting" ? "To bring up at a meeting" : "To talk about with my " + (tag == "sponsor" ? "sponsor" : "sponsee")
        var lines = [heading, ""]
        for n in notes {
            lines.append("• " + n.s("body"))
            if let p = place(n), let s = Library.shared.section(p.sectionId) {
                lines.append("  " + s.title + " — “" + firstWords(s.paragraphs[p.para], 14) + "”")
            }
        }
        return lines.joined(separator: "\n")
    }
}

struct NotesScreen: View {
    var initialFilter: String? = nil
    @EnvironmentObject var store: Store
    @EnvironmentObject var router: Router
    @State private var filter = "all"
    @State private var query = ""
    @State private var editing: Rec?
    @State private var adding = false

    var body: some View {
        let notes = shown
        List {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Notes.filterLabels, id: \.0) { key, label in
                            let on = key == filter
                            let tint = key == "all" ? Theme.notes : key == "steps" ? Theme.steps : key == "own" ? Theme.notes : Notes.tagColor(key)
                            Button { filter = key } label: {
                                HStack(spacing: 4) {
                                    Text(label)
                                    if let c = count(key), c > 0 { Text("\(c)").font(.caption.weight(.bold)) }
                                }
                                .font(.subheadline.weight(on ? .semibold : .regular))
                                .padding(.horizontal, 12).padding(.vertical, 6)
                                .foregroundStyle(on ? .white : tint)
                                .background(on ? tint : tint.opacity(0.12), in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("notes-filter-\(key)")
                        }
                    }
                }
                .listRowInsets(EdgeInsets(top: 4, leading: 12, bottom: 4, trailing: 12))
                .listRowBackground(Color.clear)

                if ["sponsor", "sponsee", "meeting"].contains(filter) {
                    let waiting = notes.filter { $0.sOpt("discussedAt") == nil }
                    if !waiting.isEmpty {
                        Button("Copy this list") { copyOut(Notes.talkList(waiting, tag: filter), said: "List copied") }
                            .accessibilityIdentifier("notes-copy")
                    }
                }
            }
            if notes.isEmpty {
                Text(query.isEmpty ? emptyCopy : "No notes match “\(query)”.")
                    .font(.subheadline).foregroundStyle(.secondary)
                    .accessibilityIdentifier("notes-empty")
            }
            ForEach(notes) { n in
                NoteCard(note: n, onEdit: { editing = n })
            }
        }
        .listStyle(.insetGrouped)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .automatic), prompt: "Search your notes")
        .navigationTitle("My notes")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { adding = true } label: { Image(systemName: "plus") }
                    .accessibilityLabel("Add note").accessibilityIdentifier("notes-add")
            }
        }
        .sheet(item: $editing) { NoteEditor(note: $0) }
        .sheet(isPresented: $adding) { NoteEditor(note: nil, presetTag: ["sponsor", "sponsee", "meeting"].contains(filter) ? filter : "") }
        .onAppear { if let f = initialFilter { filter = f } }
    }

    private var shown: [Rec] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        let list = Notes.all().filter { n in
            switch filter {
            case "all": return true
            case "steps": return Notes.isStep(n)
            case "own": return Notes.isLoose(n)
            default: return n.s("tag") == filter
            }
        }.filter { n in
            guard !q.isEmpty else { return true }
            let title = Library.shared.section(n.s("sectionId"))?.title.lowercased() ?? ""
            return n.s("body").lowercased().contains(q) || title.contains(q)
        }
        // What has been talked about sinks below what has not; newest first within each half.
        return list.filter { $0.sOpt("discussedAt") == nil } + list.filter { $0.sOpt("discussedAt") != nil }
    }

    /// Each count is of exactly what its own list shows; for people, of what is still waiting.
    private func count(_ key: String) -> Int? {
        switch key {
        case "sponsor", "sponsee", "meeting": return Notes.waiting(for: key).count
        case "steps": return store.rows(.notes).filter(Notes.isStep).count
        case "own": return store.rows(.notes).filter(Notes.isLoose).count
        default: return nil
        }
    }

    private var emptyCopy: String {
        switch filter {
        case "sponsor": return "Nothing waiting for your sponsor. Tap + to put something on the list, or mark a note for them while you are reading."
        case "sponsee": return "Nothing waiting for your sponsee. Tap + to put something on the list, or mark a note for them while you are reading."
        case "meeting": return "Nothing waiting for a meeting. Tap + to put something on the list, or mark a note for one while you are reading."
        case "own": return "Nothing here yet. Tap + and write what is on your mind — it does not have to come from a page."
        case "steps": return "Nothing written against a step yet. Open a step and write under it."
        default: return "No notes yet. While reading, select words on a page and choose Add note — or tap + above for something the book did not put there."
        }
    }
}

/// One note as a card: where it is from, what it answers, the note, its date, who it is for and whether
/// it was talked about. Used on the Notes tab, the meeting screen and the check-in screen.
struct NoteCard: View {
    let note: Rec
    var onEdit: () -> Void
    @EnvironmentObject var store: Store
    @EnvironmentObject var router: Router

    var body: some View {
        let lib = Library.shared
        let tag = note.s("tag")
        let step = Notes.isStep(note) ? lib.step(note.s("stepId")) : nil
        let place = Notes.place(note)
        let where_: String = step.map { "Step \(Int($0["number"]?.number ?? Double($0["number"]?.string ?? "") ?? 0)) · \($0["shortTitle"]?.string ?? "")" }
            ?? (Notes.isStandalone(note) ? "" : lib.section(note.s("sectionId"))?.title ?? "Unknown section")
        let quote: String = place.flatMap { lib.section($0.sectionId).map { Notes.firstWords($0.paragraphs[place!.para], 26) } }
            ?? (Notes.isAnswer(note) ? Notes.firstWords(questionText(note.s("stepId"), note.s("questionId")), 26) : "")
        let done = note.sOpt("discussedAt") != nil

        VStack(alignment: .leading, spacing: 6) {
            Button { open(step: step != nil, place: place) } label: {
                VStack(alignment: .leading, spacing: 4) {
                    if !where_.isEmpty || !tag.isEmpty {
                        HStack {
                            Text(where_).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            Spacer()
                            if let t = Notes.tagShort[tag] {
                                Text(t).font(.caption2.weight(.semibold)).padding(.horizontal, 7).padding(.vertical, 2)
                                    .foregroundStyle(done ? .secondary : Notes.tagColor(tag))
                                    .background((done ? Color.gray : Notes.tagColor(tag)).opacity(0.14), in: Capsule())
                            }
                        }
                    }
                    if !quote.isEmpty { Text(quote).font(Theme.bookFont(size: 14, serif: true)).italic().foregroundStyle(.secondary) }
                    Text(note.s("body")).font(.body).foregroundStyle(done ? .secondary : .primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(Notes.date(note.sOpt("updatedAt") ?? note.s("createdAt"))).font(.caption).foregroundStyle(.secondary)
                    if done { Text("Talked about \(Notes.date(note.s("discussedAt")))").font(.caption).foregroundStyle(.secondary) }
                    if Notes.isOrphan(note) {
                        Text("The passage this note pointed at is no longer in the text.").font(.caption).foregroundStyle(.orange)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            HStack(spacing: 8) {
                if !tag.isEmpty {
                    Button(done ? "Talked about" : "Mark as talked about", systemImage: done ? "checkmark.circle.fill" : "circle") {
                        var n = note
                        n.set("discussedAt", done ? nil : ISO.string())
                        n.set("updatedAt", ISO.string())
                        store.save(.notes, n)
                        store.showToast(done ? "Back on the list" : "Ticked off", action: "")
                    }
                    .tint(done ? .secondary : Notes.tagColor(tag))
                    .accessibilityIdentifier("note-done-\(note.id)")
                }
                Button("Edit", systemImage: "pencil", action: onEdit).tint(.secondary)
                    .accessibilityIdentifier("note-edit-\(note.id)")
            }
            .buttonStyle(.bordered).controlSize(.small).font(.caption)
        }
        .padding(.vertical, 2)
        .overlay(alignment: .leading) {
            if !tag.isEmpty { Rectangle().fill(Notes.tagColor(tag)).frame(width: 3).offset(x: -12) }
        }
    }

    private func open(step: Bool, place: (sectionId: String, para: Int)?) {
        if step { router.open(.step(note.s("stepId"))); return }
        if let place { router.read(place.sectionId, para: place.para); return }
        onEdit()
    }

    private func questionText(_ stepId: String, _ qid: String) -> String {
        let lib = Library.shared
        if let q = lib.step(stepId)?["questions"]?.array?.first(where: { $0["id"]?.string == qid }) { return q["text"]?.string ?? "" }
        let custom = store.data.stepPrefs.obj("custom")[stepId]?.array ?? []
        return custom.first { $0["id"]?.string == qid }?["text"]?.string ?? ""
    }
}

/// A note opened from a link (Route.note).
struct NoteDetailScreen: View {
    let noteId: String
    @EnvironmentObject var store: Store
    var body: some View {
        if let n = store.row(.notes, noteId) { List { NoteCard(note: n, onEdit: {}) } } else { ContentUnavailableView("Note removed", systemImage: "note.text") }
    }
}

/// Writing or changing a note: the words, who to bring it up with, Save / Delete / Cancel.
struct NoteEditor: View {
    let note: Rec?
    var sectionId: String? = nil
    var paraIndex: Int? = nil
    var stepId: String? = nil
    var traditionId: String? = nil
    var questionId: String? = nil
    var presetTag = ""
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var body_ = ""
    @State private var tag = ""
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            Form {
                if let quote { Section { Text(quote).font(Theme.bookFont(size: 15, serif: true)).italic().foregroundStyle(.secondary) } }
                Section {
                    TextField("What is on your mind", text: $body_, axis: .vertical)
                        .lineLimit(4...14).focused($focused)
                        .accessibilityIdentifier("note-body")
                }
                if stepId == nil && traditionId == nil && note?.sOpt("stepId") == nil {
                    Section {
                        HStack(spacing: 8) {
                            ForEach([("sponsor", "My sponsor"), ("sponsee", "My sponsee"), ("meeting", "A meeting")], id: \.0) { key, label in
                                let on = tag == key
                                Button { tag = on ? "" : key } label: {
                                    Text(label).font(.subheadline.weight(on ? .semibold : .regular))
                                        .padding(.horizontal, 10).padding(.vertical, 6)
                                        .foregroundStyle(on ? .white : Notes.tagColor(key))
                                        .background(on ? Notes.tagColor(key) : Notes.tagColor(key).opacity(0.12), in: Capsule())
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("note-tag-\(key)")
                            }
                        }
                    } header: { Text("Bring this up with") } footer: {
                        Text(tag == "meeting" ? "It will wait with the things to bring up at a meeting until you tick it off."
                             : tag.isEmpty ? "Leave them all off and it stays a thought of your own."
                             : "It will wait on your \(tag) list until you tick it off.")
                    }
                }
                if note != nil {
                    Section {
                        Button("Delete", role: .destructive) {
                            if let note { store.remove(.notes, note.id, toast: "Note deleted") }
                            dismiss()
                        }
                        .accessibilityIdentifier("note-delete")
                    }
                }
            }
            .navigationTitle(note == nil ? "Note" : "Edit note")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("note-cancel") }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save note") { save() }
                        .buttonStyle(.borderedProminent).tint(Theme.notes)
                        .disabled(body_.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("note-save")
                }
            }
            .onAppear {
                body_ = note?.s("body") ?? ""
                tag = note?.s("tag") ?? presetTag
                focused = true
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var quote: String? {
        let s = note?.sOpt("sectionId") ?? sectionId
        let p = note.flatMap { Notes.place($0)?.para } ?? paraIndex
        guard let s, let p, let sec = Library.shared.section(s), p < sec.paragraphs.count else { return nil }
        return Notes.firstWords(sec.paragraphs[p], 30)
    }

    private func save() {
        var n = note ?? Rec()
        if note == nil {
            n.set("sectionId", sectionId); n.set("paraIndex", paraIndex)
            n.set("anchor", sectionId.flatMap { s in paraIndex.flatMap { Library.shared.section(s)?.paragraphs[$0] } }.map(Library.anchor(for:)) ?? "")
            n.set("stepId", stepId); n.set("traditionId", traditionId); n.set("questionId", questionId)
            n.set("discussedAt", nil)
        }
        n.set("body", body_.trimmingCharacters(in: .whitespacesAndNewlines))
        n.set("tag", tag)
        n.set("updatedAt", ISO.string())
        store.save(.notes, n)
        store.showToast(note == nil ? "Note saved" : "Note updated", action: "")
        dismiss()
    }
}

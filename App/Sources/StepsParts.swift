import SwiftUI

// LANE: steps — small parts shared by the Steps and Traditions screens: headings, chip rows, the one-box text
// sheet, the row editor every kind of work uses, references, and the note sheet for steps and Traditions.

struct StepsHeading: View {
    let text: String
    var color: Color = Theme.steps
    var body: some View {
        Text(text).font(.headline).foregroundStyle(color)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 10)
            .accessibilityAddTraits(.isHeader)
    }
}

struct StepsHint: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Chips that wrap onto the next line.
struct StepsFlow: Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 320
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x + sz.width > w, x > 0 { x = 0; y += row + spacing; row = 0 }
            x += sz.width + spacing; row = max(row, sz.height)
        }
        return CGSize(width: w, height: y + row)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x + sz.width > bounds.maxX, x > bounds.minX { x = bounds.minX; y += row + spacing; row = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(sz))
            x += sz.width + spacing; row = max(row, sz.height)
        }
    }
}

/// A small tappable word. Lit = chosen.
struct StepsChip: View {
    let label: String
    var on = false
    var color: Color = Theme.steps
    var symbol: String? = nil
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if let symbol { Image(systemName: symbol) }
                Text(label)
            }
            .font(.subheadline.weight(on ? .semibold : .regular))
            .padding(.horizontal, 11).padding(.vertical, 6)
            .frame(minHeight: 44).contentShape(Capsule())
            .foregroundStyle(on ? Color.white : color)
            .background(on ? color : color.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// The states a step offers (ready / clinging, willing / not yet …). Tapping the lit one clears it:
/// "no answer yet" is a real answer. The chosen state's hint stands beneath.
struct StepsStateChips: View {
    let states: [StateOpt]
    let current: String?
    var idPrefix = "state"
    let pick: (String?) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            StepsFlow {
                ForEach(states) { s in
                    StepsChip(label: s.label, on: current == s.id) { pick(current == s.id ? nil : s.id) }
                        .accessibilityIdentifier("\(idPrefix)-\(s.id)")
                }
            }
            if let h = states.first(where: { $0.id == current })?.hint { StepsHint(h) }
        }
    }
}

// MARK: One box of text (the web app's paste sheet)

struct StepsTextConfig: Identifiable {
    let id = UUID()
    var title: String
    var hint = ""
    var placeholder = ""
    var value = ""
    var onSave: (String) -> Void
}

struct StepsTextSheet: View {
    let config: StepsTextConfig
    var color: Color = Theme.steps
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @FocusState private var focused: Bool
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(config.placeholder.isEmpty ? "Write here" : config.placeholder, text: $text, axis: .vertical)
                        .lineLimit(5...14).focused($focused)
                        .accessibilityIdentifier("steps-text-field")
                } header: { Text(config.hint) .textCase(nil) }
            }
            .navigationTitle(config.title).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("steps-text-cancel") }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { let t = text; dismiss(); config.onSave(t) }
                        .buttonStyle(.borderedProminent).tint(color).accessibilityIdentifier("steps-text-save")
                }
            }
            .onAppear { text = config.value; focused = true }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: The row editor — every table-shaped kind of work goes through this one

struct StepsRowConfig: Identifiable {
    let id = UUID()
    var step: JV
    var tableId: String
    var existing: Rec?
    var title: String
    var prompt = ""
    var fields: [FieldSpec]
    var fieldRows = 2
    /// A day of its own (a sitting happened on a day, and that day is not the day it was typed up).
    var dateLabel: String? = nil
    var dateCapped = true
    var dateOptional = false
    /// One day, set by the caller (the daily sheet): no picker.
    var fixedDay: String? = nil
    var watch: [StateOpt] = []
    var stateLabel: String? = nil
    var states: [StateOpt] = []
    var stateFirst = false
    var deleteAllowed = true
    var deleteConfirm: ((Rec) -> String?)? = nil
    var addedToast = "Entry added"
    var updatedToast = "Entry updated"
    var deletedToast = "Entry deleted"
}

struct StepsRowSheet: View {
    let config: StepsRowConfig
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var values: [String: String] = [:]
    @State private var flags: Set<String> = []
    @State private var state: String?
    @State private var day = Date()
    @State private var hasDay = true
    @State private var confirmDelete: String?
    @FocusState private var focus: String?

    private var color: Color { Theme.steps }
    private var stepId: String { config.step.sText("id") }

    var body: some View {
        NavigationStack {
            Form {
                if !config.prompt.isEmpty { Section { Text(config.prompt).font(.subheadline).foregroundStyle(.secondary) } }
                if config.stateFirst { stateSection }
                if let dl = config.dateLabel {
                    Section {
                        if config.dateOptional { Toggle(dl, isOn: $hasDay).tint(color).accessibilityIdentifier("steps-row-hasday") }
                        if !config.dateOptional || hasDay {
                            if config.dateCapped {
                                DatePicker(dl, selection: $day, in: ...Date(), displayedComponents: .date).accessibilityIdentifier("steps-row-date")
                            } else {
                                DatePicker(dl, selection: $day, displayedComponents: .date).accessibilityIdentifier("steps-row-date")
                            }
                        }
                    }
                }
                if !config.watch.isEmpty {
                    Section("Any of these today?") {
                        StepsFlow {
                            ForEach(config.watch) { w in
                                StepsChip(label: w.label, on: flags.contains(w.id)) {
                                    if flags.contains(w.id) { flags.remove(w.id) } else { flags.insert(w.id) }
                                }.accessibilityIdentifier("steps-watch-\(w.id)")
                            }
                        }
                    }
                }
                ForEach(config.fields) { f in
                    Section {
                        TextField("", text: binding(f.id), axis: .vertical)
                            .lineLimit(config.fieldRows...12).focused($focus, equals: f.id)
                            .accessibilityIdentifier("steps-field-\(f.id)")
                    } header: { Text(f.label).textCase(nil) } footer: { if let h = f.hint { Text(h) } }
                }
                if !config.stateFirst { stateSection }
                if config.existing != nil && config.deleteAllowed {
                    Section {
                        Button("Delete", role: .destructive) {
                            guard let e = config.existing else { return }
                            if let msg = config.deleteConfirm?(e) { confirmDelete = msg } else { remove() }
                        }.accessibilityIdentifier("steps-row-delete")
                    }
                }
            }
            .navigationTitle(config.title).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("steps-row-cancel") }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.buttonStyle(.borderedProminent).tint(color).accessibilityIdentifier("steps-row-save")
                }
            }
            .confirmationDialog(confirmDelete ?? "", isPresented: Binding(get: { confirmDelete != nil }, set: { if !$0 { confirmDelete = nil } }), titleVisibility: .visible) {
                Button("Delete both", role: .destructive) { remove() }
                Button("Cancel", role: .cancel) {}
            }
            .onAppear(perform: load)
        }
        .presentationDetents([.large])
    }

    @ViewBuilder private var stateSection: some View {
        if let label = config.stateLabel {
            Section {
                StepsStateChips(states: config.states, current: state, idPrefix: "steps-state") { state = $0 }
            } header: { Text(label).textCase(nil) }
        }
    }

    private func binding(_ id: String) -> Binding<String> {
        Binding(get: { values[id] ?? "" }, set: { values[id] = $0 })
    }

    private func load() {
        let ev = config.existing?.obj("values") ?? [:]
        for f in config.fields { values[f.id] = ev[f.id]?.string ?? "" }
        flags = Set(config.watch.filter { !(ev[$0.id]?.string ?? "").isEmpty }.map(\.id))
        if let e = config.existing { state = StepsLogic.rowState(e, stepId) }
        let on = config.fixedDay ?? config.existing?.sOpt("on")
        hasDay = !config.dateOptional || on != nil
        day = on.flatMap { Day.date($0) } ?? Date()
        if config.existing == nil, config.fields.first != nil { focus = config.fields.first?.id }
    }

    private func save() {
        var new: [String: String] = [:]
        for f in config.fields { new[f.id] = values[f.id] ?? "" }
        for w in config.watch where flags.contains(w.id) { new[w.id] = "1" }
        let nothing = StepsLogic.rowIsEmpty(new) && (config.stateLabel == nil || state == nil)
        if nothing {
            if config.existing != nil { dismiss() } else { store.showToast("Nothing to save yet", action: "") }
            return
        }
        var row = config.existing ?? Rec(["stepId": .str(stepId), "tableId": .str(config.tableId)])
        var vals = row.obj("values")
        for (k, v) in new { vals[k] = .str(v.trimmingCharacters(in: .whitespacesAndNewlines)) }
        for w in config.watch where !flags.contains(w.id) { vals[w.id] = nil }
        row.set("values", JV.obj(vals))
        var states = row.obj("states")
        if config.stateLabel != nil { states[stepId] = state.map { .str($0) } }
        row.set("states", JV.obj(states))
        if let fixed = config.fixedDay { row.set("on", fixed) }
        else if config.dateLabel != nil { row.set("on", (!config.dateOptional || hasDay) ? Day.iso(day) : nil) }
        store.save(.inventory, row)
        store.showToast(config.existing == nil ? config.addedToast : config.updatedToast, action: "")
        dismiss()
    }

    private func remove() {
        if let e = config.existing { store.remove(.inventory, e.id, toast: config.deletedToast) }
        dismiss()
    }
}

// MARK: References into the book

struct StepsRefCard: View {
    let ref: JV
    @EnvironmentObject var router: Router
    var body: some View {
        let lib = Library.shared
        let b = BookRef(ref)
        let index = b.flatMap { lib.resolve($0) }
        let section = b.flatMap { lib.section($0.sectionId) }
        if let b, let index, let section {
            Button { router.read(b.sectionId, para: index) } label: {
                Card(edge: Theme.steps) {
                    Text(ref.sText("label")).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                    Text(section.title).font(.caption.weight(.semibold)).foregroundStyle(Theme.steps)
                    if !ref.sText("why").isEmpty { Text(ref.sText("why")).font(.footnote).foregroundStyle(.secondary) }
                    Text(StepsLogic.firstWords(section.paragraphs[index], 20)).font(Theme.bookFont(size: 14, serif: true)).italic().foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)
        } else {
            // Not in the copy of the text now loaded: say so, and never open a guess.
            Card {
                Text(ref.sText("label")).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                Text("Not found in the text now loaded.").font(.footnote).foregroundStyle(.secondary)
            }
            .opacity(0.7)
        }
    }
}

// MARK: Notes and answers on a step or a Tradition

enum StepsOwnerKind { case step, tradition
    var key: String { self == .step ? "stepId" : "traditionId" }
    var word: String { self == .step ? "Step" : "Tradition" }
}

struct StepsNoteSheet: View {
    let kind: StepsOwnerKind
    let owner: JV
    var existing: Rec? = nil
    var question: StepQuestion? = nil
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var body_ = ""
    @State private var tag = ""
    @FocusState private var focused: Bool

    private var ownerWord: String { "\(kind.word) \(owner.sInt("number"))" }
    private var title: String {
        if question != nil || existing?.sOpt("questionId") != nil { return ownerWord + (existing == nil ? " — answering" : " — your answer") }
        return ownerWord + (existing == nil ? " — a new note" : " — your note")
    }
    private var placeholder: String {
        if question != nil || existing?.sOpt("questionId") != nil { return "Your answer today. Answering again later keeps this one — it does not replace it." }
        return kind == .step
            ? "Where you are with this step today. Dated, and kept — a later note sits above this one rather than replacing it."
            : "Where you are with this one today. Dated, and kept — a later note sits above this one rather than replacing it."
    }

    var body: some View {
        NavigationStack {
            Form {
                if let q = question?.text { Section { Text(q).font(.subheadline).italic().foregroundStyle(.secondary) } }
                Section {
                    TextField(placeholder, text: $body_, axis: .vertical).lineLimit(5...14).focused($focused)
                        .accessibilityIdentifier("steps-note-body")
                }
                Section {
                    StepsFlow {
                        ForEach([("sponsor", "My sponsor"), ("sponsee", "My sponsee"), ("meeting", "A meeting")], id: \.0) { key, label in
                            StepsChip(label: label, on: tag == key, color: Notes.tagColor(key)) { tag = tag == key ? "" : key }
                                .accessibilityIdentifier("steps-note-tag-\(key)")
                        }
                    }
                } header: { Text("Bring this up with").textCase(nil) } footer: { Text("Leave them all off and it stays a thought of your own.") }
                if existing != nil {
                    Section { Button("Delete", role: .destructive) { if let e = existing { store.remove(.notes, e.id, toast: "Note deleted") }; dismiss() }
                        .accessibilityIdentifier("steps-note-delete") }
                }
            }
            .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("steps-note-cancel") }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save note") { save() }.buttonStyle(.borderedProminent).tint(kind == .step ? Theme.steps : Theme.traditions)
                        .accessibilityIdentifier("steps-note-save")
                }
            }
            .onAppear { body_ = existing?.s("body") ?? ""; tag = existing?.s("tag") ?? ""; focused = true }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        let text = body_.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { store.showToast("Write something first", action: ""); return }
        var n = existing ?? Rec()
        if existing == nil {
            n.set(kind.key, owner.sText("id"))
            n.set("questionId", question?.id)
            n.set("sectionId", nil); n.set("paraIndex", nil); n.set("anchor", "")
            n.set("discussedAt", nil)
        } else if !tag.isEmpty && tag != existing?.s("tag") {
            // Moving a point to somebody else's list makes it something not yet said to that person.
            n.set("discussedAt", nil)
        }
        n.set("body", text); n.set("tag", tag); n.set("updatedAt", ISO.string())
        store.save(.notes, n)
        store.showToast("Note saved", action: "")
        dismiss()
    }
}

/// A step's own note: date and time, who it is for, the words (long ones fold), edited and talked-about lines.
struct StepsNoteCard: View {
    let note: Rec
    let onEdit: () -> Void
    @EnvironmentObject var store: Store
    @State private var open = false
    var body: some View {
        let tag = note.s("tag")
        let done = note.sOpt("discussedAt") != nil
        let long = note.s("body").count > 240 || note.s("body").filter({ $0 == "\n" }).count > 4
        Card(edge: tag.isEmpty ? nil : Notes.tagColor(tag)) {
            HStack {
                Text(StepsLogic.dateTime(note.s("createdAt"))).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Spacer()
                if let t = Notes.tagShort[tag] {
                    Text(t).font(.caption2.weight(.semibold)).padding(.horizontal, 7).padding(.vertical, 2)
                        .foregroundStyle(done ? .secondary : Notes.tagColor(tag))
                        .background((done ? Color.gray : Notes.tagColor(tag)).opacity(0.14), in: Capsule())
                }
            }
            Text(note.s("body")).font(.body).lineLimit(long && !open ? 4 : nil).foregroundStyle(done ? .secondary : .primary)
            if long {
                Button(open ? "Show less" : "Show all") { open.toggle() }.font(.caption.weight(.semibold)).tint(Theme.steps)
                    .accessibilityIdentifier("steps-note-fold-\(note.id)")
            }
            let upd = note.s("updatedAt"), cre = note.s("createdAt")
            if !upd.isEmpty, StepsLogic.dayText(upd) != StepsLogic.dayText(cre) {
                Text("Edited " + StepsLogic.dateTime(upd)).font(.caption).foregroundStyle(.tertiary)
            }
            if done { Text("Talked about " + StepsLogic.dateTime(note.s("discussedAt"))).font(.caption).foregroundStyle(.secondary) }
            HStack(spacing: 8) {
                if !tag.isEmpty {
                    StepsChip(label: done ? "Talked about ✓" : "Mark as talked about", on: done, color: Notes.tagColor(tag)) {
                        var n = note
                        n.set("discussedAt", done ? nil : ISO.string()); n.set("updatedAt", ISO.string())
                        store.save(.notes, n)
                        store.showToast(done ? "Back on the list" : "Ticked off", action: "")
                    }.accessibilityIdentifier("steps-note-done-\(note.id)")
                }
                StepsChip(label: "Edit", color: .secondary, action: onEdit).accessibilityIdentifier("steps-note-edit-\(note.id)")
            }
        }
    }
}

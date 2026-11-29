import SwiftUI

// LANE: steps — the work that is a list of dated or undated entries: two lists (steps 1, 2), the prayer taken more than
// once (3, 7), sittings (5) and the people sat with (12).

// MARK: Two lists — steps one and two

struct StepsTwoLists: View {
    let step: JV
    let work: JV
    @EnvironmentObject var store: Store
    @State private var text: StepsTextConfig?
    @State private var removing: (Rec, String)?

    var body: some View {
        let lists = work.sList("lists")
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(lists.enumerated()), id: \.offset) { idx, list in
                panel(list, other: lists.count > 1 ? lists[idx == 0 ? 1 : 0] : nil)
            }
        }
        .sheet(item: $text) { StepsTextSheet(config: $0) }
        .confirmationDialog(removing.map { "Remove this from \($0.1)?" } ?? "", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }), titleVisibility: .visible) {
            Button("Remove", role: .destructive) {
                if let r = removing { store.remove(.inventory, r.0.id, toast: "Removed") }
                removing = nil
            }
            Button("Cancel", role: .cancel) { removing = nil }
        }
    }

    private func panel(_ list: JV, other: JV?) -> some View {
        let id = list.sText("id")
        let items = StepsLogic.invRows(step.sText("id"), id, store: store)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(list.sText("title")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.steps)
                if !items.isEmpty { Text("\(items.count)").font(.caption.weight(.bold)).foregroundStyle(.white).padding(.horizontal, 7).padding(.vertical, 1).background(Theme.steps, in: Capsule()) }
            }
            StepsHint(list.sText("prompt"))
            if items.isEmpty { StepsHint("Nothing here yet.") }
            ForEach(items) { row in
                let value = row.obj("values")["text"]?.string ?? ""
                Card(edge: Theme.steps) {
                    Text(value).font(.body)
                    Text(StepsLogic.dayText(row.s("createdAt"))).font(.caption).foregroundStyle(.tertiary)
                    StepsFlow {
                        StepsChip(label: "Edit", color: Theme.steps) {
                            text = StepsTextConfig(title: list.sText("title"), hint: list.sText("prompt"), value: value) { v in
                                let next = v.trimmingCharacters(in: .whitespacesAndNewlines)
                                if next.isEmpty { store.showToast("Nothing written — left as it was", action: ""); return }
                                var r = row; r.set("values", JV.obj(["text": .str(next)])); store.save(.inventory, r)
                            }
                        }.accessibilityIdentifier("steps-item-edit-\(row.id)")
                        if let other {
                            StepsChip(label: "Move across", color: Theme.steps) {
                                // Same row, same id, same first date: it records a change of mind, not something written today.
                                var r = row; r.set("tableId", other.sText("id")); store.save(.inventory, r)
                                store.showToast("Moved to \(other.sText("title"))", action: "")
                            }.accessibilityIdentifier("steps-item-move-\(row.id)")
                        }
                        StepsChip(label: "Remove", color: .secondary) { removing = (row, list.sText("title")) }
                            .accessibilityIdentifier("steps-item-remove-\(row.id)")
                    }
                }
            }
            Button { text = StepsTextConfig(title: list.sText("title"), hint: list.sText("prompt"), placeholder: "One thing. Add another afterwards.") { v in
                let t = v.trimmingCharacters(in: .whitespacesAndNewlines)
                if t.isEmpty { store.showToast("Nothing written", action: ""); return }
                store.save(.inventory, Rec(["stepId": .str(step.sText("id")), "tableId": .str(id), "values": .obj(["text": .str(t)]), "states": .obj([:]), "on": .null]))
                store.showToast("Added", action: "")
            } } label: { Label("Add to this list", systemImage: "plus").frame(maxWidth: .infinity) }
                .buttonStyle(.bordered).tint(Theme.steps).accessibilityIdentifier("steps-add-\(id)")
        }
    }
}

// MARK: The prayer taken more than once — steps three and seven

struct StepsPrayer: View {
    let step: JV
    let work: JV
    @EnvironmentObject var store: Store
    @EnvironmentObject var router: Router
    @State private var day = Date()
    @State private var text: StepsTextConfig?
    @State private var removing: Rec?

    var body: some View {
        let tid = StepsLogic.tableId(work)
        let records = StepsLogic.invRows(step.sText("id"), tid, store: store).sorted { $0.s("on") > $1.s("on") }
        VStack(alignment: .leading, spacing: 10) {
            if let ref = BookRef(work["prayerRef"]), let i = Library.shared.resolve(ref), let sec = Library.shared.section(ref.sectionId) {
                Card(edge: Theme.steps) {
                    Text(sec.paragraphs[i]).font(Theme.bookFont(size: 16, serif: true))
                    StepsChip(label: "Read it in \(sec.title)", color: Theme.steps) { router.read(ref.sectionId, para: i) }
                        .accessibilityIdentifier("steps-prayer-read")
                }
            }
            HStack {
                DatePicker("", selection: $day, in: ...Date(), displayedComponents: .date).labelsHidden().accessibilityIdentifier("steps-prayer-date")
                Button(work.sText("promptLabel").isEmpty ? "Today" : work.sText("promptLabel")) {
                    let on = Day.iso(day)
                    if records.contains(where: { $0.s("on") == on }) { store.showToast("Already recorded for that day", action: ""); return }
                    store.save(.inventory, Rec(["stepId": .str(step.sText("id")), "tableId": .str(tid), "on": .str(on), "values": .obj([:]), "states": .obj([:])]))
                    store.showToast("Recorded", action: "")
                }
                .buttonStyle(MainButtonStyle(color: Theme.steps)).accessibilityIdentifier("steps-prayer-take")
            }
            if records.isEmpty { StepsHint("No dates yet.") }
            ForEach(Array(records.enumerated()), id: \.element.id) { i, row in
                let note = row.obj("values")["note"]?.string ?? ""
                Card(edge: i == 0 ? Theme.steps : nil) {
                    HStack {
                        Text(StepsLogic.dayText(row.s("on"))).font(.subheadline.weight(.semibold))
                        if i == 0 && records.count > 1 { Text("most recent").font(.caption2.weight(.semibold)).foregroundStyle(Theme.steps) }
                    }
                    if !note.isEmpty { Text(note).font(.body) }
                    StepsFlow {
                        StepsChip(label: note.isEmpty ? "Add a note" : "Edit note", color: Theme.steps) {
                            text = StepsTextConfig(title: StepsLogic.dayText(row.s("on")),
                                                   hint: "What it was like, what you were deciding, who was there. Optional.",
                                                   placeholder: "Said it out loud with J. on the phone.", value: note) { v in
                                var r = row; r.set("values", JV.obj(["note": .str(v.trimmingCharacters(in: .whitespacesAndNewlines))])); store.save(.inventory, r)
                            }
                        }.accessibilityIdentifier("steps-prayer-note-\(row.id)")
                        StepsChip(label: "Remove", color: .secondary) { removing = row }.accessibilityIdentifier("steps-prayer-remove-\(row.id)")
                    }
                }
            }
        }
        .sheet(item: $text) { StepsTextSheet(config: $0) }
        .confirmationDialog(removing.map { "Remove \(StepsLogic.dayText($0.s("on"))) from this list?" } ?? "", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }), titleVisibility: .visible) {
            Button("Remove", role: .destructive) { if let r = removing { store.remove(.inventory, r.id, toast: "Removed") }; removing = nil }
            Button("Cancel", role: .cancel) { removing = nil }
        }
    }
}

// MARK: Sittings — step five

struct StepsSittings: View {
    let step: JV
    let work: JV
    @EnvironmentObject var store: Store
    @State private var sheet: StepsRowConfig?
    /// Which sittings have what was held back showing. Never remembered: every sitting starts closed.
    @State private var open: Set<String> = []

    var body: some View {
        let tid = StepsLogic.tableId(work)
        let rows = StepsLogic.invRows(step.sText("id"), tid, store: store).sorted { $0.s("on") > $1.s("on") }
        VStack(alignment: .leading, spacing: 10) {
            Button(rows.isEmpty ? "Record a sitting" : "Record another sitting") { sheet = config(nil) }
                .buttonStyle(MainButtonStyle(color: Theme.steps)).accessibilityIdentifier("steps-sitting-add")
            if rows.isEmpty { StepsHint("Nothing recorded yet.") }
            ForEach(Array(rows.enumerated()), id: \.element.id) { i, row in
                let v = row.obj("values")
                Card(edge: i == 0 ? Theme.steps : nil) {
                    HStack {
                        Text(StepsLogic.dayText(row.s("on"))).font(.subheadline.weight(.semibold))
                        if let who = v["who"]?.string, !who.isEmpty { Text(who).font(.subheadline).foregroundStyle(.secondary) }
                    }
                    if let c = v["covered"]?.string, !c.isEmpty { Text(c).font(.body) }
                    if let h = v["heldBack"]?.string, !h.isEmpty {
                        Button(open.contains(row.id) ? "Hide what you held back" : "What you held back") {
                            if open.contains(row.id) { open.remove(row.id) } else { open.insert(row.id) }
                        }.font(.subheadline.weight(.semibold)).tint(Theme.steps).accessibilityIdentifier("steps-held-\(row.id)")
                        if open.contains(row.id) { Text(h).font(.body).foregroundStyle(.secondary) }
                    }
                    StepsChip(label: "Edit", color: Theme.steps) { sheet = config(row) }.accessibilityIdentifier("steps-sitting-edit-\(row.id)")
                }
            }
        }
        .sheet(item: $sheet) { StepsRowSheet(config: $0) }
    }

    private func config(_ existing: Rec?) -> StepsRowConfig {
        StepsRowConfig(step: step, tableId: StepsLogic.tableId(work), existing: existing,
                       title: (existing == nil ? "New" : "Edit") + " — A sitting",
                       prompt: "A record that it happened. Not a second inventory.",
                       fields: work.sList("fields").map(FieldSpec.init),
                       dateLabel: work.sText("promptLabel").isEmpty ? "On" : work.sText("promptLabel"))
    }
}

// MARK: People sat with — step twelve

struct StepsPeople: View {
    let step: JV
    let work: JV
    @EnvironmentObject var store: Store
    @State private var sheet: StepsRowConfig?

    var body: some View {
        let tid = StepsLogic.tableId(work)
        let rows = StepsLogic.invRows(step.sText("id"), tid, store: store).sorted { $0.s("on") > $1.s("on") }
        let states = work.sList("states").map(StateOpt.init)
        VStack(alignment: .leading, spacing: 10) {
            Button(rows.isEmpty ? "Add the first" : "Add someone else") { sheet = config(nil) }
                .buttonStyle(MainButtonStyle(color: Theme.steps)).accessibilityIdentifier("steps-people-add")
            if rows.isEmpty { StepsHint("Nobody written down yet.") }
            else { StepsHint(rows.count == 1 ? "One person." : "\(rows.count) people.") }
            ForEach(rows) { row in
                let v = row.obj("values")
                let current = StepsLogic.rowState(row, step.sText("id"))
                Card(edge: Theme.steps) {
                    HStack {
                        Text((v["who"]?.string).flatMap { $0.isEmpty ? nil : $0 } ?? "Someone").font(.subheadline.weight(.semibold))
                        Spacer()
                        Text(StepsLogic.dayText(row.s("on"))).font(.caption).foregroundStyle(.secondary)
                    }
                    if let h = v["how"]?.string, !h.isEmpty { Text(h).font(.body) }
                    if let w = v["what"]?.string, !w.isEmpty { Text(w).font(.body).foregroundStyle(.secondary) }
                    StepsStateChips(states: states, current: current, idPrefix: "steps-person-\(row.id)") { pick in
                        store.setRowState(row.id, step.sText("id"), pick)
                    }
                    StepsChip(label: "Edit", color: Theme.steps) { sheet = config(row) }.accessibilityIdentifier("steps-person-edit-\(row.id)")
                }
            }
        }
        .sheet(item: $sheet) { StepsRowSheet(config: $0) }
    }

    private func config(_ existing: Rec?) -> StepsRowConfig {
        StepsRowConfig(step: step, tableId: StepsLogic.tableId(work), existing: existing,
                       title: (existing == nil ? "New" : "Edit") + " — Someone you sat with",
                       prompt: "A first name or initials is enough.",
                       fields: work.sList("columns").map(FieldSpec.init),
                       dateLabel: work.sText("promptLabel").isEmpty ? "On" : work.sText("promptLabel"))
    }
}

extension Store {
    /// Sets or clears one step's state on a row, leaving the words alone.
    func setRowState(_ id: String, _ stepId: String, _ state: String?) {
        guard var r = row(.inventory, id) else { return }
        var s = r.obj("states")
        s[stepId] = state.map { .str($0) }
        r.set("states", JV.obj(s))
        save(.inventory, r)
    }
}

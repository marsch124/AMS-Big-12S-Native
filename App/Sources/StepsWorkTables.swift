import SwiftUI

// LANE: steps — the work that is a table or answers about earlier work: step four's three passes, step six's carried-through
// defects, step eight's list of names, step nine's record of what happened, and the daily kinds (ten and eleven).

// MARK: Step four — three passes

struct StepsInventory: View {
    let step: JV
    let work: JV
    @EnvironmentObject var store: Store
    @State private var sheet: StepsRowConfig?
    @State private var readBack: Set<String> = []     // per table, this session only

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(Array(work.sList("tables").enumerated()), id: \.offset) { _, table in tableView(table) }
            StepsPrintButton(step: step)
        }
        .sheet(item: $sheet) { StepsRowSheet(config: $0) }
    }

    private func tableView(_ table: JV) -> some View {
        let tid = table.sText("id")
        let rows = StepsLogic.invRows(step.sText("id"), tid, store: store)
        let cols = table.sList("columns")
        let review = readBack.contains(tid) && !rows.isEmpty
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(table.sText("title")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.steps)
                Text("\(rows.count)").font(.caption.weight(.bold)).foregroundStyle(.white).padding(.horizontal, 7).padding(.vertical, 1).background(Theme.steps, in: Capsule())
            }
            StepsHint(table.sText("prompt"))
            if !rows.isEmpty {
                Picker("View", selection: Binding(get: { review }, set: { if $0 { readBack.insert(tid) } else { readBack.remove(tid) } })) {
                    Text("Fill in").tag(false); Text("Read back").tag(true)
                }.pickerStyle(.segmented).accessibilityIdentifier("steps-view-\(tid)")
            }
            if rows.isEmpty { StepsHint("Nothing here yet.") }
            else if review { grid(cols, rows, table) }
            else {
                ForEach(Array(rows.enumerated()), id: \.element.id) { i, row in
                    Button { sheet = config(table, row) } label: {
                        Card(edge: Theme.steps) {
                            Text("\(i + 1)").font(.caption.weight(.bold)).foregroundStyle(Theme.steps)
                            ForEach(Array(cols.enumerated()), id: \.offset) { _, c in
                                let v = row.obj("values")[c.sText("id")]?.string ?? ""
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(c.sText("label")).font(.caption).foregroundStyle(.secondary)
                                    Text(v.isEmpty ? "Left blank" : v).font(.body).foregroundStyle(v.isEmpty ? .tertiary : .primary)
                                }
                            }
                        }
                    }.buttonStyle(.plain).accessibilityIdentifier("steps-inv-row-\(row.id)")
                }
            }
            HStack(spacing: 8) {
                StepsChip(label: rows.isEmpty ? "Add the first" : "Add another", on: true, color: Theme.steps, symbol: "plus") { sheet = config(table, nil) }
                    .accessibilityIdentifier("steps-inv-add-\(tid)")
                if !rows.isEmpty {
                    StepsChip(label: "Copy this table", color: Theme.steps, symbol: "doc.on.doc") {
                        copyOut(StepsLogic.tableAsText(step, tid, store: store), said: "\(table.sText("title")) copied")
                    }.accessibilityIdentifier("steps-inv-copy-\(tid)")
                }
            }
        }
    }

    /// The same rows side by side, the way the book prints its example — scrolling sideways inside its own box.
    private func grid(_ cols: [JV], _ rows: [Rec], _ table: JV) -> some View {
        ScrollView(.horizontal) {
            Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 6) {
                GridRow { ForEach(Array(cols.enumerated()), id: \.offset) { _, c in
                    Text(c.sText("label")).font(.caption.weight(.semibold)).foregroundStyle(Theme.steps).frame(width: 150, alignment: .leading)
                } }
                Divider()
                ForEach(rows) { row in
                    GridRow {
                        ForEach(Array(cols.enumerated()), id: \.offset) { _, c in
                            let v = row.obj("values")[c.sText("id")]?.string ?? ""
                            Text(v.isEmpty ? "—" : v).font(.footnote).frame(width: 150, alignment: .leading)
                        }
                    }
                    .contentShape(Rectangle()).onTapGesture { sheet = config(table, row) }
                    .accessibilityIdentifier("steps-inv-grid-row-\(row.id)")
                }
            }
            .padding(10)
        }
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    private func config(_ table: JV, _ existing: Rec?) -> StepsRowConfig {
        StepsRowConfig(step: step, tableId: table.sText("id"), existing: existing,
                       title: (existing == nil ? "New" : "Edit") + " — " + table.sText("title"), prompt: table.sText("prompt"),
                       fields: table.sList("columns").map(FieldSpec.init))
    }
}

// MARK: Step six — the defects named in step four

struct StepsDefects: View {
    let step: JV
    let work: JV
    @EnvironmentObject var store: Store
    @EnvironmentObject var router: Router
    @State private var text: StepsTextConfig?

    var body: some View {
        let defects = StepsLogic.carriedDefects(step, store: store)
        let sid = step.sText("id")
        let states = work.sList("states").map(StateOpt.init)
        VStack(alignment: .leading, spacing: 10) {
            if defects.isEmpty {
                Card {
                    Text("Nothing carried through yet").font(.headline)
                    Text("This page lists the defects you named in step four — the part you played in a resentment, and the fault behind a piece of conduct. Write those and they appear here.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Button("Open step four") { router.open(.step(work["from"]?.sText("stepId") ?? "step04")) }
                        .buttonStyle(MainButtonStyle(color: Theme.steps)).accessibilityIdentifier("steps-open-step4")
                }
            } else {
                let answered = defects.filter { $0.row.map { StepsLogic.rowState($0, sid) != nil } ?? false }.count
                StepsHint("\(answered) of \(defects.count) answered.").accessibilityIdentifier("steps-defect-tally")
                ForEach(defects) { d in
                    let current = d.row.flatMap { StepsLogic.rowState($0, sid) }
                    let answer = d.row?.obj("values")["answer"]?.string ?? ""
                    Card(edge: current == nil ? nil : Theme.steps) {
                        Text(d.text).font(.body.weight(.semibold))
                        Text(d.from.joined(separator: " · ") + (d.count > 1 ? " · written \(d.count) times" : "")).font(.caption).foregroundStyle(.secondary)
                        StepsStateChips(states: states, current: current, idPrefix: "steps-defect-\(d.key)") { pick in
                            StepsLogic.saveDefect(step, d, state: .some(pick), store: store)
                        }
                        if !answer.isEmpty { Text(answer).font(.body).foregroundStyle(.secondary) }
                        StepsChip(label: answer.isEmpty ? "Answer honestly" : "Edit answer", color: Theme.steps) {
                            text = StepsTextConfig(title: d.text, hint: "An honest answer, not a tick. What would it cost you to be without this?", value: answer) { v in
                                StepsLogic.saveDefect(step, d, answer: v, store: store)
                            }
                        }.accessibilityIdentifier("steps-defect-answer-\(d.key)")
                    }
                }
            }
        }
        .sheet(item: $text) { StepsTextSheet(config: $0) }
    }
}

// MARK: Step eight — the names

struct StepsAmendsList: View {
    let step: JV
    let work: JV
    @EnvironmentObject var store: Store
    @State private var sheet: StepsRowConfig?

    var body: some View {
        let sid = step.sText("id")
        let rows = StepsLogic.rowsForWork(step, store: store)
        let states = work.sList("states").map(StateOpt.init)
        let willing = rows.filter { StepsLogic.rowState($0, sid) == "willing" }.count
        let carry = StepsLogic.carryableNames(work, rows: rows, store: store)
        VStack(alignment: .leading, spacing: 10) {
            StepsHint(rows.isEmpty ? "Nobody on the list yet." : "\(rows.count) on the list, \(willing) willing").accessibilityIdentifier("steps-amends-count")
            ForEach(Array(rows.enumerated()), id: \.element.id) { i, row in
                let v = row.obj("values")
                Button { sheet = config(row) } label: {
                    Card(edge: Theme.steps) {
                        Text("\(i + 1)").font(.caption.weight(.bold)).foregroundStyle(Theme.steps)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Who").font(.caption).foregroundStyle(.secondary)
                            Text((v["who"]?.string).flatMap { $0.isEmpty ? nil : $0 } ?? "Not said yet").font(.body)
                        }
                        if let h = v["harm"]?.string, !h.isEmpty {
                            VStack(alignment: .leading, spacing: 0) {
                                Text("What the harm was").font(.caption).foregroundStyle(.secondary)
                                Text(h).font(.body)
                            }
                        }
                        if let st = states.first(where: { $0.id == StepsLogic.rowState(row, sid) }) {
                            Text(st.label).font(.caption.weight(.semibold)).foregroundStyle(Theme.steps)
                        }
                    }
                }.buttonStyle(.plain).accessibilityIdentifier("steps-amend-row-\(row.id)")
            }
            HStack(spacing: 8) {
                StepsChip(label: rows.isEmpty ? "Add the first" : "Add another", on: true, color: Theme.steps, symbol: "plus") { sheet = config(nil) }
                    .accessibilityIdentifier("steps-amend-add")
                if !carry.isEmpty {
                    StepsChip(label: "Carry over \(carry.count) from step four", color: Theme.steps) {
                        for name in carry {
                            store.save(.inventory, Rec(["stepId": .str(sid), "tableId": .str(StepsLogic.tableId(work)),
                                                        "values": .obj(["who": .str(name)]), "states": .obj([:]), "on": .null]))
                        }
                        store.showToast("\(carry.count) carried over", action: "")
                    }.accessibilityIdentifier("steps-amend-carry")
                }
            }
        }
        .sheet(item: $sheet) { StepsRowSheet(config: $0) }
    }

    private func config(_ existing: Rec?) -> StepsRowConfig {
        var c = StepsRowConfig(step: step, tableId: StepsLogic.tableId(work), existing: existing,
                               title: (existing == nil ? "New" : "Edit") + " — amends list",
                               prompt: "Who, and what the harm was. Step nine works through this list.",
                               fields: work.sList("columns").map(FieldSpec.init))
        c.stateLabel = "Willingness"
        c.states = work.sList("states").map(StateOpt.init)
        c.addedToast = "Added to the list"; c.updatedToast = "Updated"; c.deletedToast = "Removed from the list"
        // Deleting a name takes step nine's record of it too, so say so.
        c.deleteConfirm = { row in
            let has = StepsLogic.rowState(row, "step09") != nil || StepsLogic.nonEmpty(row, "outcome")
            return has ? "This name carries what step nine recorded against it. Delete both?" : nil
        }
        return c
    }
}

// MARK: Step nine — what happened

struct StepsAmendsProgress: View {
    let step: JV
    let work: JV
    @EnvironmentObject var store: Store
    @State private var sheet: StepsRowConfig?

    var body: some View {
        let sid = step.sText("id")
        let rows = StepsLogic.rowsForWork(step, store: store)
        let statuses = work.sList("statuses").map(StateOpt.init)
        VStack(alignment: .leading, spacing: 10) {
            if rows.isEmpty {
                StepsHint("Step eight’s list is empty, so there is nothing here yet. The names are made there and worked through here.")
            } else {
                let done = rows.filter { ["made", "letter"].contains(StepsLogic.rowState($0, sid) ?? "") }.count
                StepsHint("\(done) of \(rows.count) made or written to.").accessibilityIdentifier("steps-amends-progress")
                ForEach(Array(rows.enumerated()), id: \.element.id) { i, row in
                    let v = row.obj("values")
                    let chosen = statuses.first { $0.id == StepsLogic.rowState(row, sid) }
                    Button { sheet = config(row) } label: {
                        Card(edge: Theme.steps) {
                            Text("\(i + 1)").font(.caption.weight(.bold)).foregroundStyle(Theme.steps)
                            VStack(alignment: .leading, spacing: 0) {
                                Text("Who").font(.caption).foregroundStyle(.secondary)
                                Text((v["who"]?.string).flatMap { $0.isEmpty ? nil : $0 } ?? "Unnamed").font(.body)
                            }
                            if let o = v["outcome"]?.string, !o.isEmpty {
                                VStack(alignment: .leading, spacing: 0) {
                                    Text("What happened" + (row.sOpt("on").map { " · " + StepsLogic.dayText($0) } ?? "")).font(.caption).foregroundStyle(.secondary)
                                    Text(o).font(.body)
                                }
                            }
                            Text(chosen?.label ?? "Not yet").font(.caption.weight(.semibold)).foregroundStyle(Theme.steps)
                        }
                    }.buttonStyle(.plain).accessibilityIdentifier("steps-progress-row-\(row.id)")
                }
            }
        }
        .sheet(item: $sheet) { StepsRowSheet(config: $0) }
    }

    /// Step nine writes onto the row step eight made. It never creates a row and never removes one.
    private func config(_ row: Rec) -> StepsRowConfig {
        let v = row.obj("values")
        var c = StepsRowConfig(step: step, tableId: row.s("tableId"), existing: row,
                               title: (v["who"]?.string).flatMap { $0.isEmpty ? nil : $0 } ?? "Amend",
                               prompt: v["harm"]?.string ?? "",
                               fields: work.sList("fields").map(FieldSpec.init), fieldRows: 3)
        c.stateLabel = "Where this stands"; c.states = work.sList("statuses").map(StateOpt.init); c.stateFirst = true
        c.dateLabel = work.sText("promptLabel").isEmpty ? "On" : work.sText("promptLabel")
        c.dateCapped = false; c.dateOptional = true
        c.deleteAllowed = false
        c.updatedToast = "Saved"
        return c
    }
}

// MARK: Steps ten and eleven — one entry a day

struct StepsDaily: View {
    let step: JV
    let work: JV
    @EnvironmentObject var store: Store
    @State private var sheet: StepsRowConfig?

    var body: some View {
        let rows = StepsLogic.rowsForWork(step, store: store)
        let byDay = Dictionary(rows.compactMap { r in r.sOpt("on").map { ($0, r) } }, uniquingKeysWith: { _, b in b })
        let today = Day.iso()
        let run = StepsLogic.stepStreak(step, store: store, today: today)
        let recent = Array(rows.sorted { $0.s("on") > $1.s("on") }.prefix(5))
        let specs = (work["fields"] != nil ? work.sList("fields") : work.sList("parts")).map(FieldSpec.init)
        let watch = work.sList("watch").map(StateOpt.init)
        VStack(alignment: .leading, spacing: 10) {
            Text(StepsLogic.dailyLine(rows: rows.count, run: run)).font(.subheadline.weight(.medium)).foregroundStyle(Theme.steps)
                .accessibilityIdentifier("steps-daily-line")
            // The last fourteen days. A day not written is left plain, never marked missed.
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 44), spacing: 4), count: 7), spacing: 4) {
                ForEach((0..<14).reversed(), id: \.self) { back in
                    let iso = Day.shift(today, by: -back)
                    let done = byDay[iso] != nil
                    Button { sheet = config(byDay[iso], day: iso) } label: {
                        Text(Day.date(iso).map { $0.formatted(.dateTime.weekday(.narrow)) } ?? "")
                            .font(.caption2.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(done ? .white : .secondary)
                            .background(done ? Theme.steps : Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 6))
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(iso == today ? Theme.steps : .clear, lineWidth: 2))
                    }.buttonStyle(.plain)
                    .accessibilityLabel(Day.long(iso) + (done ? ", written" : ""))
                    .accessibilityIdentifier("steps-day-\(iso)")
                }
            }
            Button(byDay[today] != nil ? "Edit today" : (work.sText("promptLabel").isEmpty ? "Today" : work.sText("promptLabel"))) {
                sheet = config(byDay[today], day: today)
            }.buttonStyle(MainButtonStyle(color: Theme.steps)).accessibilityIdentifier("steps-daily-today")
            ForEach(recent) { row in
                let v = row.obj("values")
                Button { sheet = config(row, day: row.sOpt("on") ?? today) } label: {
                    Card(edge: Theme.steps) {
                        Text(row.sOpt("on").map(StepsLogic.dayText) ?? "Undated").font(.subheadline.weight(.semibold))
                        let flags = watch.filter { !(v[$0.id]?.string ?? "").isEmpty }
                        if !flags.isEmpty {
                            StepsFlow(spacing: 6) { ForEach(flags) { f in
                                Text(f.label).font(.caption2.weight(.semibold)).padding(.horizontal, 7).padding(.vertical, 2)
                                    .foregroundStyle(Theme.steps).background(Theme.steps.opacity(0.12), in: Capsule())
                            } }
                        }
                        ForEach(specs) { f in
                            if let t = v[f.id]?.string, !t.isEmpty {
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(f.label).font(.caption).foregroundStyle(.secondary)
                                    Text(t).font(.body)
                                }
                            }
                        }
                    }
                }.buttonStyle(.plain).accessibilityIdentifier("steps-daily-row-\(row.id)")
            }
            if rows.count > recent.count { StepsHint("Showing the last \(recent.count) of \(rows.count).") }
        }
        .sheet(item: $sheet) { StepsRowSheet(config: $0) }
    }

    private func config(_ existing: Rec?, day: String) -> StepsRowConfig {
        var c = StepsRowConfig(step: step, tableId: StepsLogic.tableId(work), existing: existing,
                               title: StepsLogic.dayText(day), prompt: work.sText("intro"),
                               fields: (work["fields"] != nil ? work.sList("fields") : work.sList("parts")).map(FieldSpec.init))
        c.fixedDay = day
        c.watch = work.sList("watch").map(StateOpt.init)
        c.addedToast = "Saved"; c.updatedToast = "Saved"
        return c
    }
}

// MARK: The section on a step page

struct StepWorkSection: View {
    let step: JV
    static let kinds = ["inventory-tables", "amends-list", "amends-progress", "daily-entries", "daily-practice",
                        "prayer", "two-lists", "sittings", "carried-defects", "people-worked-with"]

    /// A kind this build does not know hides the whole section rather than showing an empty one.
    static func known(_ step: JV) -> Bool {
        guard let w = step["work"] else { return false }
        return kinds.contains(w.sText("kind"))
    }

    var body: some View {
        if StepWorkSection.known(step), let work = step["work"] {
            VStack(alignment: .leading, spacing: 8) {
                StepsHeading(text: "The work of this step")
                StepsHint(work.sText("intro"))
                if step.sText("id") == "step10" { StepsReminderRow(reminderId: "rem.step10", title: "Remind me each evening") }
                if step.sText("id") == "step11" { StepsStep11Cards() }
                switch work.sText("kind") {
                case "inventory-tables": StepsInventory(step: step, work: work)
                case "amends-list": StepsAmendsList(step: step, work: work)
                case "amends-progress": StepsAmendsProgress(step: step, work: work)
                case "prayer": StepsPrayer(step: step, work: work)
                case "two-lists": StepsTwoLists(step: step, work: work)
                case "sittings": StepsSittings(step: step, work: work)
                case "carried-defects": StepsDefects(step: step, work: work)
                case "people-worked-with": StepsPeople(step: step, work: work)
                default: StepsDaily(step: step, work: work)
                }
            }
            .accessibilityIdentifier("steps-work")
        }
    }
}

import SwiftUI

// LANE: steps — the Steps list, a step page (wording, explanation, references, questions, notes, its own work),
// the Traditions list and a Tradition page. Spec: docs/spec/lane-steps.md.
// Pieces live in Steps*.swift beside this file.

// MARK: The Twelve Steps

struct StepsScreen: View {
    @EnvironmentObject var store: Store

    var body: some View {
        let lib = Library.shared
        List {
            Section {
                Text(lib.steps.sText("edition")).font(.footnote).foregroundStyle(.secondary)
                    .listRowBackground(Color.clear).listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
            }
            Section {
                ForEach(lib.stepList, id: \.self) { step in
                    let p = StepsLogic.stepProgress(step, store: store)
                    NavigationLink(value: Route.step(step.sText("id"))) {
                        HStack(alignment: .top, spacing: 10) {
                            Text("\(step.sInt("number"))").font(.subheadline.weight(.bold)).foregroundStyle(.white)
                                .frame(width: 28, height: 28).background(Theme.steps.opacity(p.total > 0 ? 1 : 0.6), in: Circle())
                            VStack(alignment: .leading, spacing: 2) {
                                Text(step.sText("shortTitle")).font(.body.weight(.semibold))
                                Text(StepsLogic.firstWords(StepsLogic.wording(step), 12)).font(.footnote).foregroundStyle(.secondary).lineLimit(2)
                                if p.total > 0 {
                                    Text(StepsLogic.progressLine(p)).font(.caption.weight(.medium)).foregroundStyle(Theme.steps)
                                }
                            }
                            Spacer(minLength: 4)
                            if let at = p.lastAt { Text(StepsLogic.shortDate(at)).font(.caption).foregroundStyle(.tertiary) }
                        }
                    }
                    .accessibilityIdentifier("steps-row-\(step.sText("id"))")
                }
            }
            Section {
                Text(lib.steps.sText("wordingNote")).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("steps-note")
            }
            Section {
                NavigationLink(value: Route.traditions) {
                    Label("The Twelve Traditions", systemImage: "building.columns").font(.body.weight(.semibold)).foregroundStyle(Theme.traditions)
                }.accessibilityIdentifier("steps-to-traditions")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("The Twelve Steps")
        .accessibilityIdentifier("steps-list")
    }
}

// MARK: One step

struct StepScreen: View {
    let stepId: String
    @EnvironmentObject var store: Store
    @State private var noteSheet: NoteTarget?
    @State private var shareSheet = false

    struct NoteTarget: Identifiable { let id = UUID(); let existing: Rec? }

    var body: some View {
        if let step = Library.shared.step(stepId) {
            content(step)
        } else {
            ContentUnavailableView("Step not found", systemImage: "stairs")
        }
    }

    private func content(_ step: JV) -> some View {
        let notes = StepsLogic.notes("stepId", stepId, store: store)
        let wording = StepsLogic.wording(step)
        return ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if !wording.isEmpty {
                    Text(wording).font(Theme.bookFont(size: 19, serif: true)).italic()
                        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                        .overlay(alignment: .leading) { Rectangle().fill(Theme.steps).frame(width: 4) }
                        .background(Theme.steps.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                        .accessibilityIdentifier("step-wording")
                }

                HStack {
                    StepsHeading(text: "Notes on this step")
                    StepsChip(label: "Add a note", color: Theme.steps, symbol: "plus") { noteSheet = NoteTarget(existing: nil) }
                        .accessibilityIdentifier("step-add-note")
                }
                StepsHint(notes.isEmpty
                          ? "Nothing yet. Add a note each time you read or work this step — a later one sits above the last, not on top of it."
                          : "\(notes.count) \(notes.count == 1 ? "note" : "notes"), newest first. Nothing here is overwritten.")
                ForEach(notes) { n in StepsNoteCard(note: n) { noteSheet = NoteTarget(existing: n) } }

                if step.sList("explanation").isEmpty {
                    Text("This step has not been written up yet. Its wording is above, and the rest is coming.").font(.subheadline).foregroundStyle(.secondary)
                } else {
                    StepsHeading(text: "What it asks of you")
                    ForEach(Array(step.sList("explanation").enumerated()), id: \.offset) { _, p in
                        Text(p.string ?? "").font(.body).frame(maxWidth: .infinity, alignment: .leading)
                    }

                    StepsHeading(text: "In the book")
                    ForEach(Array(step.sList("references").enumerated()), id: \.offset) { _, r in StepsRefCard(ref: r) }

                    StepsHeading(text: "Questions to work through")
                    StepsHint("Prompts to take to your sponsor — not official A.A. material, and yours to disagree with.")
                    StepsQuestionsSection(kind: .step, owner: step)

                    StepWorkSection(step: step)

                    StepsHeading(text: "Taking it with you")
                    Button { shareSheet = true } label: { Label("Copy this step out", systemImage: "doc.on.doc").frame(maxWidth: .infinity) }
                        .buttonStyle(MainButtonStyle(color: Theme.steps)).accessibilityIdentifier("step-copy")
                    StepsHint("For a sponsor, before a call. You choose what goes, and you see it before it leaves.")
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
            .frame(maxWidth: 700).frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .principal) {
            VStack(spacing: 0) {
                Text("Step \(step.sInt("number"))").font(.headline)
                Text(step.sText("shortTitle")).font(.caption).foregroundStyle(Theme.steps)
            }
        } }
        .sheet(item: $noteSheet) { StepsNoteSheet(kind: .step, owner: step, existing: $0.existing) }
        .sheet(isPresented: $shareSheet) { StepsShareSheet(step: step) }
        .accessibilityIdentifier("step-page")
    }
}

// MARK: The Twelve Traditions

struct TraditionsScreen: View {
    @EnvironmentObject var store: Store
    @State private var logSheet: StepsLogConfig?

    var body: some View {
        let lib = Library.shared
        let log = StepsLogic.tradLog(store: store)
        List {
            Section {
                Text(lib.traditions.sText("edition")).font(.footnote).foregroundStyle(.secondary)
                    .listRowBackground(Color.clear).listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
            }
            Section {
                ForEach(lib.traditionList, id: \.self) { t in
                    let p = StepsLogic.traditionProgress(t, store: store)
                    NavigationLink(value: Route.tradition(t.sText("id"))) {
                        HStack(alignment: .top, spacing: 10) {
                            Text("\(t.sInt("number"))").font(.subheadline.weight(.bold)).foregroundStyle(.white)
                                .frame(width: 28, height: 28).background(Theme.traditions.opacity(p.total > 0 ? 1 : 0.6), in: Circle())
                            VStack(alignment: .leading, spacing: 2) {
                                Text(t.sText("topic")).font(.body.weight(.semibold))
                                Text(StepsLogic.firstWords(t.sList("explanation").first?.string ?? "", 12)).font(.footnote).foregroundStyle(.secondary).lineLimit(2)
                                if p.total > 0 { Text(StepsLogic.traditionProgressLine(p)).font(.caption.weight(.medium)).foregroundStyle(Theme.traditions) }
                            }
                            Spacer(minLength: 4)
                            if let at = p.lastAt { Text(StepsLogic.shortDate(at)).font(.caption).foregroundStyle(.tertiary) }
                        }
                    }.accessibilityIdentifier("tradition-row-\(t.sText("id"))")
                }
            }
            Section {
                Text(lib.traditions.sText("wordingNote")).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("traditions-note")
            }
            Section {
                StepsHint(StepsLogic.tradLogSummary(log)).accessibilityIdentifier("tradlog-summary")
                Button { logSheet = StepsLogConfig(existing: nil, preset: nil) } label: { Label("Write one down", systemImage: "plus").frame(maxWidth: .infinity) }
                    .buttonStyle(MainButtonStyle(color: Theme.traditions)).accessibilityIdentifier("tradlog-add")
                ForEach(Array(log.prefix(12))) { row in
                    StepsLogCard(row: row, withWhich: true) { logSheet = StepsLogConfig(existing: row, preset: nil) }
                }
                if log.count > 12 { StepsHint("Showing the last 12 of \(log.count).") }
            } header: {
                Text("Where you have seen them").font(.headline).foregroundStyle(Theme.traditions).textCase(nil)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("The Twelve Traditions")
        .sheet(item: $logSheet) { StepsLogSheet(config: $0) }
        .accessibilityIdentifier("traditions-list")
    }
}

// MARK: One Tradition

struct TraditionScreen: View {
    let traditionId: String
    @EnvironmentObject var store: Store
    @EnvironmentObject var router: Router
    @State private var noteSheet: NoteTarget?
    @State private var logSheet: StepsLogConfig?

    struct NoteTarget: Identifiable { let id = UUID(); let existing: Rec? }

    var body: some View {
        if let t = Library.shared.tradition(traditionId) { content(t) } else { ContentUnavailableView("Tradition not found", systemImage: "building.columns") }
    }

    private func content(_ t: JV) -> some View {
        let lib = Library.shared
        let seed = StepsLogic.seedRef(t)
        let notes = StepsLogic.notes("traditionId", traditionId, store: store)
        let log = StepsLogic.tradLog(for: traditionId, store: store)
        let others = t.sList("references").filter { $0 != seed }
        let live = others.filter { r in BookRef(r).flatMap { lib.resolve($0) } != nil }.count
        return ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                seedCard(seed)

                HStack {
                    StepsHeading(text: "Notes on this Tradition", color: Theme.traditions)
                    StepsChip(label: "Add a note", color: Theme.traditions, symbol: "plus") { noteSheet = NoteTarget(existing: nil) }
                        .accessibilityIdentifier("tradition-add-note")
                }
                StepsHint(notes.isEmpty ? "Nothing yet. A note each time this one comes up, and a later one sits above the last rather than on top of it."
                          : "\(notes.count) \(notes.count == 1 ? "note" : "notes"), newest first. Nothing here is overwritten.")
                ForEach(notes) { n in
                    Card { NoteCard(note: n) { noteSheet = NoteTarget(existing: n) } }
                }

                StepsHeading(text: "What it asks of a group", color: Theme.traditions)
                ForEach(Array(t.sList("explanation").enumerated()), id: \.offset) { _, p in
                    Text(p.string ?? "").font(.body).frame(maxWidth: .infinity, alignment: .leading)
                }

                if live > 0 { StepsHeading(text: "More from the 1939 book", color: Theme.traditions) }
                StepsHint(StepsLogic.groundLine(live: live, hasSeed: seed != nil)).accessibilityIdentifier("tradition-ground")
                ForEach(Array(others.enumerated()), id: \.offset) { _, r in StepsRefCard(ref: r) }

                StepsHeading(text: "Questions to work through", color: Theme.traditions)
                StepsHint("Ours, not official A.A. material, and yours to disagree with.")
                StepsQuestionsSection(kind: .tradition, owner: t)

                StepsHeading(text: "Where you have seen it", color: Theme.traditions)
                StepsHint(log.isEmpty ? "Nothing yet. When this one holds — or does not — write it down while you still remember what actually happened."
                          : log.count == 1 ? "One time you wrote down." : "\(log.count) times you wrote down.")
                ForEach(log) { row in StepsLogCard(row: row, withWhich: false) { logSheet = StepsLogConfig(existing: row, preset: nil) } }
                Button { logSheet = StepsLogConfig(existing: nil, preset: traditionId) } label: { Label("Write one down", systemImage: "plus").frame(maxWidth: .infinity) }
                    .buttonStyle(MainButtonStyle(color: Theme.traditions)).accessibilityIdentifier("tradition-log-add")
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
            .frame(maxWidth: 700).frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .principal) {
            VStack(spacing: 0) {
                Text("Tradition \(t.sInt("number"))").font(.headline)
                Text(t.sText("topic")).font(.caption).foregroundStyle(Theme.traditions)
            }
        } }
        .sheet(item: $noteSheet) { StepsNoteSheet(kind: .tradition, owner: t, existing: $0.existing) }
        .sheet(item: $logSheet) { StepsLogSheet(config: $0) }
        .accessibilityIdentifier("tradition-page")
    }

    /// The sentence of 1939 the Tradition was later built on, where a step page puts the step's own wording.
    private func seedCard(_ seed: JV?) -> some View {
        let lib = Library.shared
        let b = BookRef(seed)
        let index = b.flatMap { lib.resolve($0) }
        let section = b.flatMap { lib.section($0.sectionId) }
        return VStack(alignment: .leading, spacing: 8) {
            Text("Where it starts, in 1939").font(.caption.weight(.semibold)).foregroundStyle(Theme.traditions).textCase(.uppercase)
            Text(seed?.sText("seedText") ?? "The 1939 book does not speak to this one. It was written before there were groups for it to be about.")
                .font(Theme.bookFont(size: 19, serif: true)).italic()
                .accessibilityIdentifier("tradition-seed")
            if let b, let index, let section {
                Button("\(section.title) ›") { router.read(b.sectionId, para: index) }
                    .font(.subheadline.weight(.semibold)).tint(Theme.traditions).accessibilityIdentifier("tradition-seed-open")
            }
            if let why = seed?.sText("why"), !why.isEmpty { Text(why).font(.footnote).foregroundStyle(.secondary) }
            Divider()
            Text("The wording is not printed here. The Traditions were written in 1946 and are not in the 1939 edition this app carries. What follows is ours, and the passages are the book’s.")
                .font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("tradition-wording")
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .leading) { Rectangle().fill(Theme.traditions).frame(width: 4) }
        .background(Theme.traditions.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
    }
}

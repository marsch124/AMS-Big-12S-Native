import SwiftUI

// LANE: steps — the questions of a step or a Tradition. One list for both twelves: answered again rather than over,
// history kept, put away without losing the answers, and the reader's own questions added.

struct StepsQuestionsSection: View {
    let kind: StepsOwnerKind
    let owner: JV
    @EnvironmentObject var store: Store
    @State private var noteSheet: NoteTarget?
    @State private var textSheet: StepsTextConfig?
    @State private var earlierOpen: Set<String> = []
    @State private var showHidden = false
    @State private var deleting: StepQuestion?

    struct NoteTarget: Identifiable { let id = UUID(); let question: StepQuestion; let existing: Rec? }

    private var color: Color { kind == .step ? Theme.steps : Theme.traditions }
    private var ownerId: String { owner.sText("id") }

    var body: some View {
        let qs = StepsLogic.questions(owner, store: store)
        let hidden = StepsLogic.questions(owner, store: store, hidden: true)
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(qs.enumerated()), id: \.element.id) { index, q in
                question(q, number: index + 1)
            }
            HStack(spacing: 8) {
                StepsChip(label: "Add a question of your own", color: color, symbol: "plus") {
                    textSheet = StepsTextConfig(
                        title: "A question of your own",
                        hint: kind == .step ? "However your sponsor puts it, or whatever you want to come back to on this step."
                                            : "However it comes up in your group, or whatever you want to come back to on this one.",
                        placeholder: "What am I still not willing to look at?",
                        onSave: { text in
                            if StepsLogic.addQuestion(ownerId, text, store: store) != nil { store.showToast("Question added", action: "") }
                        })
                }.accessibilityIdentifier("steps-add-question")
                if !hidden.isEmpty {
                    StepsChip(label: showHidden ? "Hide those" : "\(hidden.count) put away", color: .secondary) { showHidden.toggle() }
                        .accessibilityIdentifier("steps-show-hidden")
                }
            }
            if showHidden && !hidden.isEmpty {
                ForEach(hidden) { q in
                    HStack(alignment: .top) {
                        Text(q.text).font(.footnote).foregroundStyle(.secondary)
                        Spacer(minLength: 8)
                        StepsChip(label: "Bring back", color: color) {
                            StepsLogic.setHidden(q.id, false, store: store)
                            store.showToast("Back on the list", action: "")
                        }.accessibilityIdentifier("steps-bring-back-\(q.id)")
                    }
                }
            }
        }
        .sheet(item: $noteSheet) { t in StepsNoteSheet(kind: kind, owner: owner, existing: t.existing, question: t.question) }
        .sheet(item: $textSheet) { StepsTextSheet(config: $0, color: color) }
        .confirmationDialog("Delete this question? Answers written against it are kept.", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if let q = deleting { StepsLogic.deleteQuestion(ownerId, q.id, store: store); store.showToast("Question deleted", action: "") }
                deleting = nil
            }
            Button("Cancel", role: .cancel) { deleting = nil }
        }
    }

    private func question(_ q: StepQuestion, number: Int) -> some View {
        let answers = StepsLogic.answers(kind.key, ownerId, q.id, store: store)
        let older = Array(answers.dropFirst())
        return Card(edge: color) {
            HStack(alignment: .top, spacing: 8) {
                Text("\(number)").font(.subheadline.weight(.bold)).foregroundStyle(color).frame(minWidth: 18)
                VStack(alignment: .leading, spacing: 2) {
                    Text(q.text).font(.body)
                    if q.own { Text("yours").font(.caption2.weight(.semibold)).foregroundStyle(color) }
                }
            }
            if let latest = answers.first { answerBlock(latest, earlier: false) }
            if earlierOpen.contains(q.id) { ForEach(older) { answerBlock($0, earlier: true) } }
            StepsFlow {
                StepsChip(label: answers.isEmpty ? "Answer" : "Answer again", on: answers.isEmpty, color: color) {
                    noteSheet = NoteTarget(question: q, existing: nil)
                }.accessibilityIdentifier("steps-answer-\(q.id)")
                if let latest = answers.first {
                    StepsChip(label: "Edit latest", color: color) { noteSheet = NoteTarget(question: q, existing: latest) }
                        .accessibilityIdentifier("steps-edit-answer-\(q.id)")
                }
                if !older.isEmpty {
                    StepsChip(label: earlierOpen.contains(q.id) ? "Hide earlier" : "\(older.count) earlier", on: earlierOpen.contains(q.id), color: color) {
                        if earlierOpen.contains(q.id) { earlierOpen.remove(q.id) } else { earlierOpen.insert(q.id) }
                    }.accessibilityIdentifier("steps-earlier-\(q.id)")
                }
                StepsChip(label: q.own ? "Delete" : "Put away", color: .secondary) {
                    if q.own { deleting = q } else {
                        StepsLogic.setHidden(q.id, true, store: store)
                        store.showToast("Put away — answers kept", action: "")
                    }
                }.accessibilityIdentifier("steps-put-away-\(q.id)")
            }
        }
    }

    private func answerBlock(_ a: Rec, earlier: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(StepsLogic.dateTime(a.s("createdAt")) + (earlier ? " · earlier" : "")).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            FoldingText(text: a.s("body"))
        }
        .padding(8).frame(maxWidth: .infinity, alignment: .leading)
        .background(color.opacity(earlier ? 0.05 : 0.10), in: RoundedRectangle(cornerRadius: 8))
    }
}

/// Long words fold to a few lines, with a "Show all" only where it is needed.
struct FoldingText: View {
    let text: String
    @State private var open = false
    var body: some View {
        let long = text.count > 240 || text.filter({ $0 == "\n" }).count > 4
        Text(text).font(.body).lineLimit(long && !open ? 4 : nil)
        if long { Button(open ? "Show less" : "Show all") { open.toggle() }.font(.caption.weight(.semibold)).tint(Theme.steps) }
    }
}

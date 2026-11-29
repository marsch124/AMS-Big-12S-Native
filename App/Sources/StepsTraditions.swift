import SwiftUI

// LANE: steps — the Traditions' log ("where one of the twelve held, or did not"): one card for two screens, and the bare sheet
// it is written in. One shared list rather than twelve; "did not hold" is as welcome as "held".

struct StepsLogCard: View {
    let row: Rec
    var withWhich: Bool
    let onOpen: () -> Void
    var body: some View {
        let t = Library.shared.tradition(row.s("traditionId"))
        let missed = row["held"]?.bool == false
        Button(action: onOpen) {
            Card(edge: missed ? .secondary : Theme.traditions) {
                HStack(alignment: .firstTextBaseline) {
                    if withWhich, let t {
                        Text("\(t.sInt("number")). \(t.sText("topic"))").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.traditions)
                    }
                    Text(StepsLogic.meetingDay(row.s("on"))).font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Text(missed ? "Did not hold" : "Held").font(.caption.weight(.semibold)).foregroundStyle(missed ? Color.secondary : Theme.traditions)
                }
                Text(row.s("what")).font(.body).foregroundStyle(.primary)
                if !row.s("learned").isEmpty { Text(row.s("learned")).font(.subheadline).foregroundStyle(.secondary) }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("tradlog-card-\(row.id)")
    }
}

struct StepsLogConfig: Identifiable {
    let id = UUID()
    var existing: Rec?
    var preset: String?
}

struct StepsLogSheet: View {
    let config: StepsLogConfig
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var which = ""
    @State private var day = Date()
    @State private var held = true
    @State private var what = ""
    @State private var learned = ""
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section { Text("A meeting, a business meeting, a conversation — where one of the twelve held, or did not. Both are worth writing down.").font(.subheadline).foregroundStyle(.secondary) }
                Section {
                    Picker("Which one", selection: $which) {
                        ForEach(Library.shared.traditionList.map { ($0.sText("id"), "\($0.sInt("number")). \($0.sText("topic"))") }, id: \.0) { Text($0.1).tag($0.0) }
                    }.accessibilityIdentifier("tradlog-which")
                    DatePicker("When", selection: $day, in: ...Date(), displayedComponents: .date).accessibilityIdentifier("tradlog-when")
                    Picker("", selection: $held) {
                        Text("It held").tag(true); Text("It did not").tag(false)
                    }.pickerStyle(.segmented).accessibilityIdentifier("tradlog-held")
                }
                Section("What happened") {
                    TextField("What actually happened, rather than what it means.", text: $what, axis: .vertical).lineLimit(4...12)
                        .accessibilityIdentifier("tradlog-what")
                }
                Section("What you took from it") {
                    TextField("Optional.", text: $learned, axis: .vertical).lineLimit(3...10).accessibilityIdentifier("tradlog-learned")
                }
                if config.existing != nil {
                    Section { Button("Delete", role: .destructive) { confirmDelete = true }.accessibilityIdentifier("tradlog-delete") }
                }
            }
            .navigationTitle(config.existing == nil ? "Where you saw it" : "This one").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("tradlog-cancel") }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.buttonStyle(.borderedProminent).tint(Theme.traditions).accessibilityIdentifier("tradlog-save")
                }
            }
            .confirmationDialog("Delete this one? It comes off the count as well.", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let e = config.existing { store.remove(.tradlog, e.id, toast: "Deleted") }
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            }
            .onAppear {
                let e = config.existing
                which = e?.sOpt("traditionId") ?? config.preset ?? Library.shared.traditionList.first?.sText("id") ?? ""
                day = e?.sOpt("on").flatMap { Day.date($0) } ?? Date()
                held = e?["held"]?.bool != false
                what = e?.s("what") ?? ""; learned = e?.s("learned") ?? ""
            }
        }
        .presentationDetents([.large])
    }

    private func save() {
        if let err = StepsLogic.saveTradLog(id: config.existing?.id, createdAt: config.existing?.s("createdAt"), traditionId: which, on: Day.iso(day),
                                            held: held, what: what, learned: learned, store: store) {
            store.showToast(err, action: "")
            return
        }
        store.showToast("Written down", action: "")
        dismiss()
    }
}

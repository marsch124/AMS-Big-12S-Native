import SwiftUI

// LANE: steps — copying a step out. The only way what is written leaves the phone (apart from the backup), so the
// reader ticks what goes and sees the whole text before anything is copied.

/// The ticks stay while the app is open — except "held back", which starts off every single time.
@MainActor
final class StepsShareChoices: ObservableObject {
    static let shared = StepsShareChoices()
    @Published var options = CopyOptions()
}

struct StepsShareSheet: View {
    let step: JV
    @EnvironmentObject var store: Store
    @ObservedObject private var choices = StepsShareChoices.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let text = StepsLogic.stepAsText(step, choices.options, store: store)
        let progress = StepsLogic.stepProgress(step, store: store)
        let priv = StepsLogic.privateFields(step)
        NavigationStack {
            Form {
                Section {
                    Toggle("Your answers to the questions", isOn: $choices.options.answers).accessibilityIdentifier("steps-share-answers")
                    Toggle("Your notes on this step", isOn: $choices.options.notes).accessibilityIdentifier("steps-share-notes")
                    Toggle("The work of this step", isOn: $choices.options.work).accessibilityIdentifier("steps-share-work")
                    Toggle("Earlier answers as well as the latest", isOn: $choices.options.everyAnswer).accessibilityIdentifier("steps-share-every")
                    if !priv.isEmpty {
                        Toggle(priv.map(\.label).joined(separator: " and ") + " — folded away on the page", isOn: $choices.options.held)
                            .accessibilityIdentifier("steps-share-held")
                    }
                } header: {
                    Text("Only what you tick goes, and nothing is sent by this app — it is put on the clipboard for you to paste wherever you like.").textCase(nil)
                }
                Section {
                    Text(text).font(.footnote.monospaced()).textSelection(.enabled).accessibilityIdentifier("steps-share-preview")
                } header: { Text("What will be copied") } footer: {
                    Text(progress.total > 0 ? "About \(text.split(whereSeparator: \.isWhitespace).count) words."
                         : "Nothing has been written on this step yet — only its wording would go.")
                }
                Section {
                    Button { copyOut(text, said: "Step \(step.sInt("number")) copied"); dismiss() } label: { Text("Copy").frame(maxWidth: .infinity) }
                        .buttonStyle(MainButtonStyle(color: Theme.steps)).listRowInsets(EdgeInsets()).accessibilityIdentifier("steps-share-copy")
                    ShareLink(item: text, subject: Text("Step \(step.sInt("number"))")) { Label("Share…", systemImage: "square.and.arrow.up") }
                        .tint(Theme.steps).accessibilityIdentifier("steps-share-send")
                }
            }
            .navigationTitle("Step \(step.sInt("number")) · \(step.sText("shortTitle"))").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.accessibilityIdentifier("steps-share-done") } }
            .onAppear { choices.options.held = false }
        }
    }
}

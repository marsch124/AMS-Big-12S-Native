import SwiftUI

// LANE: steps — the Steps list, a step page (wording, explanation, references, questions, notes, its own work),
// the Traditions list and a Tradition page. Spec: docs/spec/lane-steps.md. Stubs until the lane lands.

struct StepsScreen: View {
    var body: some View { ContentUnavailableView("The Twelve Steps", systemImage: "stairs").navigationTitle("Steps") }
}
struct StepScreen: View {
    let stepId: String
    var body: some View { ContentUnavailableView(stepId, systemImage: "stairs") }
}
struct TraditionsScreen: View {
    var body: some View { ContentUnavailableView("The Twelve Traditions", systemImage: "building.columns") }
}
struct TraditionScreen: View {
    let traditionId: String
    var body: some View { ContentUnavailableView(traditionId, systemImage: "building.columns") }
}

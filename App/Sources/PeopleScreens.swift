import SwiftUI

// LANE: people — the craving screen, starting again (bounce), the meeting screen, before we talk (check-in)
// and saying something to someone (message). Spec: docs/spec/lane-people.md. Stubs until the lane lands.

struct CravingScreen: View {
    var body: some View { ContentUnavailableView("I have a craving", systemImage: "lifebuoy") }
}
struct BounceScreen: View {
    var body: some View { ContentUnavailableView("Starting again", systemImage: "arrow.uturn.forward") }
}
struct MeetingScreen: View {
    var body: some View { ContentUnavailableView("Meetings", systemImage: "person.3") }
}
struct CheckinScreen: View {
    let who: String
    var body: some View { ContentUnavailableView("Before we talk", systemImage: "person") }
}
struct MessageScreen: View {
    let who: String?
    var body: some View { ContentUnavailableView("Say something", systemImage: "text.bubble") }
}

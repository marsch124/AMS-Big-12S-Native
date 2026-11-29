import SwiftUI

// LANE people: regular groups (.groups rows) and service commitments (.service rows).
struct GroupsScreen: View {
    var body: some View { ContentUnavailableView("Your groups", systemImage: "person.3") }
}
struct ServiceScreen: View {
    var body: some View { ContentUnavailableView("Service", systemImage: "hands.and.sparkles") }
}

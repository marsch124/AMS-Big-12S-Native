import ActivityKit
import Foundation

/// The Live Activity of an open craving: a timer counting from startedAt.
struct CravingActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var startedAt: Date
    }
}

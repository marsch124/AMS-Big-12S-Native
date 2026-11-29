import Foundation

// LANE system: the Live Activity of an open craving ("so far" on the Lock Screen). Called after every save.
enum CravingLive {
    @MainActor static func sync(_ store: Store) {}
}

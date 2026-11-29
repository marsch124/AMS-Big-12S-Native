import Foundation
import ActivityKit

// LANE system: the Live Activity of an open craving ("so far" on the Lock Screen). Called after every save.
enum CravingLive {
    @MainActor static func sync(_ store: Store) {
        let open = People.openCraving(store.rows(.cravings))
        let running = Activity<CravingActivityAttributes>.activities
        guard let open, let started = ISO.parse(open.s("startedAt")) else {
            for a in running { Task { await a.end(nil, dismissalPolicy: .immediate) } }
            return
        }
        let state = CravingActivityAttributes.ContentState(startedAt: started)
        if running.isEmpty {
            guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
            _ = try? Activity.request(attributes: CravingActivityAttributes(),
                                      content: .init(state: state, staleDate: nil))
        } else {
            for a in running where a.content.state != state { Task { await a.update(.init(state: state, staleDate: nil)) } }
        }
    }
}

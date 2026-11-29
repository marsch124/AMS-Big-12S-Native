import SwiftUI
import EventKit
import EventKitUI

/// Pick 32: Apple's own "new event" sheet, filled in. It needs only the right to add (no reading of the calendar).
struct GroupsCalendarEditor: UIViewControllerRepresentable {
    let group: Rec
    let done: () -> Void

    func makeUIViewController(context: Context) -> EKEventEditViewController {
        let store = EKEventStore()
        let ev = EKEvent(eventStore: store)
        ev.title = group.s("name")
        ev.location = [group.s("place"), group.s("address")].filter { !$0.isEmpty }.joined(separator: ", ")
        ev.notes = group.sOpt("notes")
        let start = Groups.nextOccurrence(group, after: Date()) ?? Date()
        ev.startDate = start
        ev.endDate = start.addingTimeInterval(60 * 60)
        ev.recurrenceRules = [EKRecurrenceRule(recurrenceWith: .weekly, interval: 1, end: nil)]
        if let c = store.defaultCalendarForNewEvents { ev.calendar = c }
        let vc = EKEventEditViewController()
        vc.eventStore = store
        vc.event = ev
        vc.editViewDelegate = context.coordinator
        return vc
    }
    func updateUIViewController(_ vc: EKEventEditViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(done: done) }

    final class Coordinator: NSObject, EKEventEditViewDelegate {
        let done: () -> Void
        init(done: @escaping () -> Void) { self.done = done }
        func eventEditViewController(_ controller: EKEventEditViewController, didCompleteWith action: EKEventEditViewAction) { done() }
    }
}

enum GroupsDirections {
    /// maps://?daddr=<address>&dirflg=d — Apple Maps, route to the door.
    static func url(address: String) -> URL? {
        let a = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !a.isEmpty, let q = a.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else { return nil }
        return URL(string: "maps://?daddr=\(q)&dirflg=d")
    }
}

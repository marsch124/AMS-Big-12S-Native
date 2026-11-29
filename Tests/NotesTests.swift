import XCTest
@testable import AMSBig12S

final class NotesTests: XCTestCase {
    private func note(_ id: String, tag: String = "sponsor", order: Int? = nil, done: Bool = false) -> Rec {
        var r = Rec(["id": .str(id), "body": .str("Note " + id), "tag": .str(tag)])
        if let order { r.set("talkOrder", order) }
        if done { r.set("discussedAt", "2026-11-20T10:00:00.000Z") }
        return r
    }

    func testTalkOrderPutsNumberedFirstThenTheRestInGivenOrder() {
        let l = Notes.ordered([note("a"), note("b", order: 1), note("c", order: 0), note("d")])
        XCTAssertEqual(l.map(\.id), ["c", "b", "a", "d"])
    }

    func testDragRenumbersAndCopyFollowsTheOrder() {
        let start = [note("a"), note("b"), note("c")]
        let moved = Notes.reordered(start, from: IndexSet(integer: 2), to: 0)   // c to the top
        XCTAssertEqual(moved.map(\.id), ["c", "a", "b"])
        XCTAssertEqual(moved.map { $0.i("talkOrder") }, [0, 1, 2])
        let text = MainActor.assumeIsolated { Notes.talkList(moved.reversed(), tag: "sponsor") }
        XCTAssertEqual(text, "To talk about with my sponsor\n\n• Note c\n• Note a\n• Note b")
    }

    func testSpouseTagIsKnown() {
        XCTAssertTrue(Notes.talkTags.contains("spouse"))
        XCTAssertEqual(Notes.tagShort["spouse"], "Spouse")
        XCTAssertTrue(Notes.filterLabels.contains { $0.0 == "spouse" })
        let text = MainActor.assumeIsolated { Notes.talkList([note("a", tag: "spouse")], tag: "spouse") }
        XCTAssertTrue(text.hasPrefix("To talk about with my spouse"))
    }

    @MainActor func testSpouseWaitingCountIgnoresTalkedAboutAndOtherTags() {
        let s = Store.shared
        s.resetForTests()
        s.save(.notes, note("s1", tag: "spouse")); s.save(.notes, note("s2", tag: "spouse", done: true)); s.save(.notes, note("p1", tag: "sponsor"))
        XCTAssertEqual(Notes.waiting(for: "spouse").map(\.id), ["s1"])
        s.resetForTests()
    }

    func testNextGroupOccurrenceAndReminderTime() {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!
        let wed = cal.date(from: DateComponents(year: 2026, month: 11, day: 25, hour: 12))!   // a Wednesday
        let next = Groups.nextOccurrence(weekday: 3, time: "19:00", after: wed, calendar: cal)!   // Tuesday
        XCTAssertEqual(cal.dateComponents([.year, .month, .day, .hour, .minute], from: next), DateComponents(year: 2026, month: 12, day: 1, hour: 19, minute: 0))
        let sameDayLater = Groups.nextOccurrence(weekday: 4, time: "19:00", after: wed, calendar: cal)!
        XCTAssertEqual(cal.component(.day, from: sameDayLater), 25)
        let slot = Groups.reminderSlot(weekday: 3, time: "19:00", remindBefore: 30)!
        XCTAssertEqual([slot.weekday, slot.hour, slot.minute], [3, 18, 30])
        let wrap = Groups.reminderSlot(weekday: 1, time: "00:10", remindBefore: 30)!   // Sunday 00:10 → Saturday 23:40
        XCTAssertEqual([wrap.weekday, wrap.hour, wrap.minute], [7, 23, 40])
        XCTAssertNil(Groups.reminderSlot(weekday: 3, time: "19:00", remindBefore: 0))
        XCTAssertEqual(Groups.reminderBody(name: "Tuesday group", remindBefore: 30), "Tuesday group starts in 30 minutes.")
    }

    func testServiceCurrentFirstThenEarlier() {
        func r(_ id: String, _ from: String, _ until: String?) -> Rec { var x = Rec(["id": .str(id), "from": .str(from)]); x.set("until", until); return x }
        let p = Service.split([r("old", "2024-01-01", "2024-12-31"), r("now", "2026-01-01", nil), r("soon", "2027-01-01", nil)], today: "2026-11-29")
        XCTAssertEqual(p.current.map(\.id), ["now"]); XCTAssertEqual(p.coming.map(\.id), ["soon"]); XCTAssertEqual(p.earlier.map(\.id), ["old"])
    }
}

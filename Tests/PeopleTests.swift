import XCTest
@testable import AMSBig12S

final class PeopleTests: XCTestCase {
    private func crav(_ id: String, start: String, end: String?, outcome: String? = nil, what: String = "") -> Rec {
        Rec(["id": .str(id), "startedAt": .str(start), "endedAt": end.map { .str($0) } ?? .null,
             "outcome": outcome.map { .str($0) } ?? .null, "what": .str(what)])
    }
    private let t0 = "2026-11-20T10:00:00.000Z"
    private let t30 = "2026-11-20T10:30:00.000Z"

    func testSummaryWording() {
        XCTAssertEqual(People.cravingSummaryLine([]), "Nothing written down yet. The first one you sit through is worth having on this list.")
        XCTAssertEqual(People.cravingSummaryLine([crav("a", start: t0, end: nil)]), "This is the first one written down.")
        XCTAssertEqual(People.cravingSummaryLine([crav("a", start: t0, end: t30, outcome: "passed")]),
                       "One written down, and it passed. The longest ran 30 minutes.")
        let two = [crav("a", start: t0, end: t30, outcome: "passed"), crav("b", start: "2026-11-21T10:00:00.000Z", end: "2026-11-21T10:05:00.000Z", outcome: "passed")]
        XCTAssertEqual(People.cravingSummaryLine(two), "2 written down, and every one of them passed. The longest ran 30 minutes.")
        let mixed = two + [crav("c", start: "2026-11-22T10:00:00.000Z", end: "2026-11-22T11:05:00.000Z", outcome: "drank")]
        XCTAssertEqual(People.cravingSummaryLine(mixed), "3 written down, 2 of them passed. The longest ran an hour and 5 minutes.")
    }
    func testDrankIsNeverLeftOut() {
        let s = People.cravingSummary([crav("a", start: t0, end: t30, outcome: "drank")])
        XCTAssertEqual(s.closed, 1); XCTAssertEqual(s.passed, 0)
    }
    func testNewestOpenCravingIsTheOne() {
        let rows = [crav("old", start: t0, end: nil), crav("new", start: "2026-11-25T10:00:00.000Z", end: nil), crav("done", start: "2026-11-26T10:00:00.000Z", end: t30)]
        XCTAssertEqual(People.openCraving(rows)?.id, "new")
    }
    func testLengthWords() {
        XCTAssertEqual(People.length(0), "under a minute"); XCTAssertEqual(People.length(1), "one minute")
        XCTAssertEqual(People.length(60), "an hour"); XCTAssertEqual(People.length(121), "2 hours and one minute")
    }
    func testThreeDaysOfferWindowAndOffSwitch() {
        let now = ISO.parse("2026-11-22T12:00:00.000Z")!
        let drank = crav("d", start: "2026-11-21T10:00:00.000Z", end: "2026-11-21T10:30:00.000Z", outcome: "drank")
        XCTAssertEqual(People.cravingNeedingPlan(cravings: [drank], breaks: [], now: now)?.id, "d")
        // a break linked to it is the off switch
        XCTAssertNil(People.cravingNeedingPlan(cravings: [drank], breaks: [Rec(["id": .str("b"), "cravingId": .str("d"), "on": .str("2026-11-21")])], now: now))
        // an open break stops it too
        XCTAssertNil(People.cravingNeedingPlan(cravings: [drank], breaks: [Rec(["id": .str("b"), "on": .str("2026-11-21"), "closedAt": .null])], now: now))
        // four days on, it has gone of its own accord
        XCTAssertNil(People.cravingNeedingPlan(cravings: [drank], breaks: [], now: ISO.parse("2026-11-25T12:00:00.000Z")!))
    }
    func testBreathTicksAndTurns() {
        var b = People.Breath()
        var turns = 0
        for _ in 0..<14 { if b.tick() { turns += 1 } }   // one whole cycle: 4 + 4 + 6
        XCTAssertEqual(turns, 3); XCTAssertEqual(b.cycles, 1); XCTAssertEqual(b.id, "in"); XCTAssertEqual(b.left, 4)
        XCTAssertEqual(b.note, "1 breath so far")
    }
    func testBounceDayAndPlural() {
        XCTAssertEqual(People.breakDay(on: Day.iso()), 1)
        XCTAssertEqual(People.agoText(1), "1 day ago"); XCTAssertEqual(People.agoText(3), "3 days ago")
        XCTAssertEqual(People.bouncePlan.count, 3); XCTAssertEqual(People.bouncePlan[0].tasks.first?.id, "doctor")
    }
    func testBounceTickAndText() {
        var row = Rec(["id": .str("b"), "on": .str("2026-11-20"), "what": .str("It happened.")])
        row = People.toggled(row, day: 1, task: "tell")
        XCTAssertTrue(People.isDone(row, day: 1, task: "tell"))
        row = People.withNote(row, day: 2, note: "  kept  ")
        let text = People.breakAsText(row, craving: nil, now: ISO.parse("2026-11-22T12:00:00.000Z")!)
        XCTAssertTrue(text.contains("[x] Tell your sponsor. Today, not tomorrow."))
        XCTAssertTrue(text.contains("[ ] Eat something. Drink water. Sleep if you can."))
        XCTAssertTrue(text.contains("\nkept\n"))
        row = People.toggled(row, day: 1, task: "tell")
        XCTAssertFalse(People.isDone(row, day: 1, task: "tell"))
    }
    func testCheckinMergeKeepsWhatWasThere() {
        let first = People.merged(nil, who: "sponsor", on: "2026-11-20", values: ["abstinent": "yes"])
        let second = People.merged(first, who: "sponsor", on: "2026-11-20", values: ["feeling": "tired"])
        XCTAssertEqual(People.value(second, "abstinent"), "yes"); XCTAssertEqual(People.value(second, "feeling"), "tired")
        XCTAssertEqual(second.id, first.id)
        XCTAssertFalse(People.checkinIsEmpty(second)); XCTAssertTrue(People.checkinIsEmpty(People.merged(nil, who: "sponsor", on: "x")))
    }
    func testCheckinCopyCountsWhatIsUnanswered() {
        let row = People.merged(nil, who: "sponsee", on: "2026-11-20", values: ["abstinent": "unknown"], notes: "Spoke well")
        let text = People.checkinAsText("sponsee", on: "2026-11-20", row: row, now: ISO.parse("2026-11-22T12:00:00.000Z")!)
        XCTAssertTrue(text.contains("Is he abstinent?\nDon\u{2019}t know"))
        XCTAssertTrue(text.contains("4 questions not answered yet."))
        XCTAssertTrue(text.contains("Notes from the meeting\nSpoke well"))
        XCTAssertEqual(People.checkinGist("sponsee", row), "Is he abstinent? Don\u{2019}t know \u{00B7} notes from the meeting")
    }
    func testMeetingSummaryAndPlaces() {
        let now = ISO.parse("2026-11-29T12:00:00.000Z")!
        func m(_ id: String, _ on: String, _ w: String, shared: Bool = false) -> Rec { Rec(["id": .str(id), "on": .str(on), "where": .str(w), "shared": .bool(shared), "createdAt": .str(on)]) }
        let rows = [m("1", "2026-11-24", "Kolpinghaus", shared: true), m("2", "2026-10-01", "kolpinghaus"), m("3", "2026-11-17", "Online")]
        XCTAssertEqual(People.meetingSummaryLine(rows, now: now), "3 written down, 2 in the last thirty days. You spoke at one of them.")
        XCTAssertEqual(People.meetingSummaryLine([], now: now), "Nothing written down yet. Nobody remembers in March how many they got to in January.")
        XCTAssertEqual(People.usualPlaces(rows), ["Kolpinghaus", "Online"])
        XCTAssertEqual(People.meetingStateLine(rows, now: now), "The last was 5 days ago")
    }
    func testMessageRecordNeverStoresEmptyAndKeepsTheDoor() {
        XCTAssertNil(People.messageRecord(who: "sponsor", text: "  \n", how: "copied"))
        let r = People.messageRecord(who: "spouse", text: " Hello ", how: "text")!
        XCTAssertEqual(r.s("text"), "Hello"); XCTAssertEqual(r.s("how"), "text"); XCTAssertEqual(People.howText("text"), "By text")
        XCTAssertEqual(People.messageSummaryLine([]), "Nothing sent from here yet.")
    }
    func testOpenersAndSmsLink() {
        XCTAssertEqual(People.appendOpener("", "Just checking in."), "Just checking in. ")
        XCTAssertEqual(People.appendOpener("Hello  \n", "Just checking in."), "Hello\nJust checking in. ")
        XCTAssertEqual(People.appendSent("new", "old"), "new\nold")
        XCTAssertEqual(People.smsHref(phone: "+43 (660) 12 34", text: "a b"), "sms:+436601234?body=a%20b")
    }
    func testDraftStaysOnThisDeviceOnly() {
        let d = UserDefaults(suiteName: "people-tests")!; d.removePersistentDomain(forName: "people-tests")
        XCTAssertNil(People.loadDraft(d))
        People.saveDraft(who: "sponsee", text: "half a thought", d)
        XCTAssertEqual(People.loadDraft(d)?.text, "half a thought"); XCTAssertEqual(People.loadDraft(d)?.who, "sponsee")
        People.saveDraft(who: "sponsee", text: "   ", d)
        XCTAssertNil(People.loadDraft(d))
    }
}

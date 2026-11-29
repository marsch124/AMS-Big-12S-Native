import XCTest
@testable import AMSBig12S

final class AppTests: XCTestCase {
    private func date(_ y: Int, _ m: Int, _ d: Int) -> Date { Calendar.current.date(from: DateComponents(year: y, month: m, day: d, hour: 12))! }

    func testMonthDueLogic() {
        let nov = date(2026, 11, 29)
        XCTAssertEqual(MonthlyReport.monthKey(nov), "2026-11")
        XCTAssertTrue(MonthlyReport.isDue(lastDoneMonth: nil, now: nov, hasFolder: true))
        XCTAssertTrue(MonthlyReport.isDue(lastDoneMonth: "2026-10", now: nov, hasFolder: true))
        XCTAssertFalse(MonthlyReport.isDue(lastDoneMonth: "2026-11", now: nov, hasFolder: true))
        XCTAssertFalse(MonthlyReport.isDue(lastDoneMonth: nil, now: nov, hasFolder: false))
        XCTAssertTrue(MonthlyReport.isDue(lastDoneMonth: "2026-12", now: date(2027, 1, 1), hasFolder: true))
        XCTAssertEqual(MonthlyReport.fileName(nov), "Big 12S \u{2014} November 2026.pdf")
    }

    @MainActor func testPDFSectionOrderAndContent() {
        var d = BigData()
        d.lists["notes"] = [Rec(["id": .str("n1"), "body": .str("Ask Sam"), "tag": .str("sponsor"), "createdAt": .str("2026-11-02T10:00:00.000Z")]),
                            Rec(["id": .str("n2"), "body": .str("A thought"), "createdAt": .str("2026-11-03T10:00:00.000Z")])]
        d.lists["cravings"] = [
            Rec(["id": .str("c1"), "startedAt": .str("2026-11-05T10:00:00.000Z"), "endedAt": .str("2026-11-05T10:20:00.000Z"), "outcome": .str("passed")]),
            Rec(["id": .str("c2"), "startedAt": .str("2026-11-06T10:00:00.000Z"), "endedAt": .str("2026-11-06T11:05:00.000Z"), "outcome": .str("drank")])]
        d.lists["meetings"] = [Rec(["id": .str("m1"), "on": .str("2026-11-04"), "where": .str("Thursday group"), "shared": .bool(true)])]
        d.lists["gratitude"] = [Rec(["id": .str("g1"), "on": .str("2026-11-07"), "lines": .arr([.str("Coffee"), .str("Sleep")])])]
        let secs = MonthlyReport.sections(d)
        XCTAssertEqual(secs.map(\.title), MonthlyReport.sectionTitles)
        XCTAssertEqual(secs[0].blocks.first, MonthlyBlock(style: .sub, text: "For my sponsor"))
        let c = secs[2].blocks.map(\.text)
        XCTAssertEqual(c.count, 2)
        XCTAssertTrue(c[0].hasSuffix("an hour and 5 minutes \u{00B7} I drank"))   // newest first, the one that did not pass is there
        XCTAssertTrue(c[1].hasSuffix("20 minutes \u{00B7} it passed"))
        XCTAssertTrue(secs[3].blocks[0].text.hasSuffix("Thursday group \u{00B7} shared"))
        XCTAssertEqual(secs[5].blocks.last?.text, "Coffee\nSleep")
        XCTAssertEqual(secs[6].blocks.first?.text, "Nothing written down.")
        XCTAssertFalse(MonthlyPDF.render(d).isEmpty)
    }

    func testWelcomeGate() {
        XCTAssertTrue(Onboarding.shouldShow(seen: false, isTestRun: false, args: []))
        XCTAssertFalse(Onboarding.shouldShow(seen: true, isTestRun: false, args: []))
        XCTAssertFalse(Onboarding.shouldShow(seen: false, isTestRun: true, args: []))
        XCTAssertTrue(Onboarding.shouldShow(seen: false, isTestRun: true, args: ["-welcome"]))
    }
}

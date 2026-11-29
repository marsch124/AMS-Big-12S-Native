import XCTest
@testable import AMSBig12S

final class CravingTests: XCTestCase {
    private func crav(_ h: Int) -> Rec {
        var c = Calendar.current; c.timeZone = .current
        let d = c.date(from: DateComponents(year: 2026, month: 11, day: 20, hour: h, minute: 10))!
        return Rec(["id": .str("c\(h)"), "startedAt": .str(ISO.string(d)), "endedAt": .null, "outcome": .null, "what": .str("")])
    }
    func testChartBucketsByTimeOfDay() {
        let b = CravingRules.timeOfDay([crav(3), crav(23), crav(6), crav(11), crav(12), crav(17), crav(18), crav(21)])
        XCTAssertEqual(b.map(\.name), ["Morning", "Afternoon", "Evening", "Night"])
        XCTAssertEqual(b.map(\.count), [2, 2, 2, 2])
    }
    func testChartOnlyFromThree() {
        XCTAssertFalse(CravingRules.showsChart([crav(3), crav(4)]))
        XCTAssertTrue(CravingRules.showsChart([crav(3), crav(4), crav(9)]))
    }
    func testOneGratitudeRowPerDay() {
        var rows: [Rec] = []
        let a = CravingRules.settingLine(rows, on: "2026-11-29", index: 0, to: "Coffee")
        rows = [a]
        let b = CravingRules.settingLine(rows, on: "2026-11-29", index: 2, to: "A walk")
        XCTAssertEqual(b.id, a.id)
        XCTAssertEqual(b.s("on"), "2026-11-29")
        XCTAssertEqual(CravingRules.lines(b), ["Coffee", "", "A walk"])
        XCTAssertEqual(CravingRules.writtenCount([b], on: "2026-11-29"), 2)
        XCTAssertEqual(CravingRules.writtenCount([b], on: "2026-11-28"), 0)
    }
    func testReminderIdAndTime() {
        XCTAssertEqual(CravingRules.reminderId, "rem.craving")
        XCTAssertEqual(CravingRules.reminderRoute, "big12s://craving")
        let t = Date(timeIntervalSince1970: 1_000_000)
        XCTAssertEqual(CravingRules.reminderDate(start: t).timeIntervalSince(t), 1200)
    }
    func testFaceTimeUsesStrippedNumber() {
        XCTAssertEqual(CravingRules.faceTimeURL("+43 660 123-4567")?.absoluteString, "facetime://+436601234567")
        XCTAssertNil(CravingRules.faceTimeURL(" "))
    }
    func testTapsOnlyAtInAndOut() {
        XCTAssertNotNil(CravingRules.tapIntensity("in")); XCTAssertNil(CravingRules.tapIntensity("hold"))
        XCTAssertLessThan(CravingRules.tapIntensity("out")!, CravingRules.tapIntensity("in")!)
    }
}

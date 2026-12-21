import XCTest
@testable import AMSBig12S

final class WalkGlanceTests: XCTestCase {
    private func row(_ day: String, _ lines: [String]) -> Rec {
        var r = Rec(["id": .str("grat-" + day), "on": .str(day)]); r.set("lines", lines); return r
    }

    func testFileFromThreeGoodThings() throws {
        let rows = [row("2026-12-21", ["a", "b", ""]), row("2026-12-20", ["a", "b", "c"]), row("2026-12-17", ["a", "", ""])]
        let f = WalkGlance.make(gratitude: rows, passageTitle: "Chapter 5", today: "2026-12-21", now: Date(timeIntervalSince1970: 0))
        XCTAssertEqual(f.tile, "big12s")
        XCTAssertEqual(f.figure, "2 of 3")
        XCTAssertFalse(f.doneToday)
        XCTAssertFalse(f.needsYou)
        XCTAssertEqual(f.week, [0, 0, 1, 0, 0, 3, 2])
        XCTAssertEqual(f.details, ["Three good things: 2 of 3 written", "Today's passage: Chapter 5"])
        let done = WalkGlance.make(gratitude: [row("2026-12-21", ["a", "b", "c"])], passageTitle: nil, today: "2026-12-21")
        XCTAssertTrue(done.doneToday)
        XCTAssertEqual(done.details, ["Three good things: all three written"])
        let json = String(data: try JSONEncoder().encode(done), encoding: .utf8) ?? ""
        XCTAssertFalse(json.contains("trend")); XCTAssertTrue(json.contains("\"day\":\"2026-12-21\""))
    }
}

import XCTest
@testable import AMSBig12S

final class SystemTests: XCTestCase {
    func testQuickActionMapsToCravingLink() {
        XCTAssertEqual(SystemShared.link(forQuickAction: SystemShared.quickActionCraving)?.absoluteString, "big12s://craving")
        XCTAssertNil(SystemShared.link(forQuickAction: "other"))
    }
}

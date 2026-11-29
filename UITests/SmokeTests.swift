import XCTest

final class SmokeTests: XCTestCase {
    func testTabsOpen() {
        let app = XCUIApplication(); app.launchArguments = ["-uiTesting", "-sample"]; app.launch()
        XCTAssertTrue(app.buttons["tile-read"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["home-craving"].exists)
    }
}

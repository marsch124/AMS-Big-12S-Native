import XCTest
@testable import AMSBig12S

/// 3.3: the All keys window.
final class Keys33Tests: XCTestCase {
    func testTheKeyCardsHaveNoKeyOrIdTwice() {
        let lines = AllKeysList.cards.flatMap(\.lines)
        XCTAssertEqual(Set(lines.map(\.id)).count, lines.count)
        XCTAssertEqual(Set(lines.map(\.key)).count, lines.count)
        XCTAssertTrue(lines.contains { $0.title == "Show all keys" && $0.key == "⇧⌘?" })
    }
}

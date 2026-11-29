import XCTest
@testable import AMSBig12S

final class ReaderTests: XCTestCase {
    private var sectionWithText: (id: String, para: Int, text: String)? {
        for s in Library.shared.sections { if let i = s.paragraphs.firstIndex(where: { $0.utf16.count > 40 }) { return (s.id, i, s.paragraphs[i]) } }
        return nil
    }

    func testHighlightRangeStoredAndResolved() throws {
        let h = try XCTUnwrap(sectionWithText)
        let row = ReaderLogic.makeHighlight(sectionId: h.id, para: h.para, start: 5, length: 20, color: "green", paragraph: h.text)
        let r = ReaderLogic.resolved([row], sectionId: h.id)
        XCTAssertEqual(r.count, 1)
        XCTAssertEqual(r[0].para, h.para); XCTAssertEqual(r[0].start, 5); XCTAssertEqual(r[0].length, 20); XCTAssertEqual(r[0].color, "green")
        XCTAssertEqual(ReaderLogic.text(of: r[0], sectionId: h.id), (h.text as NSString).substring(with: NSRange(location: 5, length: 20)))
        // A range past the paragraph's end is left out, and an unknown colour becomes yellow.
        let bad = ReaderLogic.makeHighlight(sectionId: h.id, para: h.para, start: 5, length: 9999, color: "red", paragraph: h.text)
        XCTAssertTrue(ReaderLogic.resolved([bad], sectionId: h.id).isEmpty)
        XCTAssertEqual(bad.s("color"), "yellow")
    }

    func testHighlightMapsToPageAndBack() {
        let page = Page(text: NSAttributedString(string: "abcdefghij"), firstPara: 3, lastPara: 3, paraStarts: [3: 0],
                        segments: [.init(para: 3, pageLoc: 2, paraLoc: 10, length: 8)])
        XCTAssertEqual(page.pageRange(para: 3, start: 12, length: 3), NSRange(location: 4, length: 3))
        XCTAssertNil(page.pageRange(para: 3, start: 0, length: 5))
        let sel = page.paraSelection(NSRange(location: 3, length: 4))
        XCTAssertEqual(sel?.para, 3); XCTAssertEqual(sel?.start, 11); XCTAssertEqual(sel?.length, 4)
    }

    func testStoriesReadToggle() {
        var list: [String] = []
        list = ReaderLogic.toggled("hindsight", in: list)
        XCTAssertTrue(ReaderLogic.isRead("hindsight", in: list))
        list = ReaderLogic.toggled("lone-endeavor", in: list)
        list = ReaderLogic.toggled("hindsight", in: list)
        XCTAssertEqual(list, ["lone-endeavor"])
    }

    func testCombinedSearchFindsNotesAndBook() throws {
        let h = try XCTUnwrap(sectionWithText)
        let word = h.text.split(separator: " ").first { $0.count > 5 }.map(String.init) ?? "alcohol"
        let n1 = Rec(["id": .str("n1"), "body": .str("About \(word.uppercased()) today"), "_mt": .num(5)])
        let n2 = Rec(["id": .str("n2"), "body": .str("Something else"), "_mt": .num(9)])
        let r = ReaderLogic.combinedSearch(word, notes: [n1, n2], lib: .shared)
        XCTAssertEqual(r.notes.map(\.id), ["n1"])
        XCTAssertFalse(r.hits.isEmpty)
        XCTAssertTrue(ReaderLogic.combinedSearch("a", notes: [n1], lib: .shared).isEmpty)
    }

    func testSpreadsAndPageColour() {
        XCTAssertEqual(ReaderLogic.pagesPerSpread(width: 1000, height: 700), 2)
        XCTAssertEqual(ReaderLogic.pagesPerSpread(width: 1000, height: 1200), 1)
        XCTAssertEqual(ReaderLogic.spreadCount(pages: 5, perSpread: 2), 3)
        XCTAssertEqual(ReaderLogic.progressText(spread: 1, pages: 5, perSpread: 2), "Pages 3–4 of 5")
        XCTAssertEqual(ReaderLogic.pageColour("paper"), .paper)
        XCTAssertEqual(ReaderLogic.pageColour(""), .follow)
        XCTAssertTrue(ReaderLogic.cardText(String(repeating: "word ", count: 300)).hasSuffix("…"))
    }
}

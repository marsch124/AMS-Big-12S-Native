import XCTest
@testable import AMSBig12S

final class ModelTests: XCTestCase {
    func testMergeKeepsNewerRowAndBothSides() {
        var a = BigData(), b = BigData()
        a.lists["notes"] = [Rec(["id": .str("n1"), "body": .str("old"), "_mt": .num(1)]), Rec(["id": .str("n2"), "_mt": .num(1)])]
        b.lists["notes"] = [Rec(["id": .str("n1"), "body": .str("new"), "_mt": .num(2)]), Rec(["id": .str("n3"), "_mt": .num(1)])]
        let m = BigData.merged(a, b)
        XCTAssertEqual(m.rows(.notes).count, 3)
        XCTAssertEqual(m.rows(.notes).first { $0.id == "n1" }?.s("body"), "new")
    }
    func testRemovalBeatsOlderChange() {
        var a = BigData()
        a.lists["notes"] = [Rec(["id": .str("n1"), "_mt": .num(5)])]
        a.removed["notes/n1"] = 10
        XCTAssertTrue(a.rows(.notes).isEmpty)
        a.lists["notes"] = [Rec(["id": .str("n1"), "_mt": .num(11)])]
        XCTAssertEqual(a.rows(.notes).count, 1)
    }
    @MainActor func testWebBackupImportsEveryList() throws {
        let store = Store(root: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let json = """
        {"app":"AMS Big 12S","schema":1,"settings":{"sponsorName":"Sam","theme":"morning"},
         "notes":[{"id":"note-1","body":"x","createdAt":"2026-01-01T00:00:00.000Z","updatedAt":"2026-01-01T00:00:00.000Z"}],
         "cravings":[{"id":"crav-1","startedAt":"2026-01-02T00:00:00.000Z","outcome":"passed"}],
         "tradlog":[{"id":"tlog-1","traditionId":"trad01"}],"visits":["2026-01-01"]}
        """
        let s = try store.importBackup(Data(json.utf8))
        XCTAssertEqual(s.total, 3)
        XCTAssertEqual(store.text("sponsorName"), "Sam")
        XCTAssertEqual(store.data.settings["theme"], nil)
        XCTAssertTrue(store.data.visits.contains("2026-01-01"))
        XCTAssertThrowsError(try store.importBackup(Data("{\"app\":\"Other\"}".utf8)))
    }
    func testReferencesResolveByOpeningWords() {
        let lib = Library(bundle: Bundle(for: Store.self))
        XCTAssertFalse(lib.sections.isEmpty)
        for step in lib.stepList {
            let ref = BookRef(step["text"])!
            XCTAssertNotNil(lib.resolve(ref), "step text \(step["id"]?.string ?? "")")
        }
        XCTAssertNil(lib.resolve(BookRef(sectionId: "ch05", anchor: "words that are not in the book at all")))
    }
}

final class FolderTests: XCTestCase {
    @MainActor func testChoosingAFolderBringsEverythingAlongAndCopiesGoInBU() throws {
        let tmp = FileManager.default.temporaryDirectory
        let store = Store(root: tmp.appendingPathComponent(UUID().uuidString))
        store.save(.notes, Rec(["body": .str("kept")]))
        let folder = tmp.appendingPathComponent("AMS S12 \(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        XCTAssertNil(store.chooseFolder(folder))
        defer { UserDefaults.standard.removeObject(forKey: Store.bookmarkKey) }
        XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent("big12s.json").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent("BU").path))
        XCTAssertEqual(store.rows(.notes).count, 1)
        XCTAssertNotNil(store.saveBackupToFolder())
    }
}

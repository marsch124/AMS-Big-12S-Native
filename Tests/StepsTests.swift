import XCTest
@testable import AMSBig12S

@MainActor
final class StepsTests: XCTestCase {
    private func freshStore() -> Store { Store(root: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)) }
    private var lib: Library { Library.shared }
    private func step(_ n: Int) -> JV { lib.step(String(format: "step%02d", n))! }

    func testEveryWorkKindIsKnownAndABogusOneHidesTheSection() {
        XCTAssertEqual(lib.stepList.count, 12)
        for s in lib.stepList { XCTAssertTrue(StepWorkSection.known(s), s.sText("id")) }
        let bogus = JV.obj(["id": .str("stepX"), "work": .obj(["kind": .str("made-up")])])
        XCTAssertFalse(StepWorkSection.known(bogus))
    }

    func testProgressCountsNotesAnswersAndWorkRowsTogether() {
        let store = freshStore(); let s = step(1)
        XCTAssertEqual(StepsLogic.stepProgress(s, store: store).total, 0)
        XCTAssertEqual(StepsLogic.progressLine(StepsLogic.stepProgress(s, store: store)), "")
        store.save(.notes, Rec(["stepId": .str("step01"), "body": .str("a note"), "createdAt": .str("2026-03-01T10:00:00.000Z")]))
        store.save(.notes, Rec(["stepId": .str("step01"), "questionId": .str("s1-q1"), "body": .str("an answer"), "createdAt": .str("2026-03-02T10:00:00.000Z")]))
        store.save(.notes, Rec(["stepId": .str("step01"), "questionId": .str("s1-q1"), "body": .str("answered again"), "createdAt": .str("2026-03-03T10:00:00.000Z")]))
        store.save(.inventory, Rec(["stepId": .str("step01"), "tableId": .str("powerless"), "values": .obj(["text": .str("x")])]))
        let p = StepsLogic.stepProgress(s, store: store)
        XCTAssertEqual(p.notes, 1); XCTAssertEqual(p.answered, 1); XCTAssertEqual(p.work, 1); XCTAssertEqual(p.total, 3)
        XCTAssertEqual(StepsLogic.progressLine(p), "1 of 8 answered · 1 note · 1 item")
        // Hiding the answered question takes it off the count and puts it back again, answers kept.
        StepsLogic.setHidden("s1-q1", true, store: store)
        XCTAssertEqual(StepsLogic.stepProgress(s, store: store).answered, 0)
        XCTAssertEqual(StepsLogic.stepProgress(s, store: store).questions, 7)
        StepsLogic.setHidden("s1-q1", false, store: store)
        XCTAssertEqual(StepsLogic.stepProgress(s, store: store).answered, 1)
        XCTAssertEqual(StepsLogic.answers("stepId", "step01", "s1-q1", store: store).first?.s("body"), "answered again")
    }

    func testStepNineCountsOnlyWhatItHasWrittenOnStepEightsNames() {
        let store = freshStore()
        store.save(.inventory, Rec(["id": .str("a"), "stepId": .str("step08"), "tableId": .str("amends-list"), "values": .obj(["who": .str("A")])]))
        store.save(.inventory, Rec(["id": .str("b"), "stepId": .str("step08"), "tableId": .str("amends-list"), "values": .obj(["who": .str("B")])]))
        XCTAssertEqual(StepsLogic.workCount(step(8), store: store), 2)
        XCTAssertEqual(StepsLogic.workCount(step(9), store: store), 0)
        StepsLogic.saveNineForTest(store: store, id: "a", state: "made")
        XCTAssertEqual(StepsLogic.workCount(step(9), store: store), 1)
        XCTAssertEqual(StepsLogic.noun(step(9), 1), "amend recorded")
        XCTAssertEqual(StepsLogic.noun(step(9), 2), "amends recorded")
    }

    func testOwnQuestionsCanBeAddedHiddenAndDeletedAndAnswersStay() {
        let store = freshStore(); let s = step(2)
        XCTAssertEqual(StepsLogic.questions(s, store: store).count, 8)
        let q = StepsLogic.addQuestion("step02", "  What now?  ", store: store)!
        XCTAssertNil(StepsLogic.addQuestion("step02", "   ", store: store))
        XCTAssertEqual(StepsLogic.questions(s, store: store).last?.text, "What now?")
        XCTAssertTrue(StepsLogic.questions(s, store: store).last!.own)
        store.save(.notes, Rec(["stepId": .str("step02"), "questionId": .str(q.id), "body": .str("kept")]))
        StepsLogic.deleteQuestion("step02", q.id, store: store)
        XCTAssertEqual(StepsLogic.questions(s, store: store).count, 8)
        XCTAssertEqual(StepsLogic.answers("stepId", "step02", q.id, store: store).count, 1)
    }

    func testStreakCountsBackFromTodayOrYesterday() {
        let today = "2026-05-10"
        XCTAssertEqual(StepsLogic.streak(days: ["2026-05-10", "2026-05-09", "2026-05-08", "2026-05-05"], today: today), 3)
        XCTAssertEqual(StepsLogic.streak(days: ["2026-05-09", "2026-05-08"], today: today), 2)   // today not written yet
        XCTAssertEqual(StepsLogic.streak(days: ["2026-05-07"], today: today), 0)
        XCTAssertEqual(StepsLogic.dailyLine(rows: 0, run: 0), "Nothing written yet.")
        XCTAssertEqual(StepsLogic.dailyLine(rows: 1, run: 1), "1 day running · 1 entry in all")
        XCTAssertEqual(StepsLogic.dailyLine(rows: 4, run: 3), "3 days running · 4 entries in all")
    }

    func testStepSixGroupsTheSameDefectOnceAndWritesNothingUntilTouched() {
        let store = freshStore()
        func inv(_ table: String, _ col: String, _ text: String) {
            store.save(.inventory, Rec(["stepId": .str("step04"), "tableId": .str(table), "values": .obj([col: .str(text)])]))
        }
        inv("resentments", "part", "Selfish, frightened"); inv("conduct", "fault", "  selfish,  Frightened "); inv("conduct", "fault", "Dishonest")
        let defects = StepsLogic.carriedDefects(step(6), store: store)
        XCTAssertEqual(defects.count, 2)                                 // carried whole, never split on the comma
        XCTAssertEqual(defects[0].count, 2); XCTAssertEqual(defects[0].from, ["Resentments", "Conduct"])
        XCTAssertEqual(StepsLogic.workCount(step(6), store: store), 0)
        StepsLogic.saveDefect(step(6), defects[0], state: .some("clinging"), store: store)
        StepsLogic.saveDefect(step(6), StepsLogic.carriedDefects(step(6), store: store)[0], answer: " It costs me less than it should ", store: store)
        let after = StepsLogic.carriedDefects(step(6), store: store)[0]
        XCTAssertEqual(StepsLogic.rowState(after.row!, "step06"), "clinging")
        XCTAssertEqual(after.row?.obj("values")["answer"]?.string, "It costs me less than it should")
        XCTAssertEqual(StepsLogic.workCount(step(6), store: store), 1)
        StepsLogic.saveDefect(step(6), after, state: .some(nil), store: store)    // tapping the lit one clears it
        XCTAssertNil(StepsLogic.rowState(StepsLogic.carriedDefects(step(6), store: store)[0].row!, "step06"))
    }

    func testCarryOverOffersEachNameOnce() {
        let store = freshStore()
        for n in ["Ann", "ann", "Bo"] {
            store.save(.inventory, Rec(["stepId": .str("step04"), "tableId": .str("conduct"), "values": .obj(["whom": .str(n)])]))
        }
        XCTAssertEqual(StepsLogic.carryableNames(step(8)["work"]!, rows: [], store: store), ["Ann", "Bo"])
        let have = Rec(["values": .obj(["who": .str("ANN")])])
        XCTAssertEqual(StepsLogic.carryableNames(step(8)["work"]!, rows: [have], store: store), ["Bo"])
    }

    func testCopyOutTextHasTheAgreedShapeAndKeepsWhatWasHeldBackPrivate() {
        let store = freshStore()
        store.save(.notes, Rec(["stepId": .str("step05"), "questionId": .str("s5-q1"), "body": .str("Line one\nLine two"), "createdAt": .str("2026-03-12T12:00:00.000Z")]))
        store.save(.notes, Rec(["stepId": .str("step05"), "body": .str("A note"), "createdAt": .str("2026-03-13T12:00:00.000Z")]))
        store.save(.inventory, Rec(["stepId": .str("step05"), "tableId": .str("sittings"), "on": .str("2026-03-14"),
                                    "values": .obj(["who": .str("Sam"), "covered": .str("The lot"), "heldBack": .str("One thing")])]))
        var opts = CopyOptions()
        let t = StepsLogic.stepAsText(step(5), opts, store: store, today: "2026-04-01")
        XCTAssertTrue(t.hasPrefix("Step 5 · Told someone\n“"))
        XCTAssertTrue(t.contains("\nQuestions and answers\n———\n1. "))
        XCTAssertTrue(t.contains("   Line one\n   Line two"))
        XCTAssertTrue(t.contains("7 questions not answered yet."))
        XCTAssertTrue(t.contains("\nNotes on this step\n———\n"))
        XCTAssertTrue(t.contains("\nThe work of this step\n———\n"))
        XCTAssertTrue(t.contains("   Who I sat with: Sam"))
        XCTAssertFalse(t.contains("One thing"))                         // held back never goes unless asked for by name
        XCTAssertTrue(t.hasSuffix("Copied from AMS Big 12S on \(StepsLogic.dayText("2026-04-01")).\n"))
        XCTAssertFalse(t.contains("\n\n\n"))
        opts.held = true
        XCTAssertTrue(StepsLogic.stepAsText(step(5), opts, store: store, today: "2026-04-01").contains("   What I held back: One thing"))
        opts.answers = false; opts.notes = false; opts.work = false
        XCTAssertFalse(StepsLogic.stepAsText(step(5), opts, store: store).contains("———"))
        XCTAssertEqual(StepsLogic.privateFields(step(5)).map(\.label), ["What I held back"])
        XCTAssertTrue(StepsLogic.privateFields(step(1)).isEmpty)
    }

    func testCopyOutOfTwoListsTitlesEachListAndStepNineReadsBothSteps() {
        let store = freshStore()
        store.save(.inventory, Rec(["stepId": .str("step01"), "tableId": .str("powerless"), "values": .obj(["text": .str("Lost a weekend")])]))
        store.save(.inventory, Rec(["stepId": .str("step01"), "tableId": .str("unmanageable"), "values": .obj(["text": .str("Bills")])]))
        let t = StepsLogic.stepAsText(step(1), CopyOptions(), store: store)
        XCTAssertTrue(t.contains("Powerless over alcohol\n\n1.\n   Lost a weekend\n"))
        XCTAssertTrue(t.contains("Life unmanageable\n\n1.\n   Bills\n"))
        store.save(.inventory, Rec(["id": .str("a"), "stepId": .str("step08"), "tableId": .str("amends-list"), "values": .obj(["who": .str("Ann"), "harm": .str("Lied"), "outcome": .str("Kind")]),
                                    "states": .obj(["step09": .str("letter")]), "on": .str("2026-03-20")]))
        let n = StepsLogic.stepAsText(step(9), CopyOptions(), store: store)
        XCTAssertTrue(n.contains(StepsLogic.dayText("2026-03-20") + " — Letter sent\n   Who: Ann\n   What the harm was: Lied\n   What happened: Kind"))
    }

    func testTableCopyListsOnlyWhatWasWritten() {
        let store = freshStore()
        store.save(.inventory, Rec(["stepId": .str("step04"), "tableId": .str("fears"), "values": .obj(["fear": .str("Being found out"), "why": .str("")])]))
        XCTAssertEqual(StepsLogic.tableAsText(step(4), "fears", store: store), "Fears\n\n1.\n   What I am afraid of: Being found out")
    }

    func testStepWordingComesFromTheBookWithoutItsNumeral() {
        XCTAssertTrue(StepsLogic.wording(step(1)).hasPrefix("We admitted we were powerless"))
        XCTAssertEqual(StepsLogic.wording(JV.obj(["text": .obj(["sectionId": .str("ch05"), "anchor": .str("no such words at all")])])), "")
    }

    func testTraditionLogRefusesEmptyKeepsMissedAndSummarises() {
        let store = freshStore()
        XCTAssertEqual(StepsLogic.tradLogSummary([]), "Nothing written down yet.")
        XCTAssertEqual(StepsLogic.saveTradLog(id: nil, createdAt: nil, traditionId: "trad01", on: "2026-03-01", held: true, what: "  ", learned: "", store: store),
                       "There is nothing written down.")
        XCTAssertTrue(store.rows(.tradlog).isEmpty)
        XCTAssertNil(StepsLogic.saveTradLog(id: nil, createdAt: nil, traditionId: "trad01", on: "2026-03-01", held: true, what: "Held fine", learned: "", store: store))
        XCTAssertEqual(StepsLogic.tradLogSummary(store.rows(.tradlog)), "One entry, across one of the twelve.")
        XCTAssertNil(StepsLogic.saveTradLog(id: nil, createdAt: nil, traditionId: "trad07", on: "2026-03-05", held: false, what: "Passed the hat for nothing", learned: "x", store: store))
        XCTAssertNil(StepsLogic.saveTradLog(id: nil, createdAt: nil, traditionId: "trad07", on: "2026-03-09", held: false, what: "Again", learned: "", store: store))
        let log = StepsLogic.tradLog(store: store)
        XCTAssertEqual(log.first?.s("on"), "2026-03-09")                  // newest day first
        XCTAssertEqual(log.first?["held"]?.bool, false)                   // "did not hold" is kept as it is
        XCTAssertEqual(StepsLogic.tradLogSummary(log), "3 entries, across 2 of the twelve. 2 of them went the other way.")
        XCTAssertEqual(StepsLogic.tradLog(for: "trad07", store: store).count, 2)
    }

    func testTraditionProgressCountsNotesAnswersAndLogTogether() {
        let store = freshStore(); let t = lib.tradition("trad03")!
        store.save(.notes, Rec(["traditionId": .str("trad03"), "body": .str("n")]))
        store.save(.notes, Rec(["traditionId": .str("trad03"), "questionId": .str("t3-q1"), "body": .str("a")]))
        _ = StepsLogic.saveTradLog(id: nil, createdAt: nil, traditionId: "trad03", on: "2026-03-01", held: true, what: "w", learned: "", store: store)
        let p = StepsLogic.traditionProgress(t, store: store)
        XCTAssertEqual(p.total, 3)
        XCTAssertEqual(StepsLogic.traditionProgressLine(p), "1 of 6 answered · 1 note · 1 seen")
        XCTAssertFalse(Notes.isLoose(store.rows(.notes)[0]))
    }

    func testGroundLineHasFourStates() {
        XCTAssertTrue(StepsLogic.groundLine(live: 1, hasSeed: true).hasPrefix("One more passage behind this one, besides the one above."))
        XCTAssertTrue(StepsLogic.groundLine(live: 2, hasSeed: false).hasPrefix("2 passages the 1939 book gives this one."))
        XCTAssertTrue(StepsLogic.groundLine(live: 0, hasSeed: true).hasPrefix("That passage is all the 1939 book gives this one."))
        XCTAssertEqual(StepsLogic.groundLine(live: 0, hasSeed: false), "The 1939 book does not speak to this one. It was written before there were groups for it to be about.")
    }

    func testEveryTraditionHasOneSeedAndEveryReferenceResolves() {
        for t in lib.traditionList {
            XCTAssertEqual(t.sList("references").filter { $0["seedText"] != nil }.count, 1, t.sText("id"))
            for r in t.sList("references") { XCTAssertNotNil(lib.resolve(BookRef(r)!), t.sText("id")) }
        }
        for s in lib.stepList { for r in s.sList("references") { XCTAssertNotNil(lib.resolve(BookRef(r)!), s.sText("id")) } }
    }
}

extension StepsLogic {
    /// Test helper: step nine writing its status onto a step-eight row, the way the row sheet does.
    static func saveNineForTest(store: Store, id: String, state: String) {
        store.setRowState(id, "step09", state)
    }
}

// MARK: 3.2 — PDF, step 11 passages, timeline

@MainActor
final class StepsExtrasTests: XCTestCase {
    func testStepFourPDFTablesUseTheWorkDefinitionsColumnsAndRowValues() {
        let store = Store(root: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let step = Library.shared.step("step04")!
        store.save(.inventory, Rec(["stepId": .str("step04"), "tableId": .str("resentments"),
                                    "values": .obj(["who": .str("Ann"), "cause": .str(" Said no "), "part": .str("Selfish")])]))
        let t = StepsPDF.tables(step: step, store: store)
        XCTAssertEqual(t.map(\.title), ["Resentments", "Fears", "Conduct"])
        XCTAssertEqual(t[0].columns, ["I'm resentful at", "The cause", "Affects my", "Where I was to blame"])
        XCTAssertEqual(t[0].rows, [["Ann", "Said no", "", "Selfish"]])
        XCTAssertEqual(t[1].columns.count, 2); XCTAssertTrue(t[1].rows.isEmpty)
        XCTAssertEqual(t[2].columns.count, 4)
        XCTAssertGreaterThan(StepsPDF.render(step: step, store: store, date: "29 Nov 2026").count, 500)
    }

    func testStepElevenPrayersResolveToTheBooksOwnParagraphs() {
        let lib = Library.shared
        XCTAssertTrue(lib.paragraph(StepsExtras.step11Morning)?.hasPrefix("On awakening") ?? false)
        XCTAssertTrue(lib.paragraph(StepsExtras.step11Evening)?.hasPrefix("When we retire at night") ?? false)
        XCTAssertNotNil(Reminders.daily.first { $0.id == "rem.step10" })
        XCTAssertNotNil(Reminders.daily.first { $0.id == "rem.step11.morning" })
        XCTAssertNotNil(Reminders.daily.first { $0.id == "rem.step11.evening" })
    }

    func testTimelineIsNewestFirstAndStableOnATie() {
        func a(_ id: String, _ at: String) -> Rec { Rec(["id": .str(id), "createdAt": .str(at), "body": .str(id)]) }
        let out = StepsExtras.timelineOrder([a("a", "2026-03-01T10:00:00.000Z"), a("c", "2026-03-03T10:00:00.000Z"),
                                             a("b", "2026-03-02T10:00:00.000Z"), a("d", "2026-03-03T10:00:00.000Z")])
        XCTAssertEqual(out.map(\.id), ["d", "c", "b", "a"])
    }
}

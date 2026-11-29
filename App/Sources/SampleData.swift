import Foundation

/// Invented rows for screen tests and pictures (`-uiTesting -sample`). Never anyone's real data.
enum SampleData {
    static func make() -> BigData {
        var d = BigData()
        let today = Day.iso()
        func r(_ f: [String: Any?]) -> Rec { var x = Rec(); for (k, v) in f { x.set(k, v) }; x.set("_mt", nowMs()); return x }
        d.lists["notes"] = [
            r(["id": "note-s1", "createdAt": ISO.string(Date().addingTimeInterval(-86_400 * 3)), "sectionId": "ch05", "paraIndex": 6,
               "anchor": "1.We admitted we were powerless", "body": "Ask Sam what 'unmanageable' meant for him.", "tag": "sponsor"]),
            r(["id": "note-s2", "createdAt": ISO.string(Date().addingTimeInterval(-86_400)), "body": "Slept badly, read the Foreword twice.", "tag": ""]),
            r(["id": "note-s3", "createdAt": ISO.string(), "stepId": "step01", "body": "Three times I said 'just one' and meant it.", "tag": ""]),
        ]
        d.lists["bookmarks"] = [r(["id": "bm-s1", "sectionId": "ch02", "paraIndex": 3, "anchor": "", "createdAt": ISO.string()])]
        d.lists["cravings"] = [
            r(["id": "crav-s1", "startedAt": ISO.string(Date().addingTimeInterval(-86_400 * 6)), "endedAt": ISO.string(Date().addingTimeInterval(-86_400 * 6 + 1500)), "outcome": "passed", "what": "After the call"]),
            r(["id": "crav-s2", "startedAt": ISO.string(Date().addingTimeInterval(-86_400 * 2)), "endedAt": ISO.string(Date().addingTimeInterval(-86_400 * 2 + 900)), "outcome": "passed", "what": ""]),
        ]
        d.lists["meetings"] = [r(["id": "meet-s1", "on": Day.shift(today, by: -2), "where": "Thursday group", "shared": true, "what": "Spoke about step one."])]
        d.settings = Rec(["sponsorName": .str("Sam"), "sponsorPhone": .str("+46 70 123 45 67"), "sponseeName": .str("Alex"),
                          "soberSince": .str(Day.shift(today, by: -214)), "_mt": .num(nowMs())])
        d.position = Rec(["sectionId": .str("ch01"), "paraIndex": .num(20), "_mt": .num(nowMs())])
        d.visits = (0..<9).map { Day.shift(today, by: -$0) }.sorted()
        return d
    }
}

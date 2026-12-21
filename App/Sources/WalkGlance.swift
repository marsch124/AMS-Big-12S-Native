import Foundation

/// 3.4: the figure for AMS Walk Through's Board and its "Big 12S — Today" step.
/// One small file, `Documents/Glance/big12s.json`, in Walk Through's iCloud container (contract: Walk Through's `GlanceFile`).
/// The one thing the app counts for a day is "Three good things today" (n of 3), so that is the figure.
/// Gentle on purpose: no streaks, no "missed", nothing about cravings, and it never asks for attention (`needsYou` stays false).
enum WalkGlance {
    static let container = "iCloud.com.schabbauer.AMSWalkThrough"

    struct File: Codable, Equatable {
        var tile = "big12s"
        var figure: String
        var line: String
        var week: [Int]
        var doneToday: Bool
        var needsYou = false
        var details: [String]
        var updated: String
        var day: String
    }

    /// Pure: today's file from the gratitude rows. `passageTitle` is today's passage place (nil = none).
    static func make(gratitude rows: [Rec], passageTitle: String?, today: String, now: Date = Date()) -> File {
        let n = min(3, CravingRules.writtenCount(rows, on: today))
        let week = (0..<7).map { i in min(3, CravingRules.writtenCount(rows, on: Day.shift(today, by: i - 6))) }
        var details = [n >= 3 ? "Three good things: all three written" : "Three good things: \(n) of 3 written"]
        if let p = passageTitle, !p.isEmpty { details.append("Today's passage: \(p)") }
        return File(figure: "\(n) of 3",
                    line: n >= 3 ? "Three good things written" : "Three good things today",
                    week: week, doneToday: n >= 3, details: details,
                    updated: ISO8601DateFormatter().string(from: now), day: today)
    }

    private static var last: File?

    /// Writes the file when the figures changed (quietly nothing without the container, or in a test run).
    @MainActor static func write(_ store: Store) {
        guard !store.isTestRun else { return }
        let title = Library.shared.passage()?["sectionTitle"]?.string
        let f = make(gratitude: store.rows(.gratitude), passageTitle: title, today: Day.iso())
        if var a = last { a.updated = f.updated; if a == f { return } }
        Task.detached(priority: .utility) {
            guard let root = FileManager.default.url(forUbiquityContainerIdentifier: container),
                  let raw = try? JSONEncoder().encode(f) else {
                NSLog("WalkGlance: Walk Through's iCloud container is not available")
                return
            }
            let dir = root.appendingPathComponent("Documents/Glance")
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            do {
                try raw.write(to: dir.appendingPathComponent("big12s.json"), options: .atomic)
                await MainActor.run { last = f }   // remembered only after a successful write
            } catch { NSLog("WalkGlance: could not write big12s.json: \(error.localizedDescription)") }
        }
    }
}

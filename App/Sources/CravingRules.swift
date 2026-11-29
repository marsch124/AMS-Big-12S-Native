import Foundation
import SwiftUI
import UIKit
import Charts

/// Rules of the craving lane (3.2): the time-of-day record, the 20-minute reminder, the breath taps, three lines a day.
enum CravingRules {
    // MARK: When they come (pick 8)

    /// Night 22:00–05:59 · morning 06:00–11:59 · afternoon 12:00–17:59 · evening 18:00–21:59.
    static let periods = ["Morning", "Afternoon", "Evening", "Night"]
    static func period(hour: Int) -> String {
        switch hour {
        case 6..<12: return "Morning"
        case 12..<18: return "Afternoon"
        case 18..<22: return "Evening"
        default: return "Night"
        }
    }
    struct Bucket: Identifiable, Equatable { let name: String; let count: Int; var id: String { name } }
    /// Every craving that has a start counts once, drank or passed alike. Always the four periods, in the day's order.
    static func timeOfDay(_ rows: [Rec], calendar: Calendar = .current) -> [Bucket] {
        var n = [String: Int]()
        for r in rows {
            guard let d = ISO.parse(r.s("startedAt")) else { continue }
            n[period(hour: calendar.component(.hour, from: d)), default: 0] += 1
        }
        return periods.map { Bucket(name: $0, count: n[$0] ?? 0) }
    }
    static let chartMinimum = 3
    static func showsChart(_ rows: [Rec]) -> Bool { rows.filter { ISO.parse($0.s("startedAt")) != nil }.count >= chartMinimum }

    // MARK: Reminder after 20 minutes (pick 7)

    static let reminderId = "rem.craving"
    static let reminderBody = "How did it end? Say it in a word when you can."
    static let reminderRoute = "big12s://craving"
    static let reminderMinutes = 20
    static func reminderDate(start: Date) -> Date { start.addingTimeInterval(Double(reminderMinutes) * 60) }
    static func scheduleReminder(start: Date) {
        Task { await Reminders.once(id: reminderId, at: reminderDate(start: start), body: reminderBody, route: reminderRoute) }
    }
    static func cancelReminder() { Reminders.cancel(reminderId) }

    // MARK: Breath taps (pick 4)

    static let tapsKey = "breathTaps"
    static var tapsOn: Bool { UserDefaults.standard.object(forKey: tapsKey) as? Bool ?? true }
    static func setTaps(_ on: Bool) { UserDefaults.standard.set(on, forKey: tapsKey) }
    /// Only the turns in and out are felt; the hold is left still. Out is the softer one.
    static func tapIntensity(_ phase: String) -> CGFloat? {
        switch phase { case "in": return 0.8; case "out": return 0.35; default: return nil }
    }
    @MainActor static func tap(_ phase: String) {
        guard tapsOn, let k = tapIntensity(phase) else { return }
        let g = UIImpactFeedbackGenerator(style: .soft)
        g.prepare(); g.impactOccurred(intensity: k)
    }

    // MARK: FaceTime (pick 34)

    static func faceTimeURL(_ phone: String) -> URL? {
        let d = People.dialDigits(phone)
        return d.isEmpty ? nil : URL(string: "facetime://" + d)
    }

    // MARK: Three good things (pick 37)

    static let gratitudeColor = Color(red: 0.76, green: 0.56, blue: 0.08)   // warm gold; not the sponsee amber, never teal
    static func gratitudeRow(_ rows: [Rec], on day: String) -> Rec? { rows.first { $0.s("on") == day } }
    static func gratitudeId(_ day: String) -> String { "grat-" + day }
    /// Lines for a day, always three slots, padded with empty ones.
    static func lines(_ row: Rec?) -> [String] {
        var l = row?.strings("lines") ?? []
        while l.count < 3 { l.append("") }
        return Array(l.prefix(3))
    }
    static func writtenCount(_ rows: [Rec], on day: String) -> Int {
        lines(gratitudeRow(rows, on: day)).filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count
    }
    /// Sets one line of the day's single row (creating it when there is none), never a second row for the same day.
    static func settingLine(_ rows: [Rec], on day: String, index: Int, to text: String) -> Rec {
        var r = gratitudeRow(rows, on: day) ?? Rec(["id": .str(gratitudeId(day)), "on": .str(day)])
        var l = lines(r); l[index] = text
        r.set("lines", l)
        return r
    }
}

/// "When they come": a quiet bar chart by time of day. Counts only, no judgement words.
struct CravingTimeChart: View {
    let rows: [Rec]
    var body: some View {
        let data = CravingRules.timeOfDay(rows)
        VStack(alignment: .leading, spacing: 6) {
            Text("When they come").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.craving)
                .accessibilityAddTraits(.isHeader)
            Chart(data) { b in
                BarMark(x: .value("Time of day", b.name), y: .value("Written down", b.count))
                    .foregroundStyle(Theme.craving)
                    .cornerRadius(3)
            }
            .chartXScale(domain: CravingRules.periods)
            .chartYAxis { AxisMarks(values: .automatic(desiredCount: 3)) { AxisGridLine(); AxisValueLabel() } }
            .frame(height: 130)
            .accessibilityIdentifier("craving-time-chart")
            Text(data.map { "\($0.name) \($0.count)" }.joined(separator: " \u{00B7} "))
                .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityIdentifier("craving-when")
    }
}

import Foundation

/// Regular groups (.groups rows): { id, name, weekday 1–7 (1 = Sunday), time "HH:mm", place, address, remindBefore (0/15/30/60), notes }.
enum Groups {
    static let remindChoices = [0, 15, 30, 60]
    static let weekdays = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

    static func weekdayName(_ w: Int) -> String { weekdays[min(max(w, 1), 7) - 1] }
    static func remindText(_ minutes: Int) -> String {
        switch minutes { case 0: return "No reminder"; case 60: return "A reminder an hour before"; default: return "A reminder \(minutes) minutes before" }
    }
    static func parseTime(_ s: String) -> (hour: Int, minute: Int)? {
        let p = s.split(separator: ":").compactMap { Int($0) }
        guard p.count == 2, (0...23).contains(p[0]), (0...59).contains(p[1]) else { return nil }
        return (p[0], p[1])
    }
    static func timeString(hour: Int, minute: Int) -> String { String(format: "%02d:%02d", hour, minute) }

    /// The next time the group meets, strictly after `now`.
    static func nextOccurrence(weekday: Int, time: String, after now: Date, calendar: Calendar = .current) -> Date? {
        guard let t = parseTime(time), (1...7).contains(weekday) else { return nil }
        var c = DateComponents(); c.weekday = weekday; c.hour = t.hour; c.minute = t.minute; c.second = 0
        return calendar.nextDate(after: now, matching: c, matchingPolicy: .nextTime)
    }
    static func nextOccurrence(_ g: Rec, after now: Date, calendar: Calendar = .current) -> Date? {
        nextOccurrence(weekday: g.i("weekday") ?? 0, time: g.s("time"), after: now, calendar: calendar)
    }

    /// When the weekly reminder rings: the start minus `remindBefore`, rolling back over midnight and over the week's start.
    static func reminderSlot(weekday: Int, time: String, remindBefore: Int) -> (weekday: Int, hour: Int, minute: Int)? {
        guard remindBefore > 0, let t = parseTime(time), (1...7).contains(weekday) else { return nil }
        let week = 7 * 24 * 60
        let start = (weekday - 1) * 1440 + t.hour * 60 + t.minute
        let at = ((start - remindBefore) % week + week) % week
        return (at / 1440 + 1, (at % 1440) / 60, at % 60)
    }
    static func reminderBody(name: String, remindBefore: Int) -> String {
        "\(name) starts in " + (remindBefore == 60 ? "an hour." : "\(remindBefore) minutes.")
    }
    static func reminderId(_ g: Rec) -> String { "rem.group." + g.id }

    /// The group that meets soonest after `now`.
    static func next(_ groups: [Rec], after now: Date = Date(), calendar: Calendar = .current) -> (group: Rec, at: Date)? {
        groups.compactMap { g in nextOccurrence(g, after: now, calendar: calendar).map { (g, $0) } }.min { $0.1 < $1.1 }
    }
    /// "Next: Tuesday group Tuesday 19:00" — or nil when no group is written down.
    static func nextLine(_ groups: [Rec], after now: Date = Date()) -> String? {
        guard let n = next(groups, after: now) else { return nil }
        return "Next: \(n.group.s("name")) \(weekdayName(n.group.i("weekday") ?? 1)) \(n.group.s("time"))"
    }
    /// Groups in the order they come round, soonest first.
    static func sorted(_ groups: [Rec], after now: Date = Date()) -> [Rec] {
        groups.sorted { (nextOccurrence($0, after: now) ?? .distantFuture) < (nextOccurrence($1, after: now) ?? .distantFuture) }
    }

    /// Arms (or cancels) this device's weekly reminder for one group.
    static func syncReminder(_ g: Rec) async {
        let before = g.i("remindBefore") ?? 0
        guard let slot = reminderSlot(weekday: g.i("weekday") ?? 0, time: g.s("time"), remindBefore: before) else { Reminders.cancel(reminderId(g)); return }
        await Reminders.weekly(id: reminderId(g), weekday: slot.weekday, hour: slot.hour, minute: slot.minute,
                               body: reminderBody(name: g.s("name"), remindBefore: before), route: "big12s://meeting")
    }
}

/// Service commitments (.service rows): { id, what, group, from "yyyy-MM-dd", until "yyyy-MM-dd"?, notes }.
enum Service {
    /// Current ones first (started, not yet ended), then ones still to start, then earlier ones.
    static func split(_ rows: [Rec], today: String) -> (current: [Rec], coming: [Rec], earlier: [Rec]) {
        var cur: [Rec] = [], com: [Rec] = [], ear: [Rec] = []
        for r in rows {
            if r.s("from") > today { com.append(r) }
            else if let u = r.sOpt("until"), u < today { ear.append(r) }
            else { cur.append(r) }
        }
        return (cur.sorted { $0.s("from") > $1.s("from") }, com.sorted { $0.s("from") < $1.s("from") },
                ear.sorted { ($0.sOpt("until") ?? "") > ($1.sOpt("until") ?? "") })
    }
    @MainActor static func span(_ r: Rec) -> String {
        let from = Day.short(r.s("from"))
        guard let u = r.sOpt("until") else { return "From \(from)" }
        return "\(from) \u{2013} \(Day.short(u))"
    }
}

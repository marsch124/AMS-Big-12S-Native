import Foundation

/// The rules of the people screens (craving, starting again, check-ins, meetings, messages), kept apart from
/// the views so each can be tested on plain rows. Spec: docs/spec/lane-people.md.
enum People {
    // MARK: Words for times

    static func clock(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }
    static func clock(_ iso: String) -> String { ISO.parse(iso).map(clock) ?? "" }

    /// "29 Nov", with the year only when it is not this one.
    static func shortDate(_ iso: String) -> String {
        guard let d = ISO.parse(iso) else { return "" }
        let same = Calendar.current.component(.year, from: d) == Calendar.current.component(.year, from: Date())
        return same ? d.formatted(.dateTime.day().month(.abbreviated)) : d.formatted(.dateTime.day().month(.abbreviated).year())
    }
    /// Weekday and date ("Tue, 24 Nov"), year only when not this one.
    static func meetingDay(_ iso: String) -> String {
        guard let d = Day.date(String(iso.prefix(10))) else { return iso }
        let same = Calendar.current.component(.year, from: d) == Calendar.current.component(.year, from: Date())
        return same ? d.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
                    : d.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).year())
    }
    static func length(_ minutes: Int) -> String {
        if minutes < 1 { return "under a minute" }
        if minutes == 1 { return "one minute" }
        if minutes < 60 { return "\(minutes) minutes" }
        let h = minutes / 60, rest = minutes % 60
        return (h == 1 ? "an hour" : "\(h) hours") + (rest > 0 ? " and " + length(rest) : "")
    }
    static func daysSince(_ iso: String, now: Date = Date()) -> Int {
        guard let d = ISO.parse(iso) else { return 0 }
        return Day.number(now) - Day.number(d)
    }
    static func daysSinceDay(_ day: String, now: Date = Date()) -> Int {
        guard let d = Day.date(day) else { return 0 }
        return Day.number(now) - Day.number(d)
    }
    static func wordCount(_ text: String) -> String {
        let n = text.split(whereSeparator: \.isWhitespace).count
        return n == 1 ? "1 word" : "\(n) words"
    }
    static func plural(_ n: Int, _ one: String, _ many: String) -> String { n == 1 ? one : many }
    static let copiedFrom = "Copied from AMS Big 12S on "
    static func dayText(_ iso: String) -> String { Day.short(String(iso.prefix(10))) }

    // MARK: Cravings

    static func sortedCravings(_ rows: [Rec]) -> [Rec] { rows.sorted { $0.s("startedAt") > $1.s("startedAt") } }
    /// At most one is open; if two ever are (two devices, a restore) the newest is the one being lived through.
    static func openCraving(_ rows: [Rec]) -> Rec? { sortedCravings(rows).first { $0.sOpt("endedAt") == nil } }
    static func minutes(_ r: Rec) -> Int? {
        guard let a = ISO.parse(r.s("startedAt")), let b = ISO.parse(r.s("endedAt")) else { return nil }
        let m = b.timeIntervalSince(a) / 60
        return m >= 0 ? Int(m.rounded()) : nil
    }
    struct CravingSummary: Equatable { var total = 0, closed = 0, passed = 0, longest = 0; var lastEndedAt: String? = nil }
    static func cravingSummary(_ rows: [Rec]) -> CravingSummary {
        let sorted = sortedCravings(rows)
        let closed = sorted.filter { $0.sOpt("endedAt") != nil }
        var s = CravingSummary(total: rows.count, closed: closed.count)
        s.passed = closed.filter { $0.s("outcome") != "drank" }.count
        s.longest = closed.compactMap(minutes).max() ?? 0
        s.lastEndedAt = closed.first?.s("endedAt")
        return s
    }
    static func cravingSummaryLine(_ rows: [Rec]) -> String {
        let s = cravingSummary(rows)
        if s.total == 0 { return "Nothing written down yet. The first one you sit through is worth having on this list." }
        if s.closed == 0 { return "This is the first one written down." }
        var line: String
        if s.closed == 1 { line = s.passed == 1 ? "One written down, and it passed." : "One written down." }
        else if s.passed == s.closed { line = "\(s.closed) written down, and every one of them passed." }
        else { line = "\(s.closed) written down, \(s.passed) of them passed." }
        if s.longest >= 1 { line += " The longest ran \(length(s.longest))." }
        return line
    }
    static func cravingStateLine(_ rows: [Rec], now: Date = Date()) -> String {
        if let o = openCraving(rows) { return "One open, since \(clock(o.s("startedAt")))" }
        guard let last = cravingSummary(rows).lastEndedAt else { return "" }
        let d = daysSince(last, now: now)
        if d < 1 { return "One earlier today" }
        if d == 1 { return "None since yesterday" }
        return "None for \(d) days"
    }
    /// The craving the three days should be offered for: only when no break is open, none is linked to it,
    /// and it ended in a drink within the last three days (the day it ended and the two after).
    static func cravingNeedingPlan(cravings: [Rec], breaks: [Rec], now: Date = Date()) -> Rec? {
        if openBreak(breaks) != nil { return nil }
        guard let drank = sortedCravings(cravings).first(where: { $0.sOpt("endedAt") != nil && $0.s("outcome") == "drank" }) else { return nil }
        if breaks.contains(where: { $0.s("cravingId") == drank.id }) { return nil }
        guard let ended = ISO.parse(drank.s("endedAt")) else { return nil }
        if Day.number(now) - Day.number(ended) > 2 { return nil }
        return drank
    }

    // MARK: Breathing

    static let breathCycle: [(id: String, label: String, seconds: Int)] = [("in", "In", 4), ("hold", "Hold", 4), ("out", "Out", 6)]
    static let breathHz: [String: Double] = ["in": 392, "hold": 523.25, "out": 293.66]

    struct Breath: Equatable {
        var phase = 0
        var left = People.breathCycle[0].seconds
        var cycles = 0
        /// One second on. True when the breath has turned to its next phase (the moment for a tone).
        mutating func tick() -> Bool {
            left -= 1
            guard left <= 0 else { return false }
            phase += 1
            if phase >= People.breathCycle.count { phase = 0; cycles += 1 }
            left = People.breathCycle[phase].seconds
            return true
        }
        var id: String { People.breathCycle[phase].id }
        var label: String { People.breathCycle[phase].label }
        var seconds: Int { People.breathCycle[phase].seconds }
        var note: String {
            cycles > 0 ? "\(cycles) \(cycles == 1 ? "breath" : "breaths") so far" : "Follow the ring. Stop whenever you like."
        }
        var stoppedNote: String {
            cycles > 0 ? "\(cycles) \(cycles == 1 ? "breath" : "breaths"). Start again whenever." : "Start again whenever you like."
        }
    }

    // MARK: Starting again

    struct PlanTask { let id: String; let text: String }
    struct PlanDay { let day: Int; let title: String; let tasks: [PlanTask] }
    static let bouncePlan: [PlanDay] = [
        PlanDay(day: 1, title: "Today", tasks: [
            PlanTask(id: "doctor", text: "If you are physically unwell, ring a doctor first. Coming off drink can be dangerous, and this app is not the thing that helps with that."),
            PlanTask(id: "tell", text: "Tell your sponsor. Today, not tomorrow."),
            PlanTask(id: "eat", text: "Eat something. Drink water. Sleep if you can."),
            PlanTask(id: "meeting", text: "Get to a meeting, or ring somebody from one."),
            PlanTask(id: "write", text: "Write down what happened. Not why you are a failure — what happened."),
        ]),
        PlanDay(day: 2, title: "Tomorrow", tasks: [
            PlanTask(id: "tell", text: "Ring your sponsor again. Once is not the same as twice."),
            PlanTask(id: "read", text: "Read The Doctor\u{2019}s Opinion. It is about the body, and the body is what yesterday was about."),
            PlanTask(id: "before", text: "Write down what came before the drink — the hour, the day, the week."),
            PlanTask(id: "meeting", text: "Get to a meeting."),
        ]),
        PlanDay(day: 3, title: "The day after that", tasks: [
            PlanTask(id: "tell", text: "Ring your sponsor."),
            PlanTask(id: "read", text: "Read How It Works, from the beginning."),
            PlanTask(id: "learn", text: "Write down one thing you will do differently, and one thing you will ask for help with."),
            PlanTask(id: "rhythm", text: "Back to the daily rhythm: the tenth step tonight."),
        ]),
    ]
    static let bounceReading: [(sectionId: String, why: String)] = [
        ("doctors-op", "What drink does to a body like yours"),
        ("ch03", "The mind on the way to the first one"),
        ("ch05", "The whole of it, from the beginning"),
    ]

    static func openBreak(_ rows: [Rec]) -> Rec? {
        rows.sorted { $0.s("on") > $1.s("on") }.first { $0.sOpt("closedAt") == nil }
    }
    /// Day one is the day it happened, counted inclusively; it keeps counting past three.
    static func breakDay(on: String, now: Date = Date()) -> Int { max(1, daysSinceDay(on, now: now) + 1) }
    static func bounceSub(_ row: Rec, now: Date = Date()) -> String {
        let d = breakDay(on: row.s("on"), now: now)
        return d <= 3 ? "Day \(d) of three" : "\(d) days on \u{00B7} \(Day.short(row.s("on")))"
    }
    static func agoText(_ days: Int) -> String { days == 1 ? "1 day ago" : "\(days) days ago" }

    static func isDone(_ row: Rec, day: Int, task: String) -> Bool {
        row.obj("days")["\(day)"]?["done"]?[task]?.bool ?? false
    }
    static func dayNote(_ row: Rec, day: Int) -> String { row.obj("days")["\(day)"]?["note"]?.string ?? "" }
    static func dayComplete(_ row: Rec, _ plan: PlanDay) -> Bool { plan.tasks.allSatisfy { isDone(row, day: plan.day, task: $0.id) } }
    static func toggled(_ row: Rec, day: Int, task: String) -> Rec {
        var r = row
        var days = r.obj("days")
        var d = days["\(day)"]?.object ?? [:]
        var done = d["done"]?.object ?? [:]
        if done[task] != nil { done[task] = nil } else { done[task] = .bool(true) }
        d["done"] = .obj(done)
        days["\(day)"] = .obj(d)
        r["days"] = .obj(days)
        return r
    }
    static func withNote(_ row: Rec, day: Int, note: String) -> Rec {
        var r = row
        var days = r.obj("days")
        var d = days["\(day)"]?.object ?? [:]
        d["note"] = .str(note.trimmingCharacters(in: .whitespacesAndNewlines))
        days["\(day)"] = .obj(d)
        r["days"] = .obj(days)
        return r
    }
    /// The three days as plain text, for a sponsor — what is not done as well as what is.
    static func breakAsText(_ row: Rec, craving: Rec?, what: Bool = true, led: Bool = true, notes: Bool = true, now: Date = Date()) -> String {
        var lines = ["Starting again \u{2014} \(dayText(row.s("on")))", ""]
        if !row.s("what").isEmpty && what { lines += ["What happened", row.s("what"), ""] }
        if let c = craving, !c.s("what").isEmpty, led { lines += ["What led to it", c.s("what"), ""] }
        for p in bouncePlan {
            lines.append("Day \(p.day)")
            for t in p.tasks { lines.append((isDone(row, day: p.day, task: t.id) ? "[x] " : "[ ] ") + t.text) }
            let n = dayNote(row, day: p.day)
            if !n.isEmpty && notes { lines += ["", n] }
            lines.append("")
        }
        lines.append(copiedFrom + dayText(Day.iso(now)) + ".")
        return lines.joined(separator: "\n")
    }

    // MARK: Check-ins

    struct CheckinField { let id: String; let label: String; let choices: [(value: String, label: String)] }
    struct CheckinSpec { let title: String; let heading: String; let empty: String; let fields: [CheckinField] }
    static let checkinNotesLabel = "Notes from the meeting"

    static func checkinSpec(_ who: String) -> CheckinSpec {
        switch who {
        case "sponsee":
            return CheckinSpec(title: "Talking to my sponsee", heading: "Before we talk",
                empty: "Nothing waiting for your sponsee. Mark a note for them and it turns up here.", fields: [
                    CheckinField(id: "abstinent", label: "Is he abstinent?", choices: [("yes", "Yes"), ("no", "No"), ("unknown", "Don\u{2019}t know")]),
                    CheckinField(id: "forHimself", label: "What has he done for himself?", choices: []),
                    CheckinField(id: "forOthers", label: "What has he done for others?", choices: []),
                    CheckinField(id: "okay", label: "Is he okay?", choices: []),
                    CheckinField(id: "questions", label: "Any questions?", choices: []),
                ])
        case "spouse":
            // The web app has no spouse page; these are the sponsor's own questions, which fit anyone you talk to at home.
            return CheckinSpec(title: "Talking to my spouse", heading: "Before we talk",
                empty: "Nothing waiting for your spouse. Mark a note for them and it turns up here.", fields: [
                    CheckinField(id: "forMyself", label: "What have I done for myself today?", choices: []),
                    CheckinField(id: "forOthers", label: "What have I done for others today?", choices: []),
                    CheckinField(id: "hiding", label: "Do I hide anything?", choices: []),
                    CheckinField(id: "feeling", label: "How do I feel?", choices: []),
                    CheckinField(id: "questions", label: "Do I have any questions?", choices: []),
                ])
        default:
            return CheckinSpec(title: "Talking to my sponsor", heading: "Before we talk",
                empty: "Nothing waiting for your sponsor. Mark a note for them and it turns up here.", fields: [
                    CheckinField(id: "abstinent", label: "Am I abstinent?", choices: [("yes", "Yes"), ("no", "No")]),
                    CheckinField(id: "forMyself", label: "What have I done for myself today?", choices: []),
                    CheckinField(id: "forOthers", label: "What have I done for others today?", choices: []),
                    CheckinField(id: "hiding", label: "Do I hide anything?", choices: []),
                    CheckinField(id: "feeling", label: "How do I feel?", choices: []),
                    CheckinField(id: "questions", label: "Do I have any questions?", choices: []),
                ])
        }
    }
    static func checkin(_ rows: [Rec], who: String, on: String) -> Rec? { rows.first { $0.s("who") == who && $0.s("on") == on } }
    static func value(_ row: Rec?, _ field: String) -> String { row?.obj("values")[field]?.string ?? "" }
    /// Only what is passed changes; everything else on the day stands.
    static func merged(_ existing: Rec?, who: String, on: String, values: [String: String] = [:], notes: String? = nil) -> Rec {
        var r = existing ?? Rec(["id": .str(uid("chk")), "who": .str(who), "on": .str(on)])
        var v = r.obj("values")
        for (k, x) in values { v[k] = .str(x) }
        r["values"] = .obj(v)
        if let notes { r["notes"] = .str(notes.trimmingCharacters(in: .whitespacesAndNewlines)) }
        else if r["notes"] == nil { r["notes"] = .str("") }
        return r
    }
    static func checkinIsEmpty(_ row: Rec?) -> Bool {
        guard let row else { return true }
        if !row.s("notes").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return false }
        return !row.obj("values").values.contains { !($0.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
    static func checkinGist(_ who: String, _ row: Rec) -> String {
        let spec = checkinSpec(who)
        var parts: [String] = []
        if let first = spec.fields.first, !first.choices.isEmpty, let c = first.choices.first(where: { $0.value == value(row, first.id) }) {
            parts.append("\(first.label) \(c.label)")
        }
        let written = spec.fields.filter { $0.choices.isEmpty && !value(row, $0.id).trimmingCharacters(in: .whitespaces).isEmpty }.count
        if written > 0 { parts.append("\(written) \(written == 1 ? "answer" : "answers")") }
        if !row.s("notes").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { parts.append("notes from the meeting") }
        return parts.joined(separator: " \u{00B7} ")
    }
    static func checkinAsText(_ who: String, on: String, row: Rec?, notes: Bool = true, now: Date = Date()) -> String {
        let spec = checkinSpec(who)
        var lines = ["\(spec.title) \u{2014} \(dayText(on))", ""]
        var missing = 0
        for f in spec.fields {
            var v = value(row, f.id).trimmingCharacters(in: .whitespacesAndNewlines)
            if v.isEmpty { missing += 1; continue }
            if let c = f.choices.first(where: { $0.value == v }) { v = c.label }
            lines += [f.label, v, ""]
        }
        let n = (row?.s("notes") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !n.isEmpty && notes { lines += [checkinNotesLabel, n, ""] }
        if missing > 0 { lines += ["\(missing) \(missing == 1 ? "question" : "questions") not answered yet.", ""] }
        lines.append(copiedFrom + dayText(Day.iso(now)) + ".")
        return lines.joined(separator: "\n")
    }

    // MARK: Meetings

    static func sortedMeetings(_ rows: [Rec]) -> [Rec] {
        rows.sorted { $0.s("on") != $1.s("on") ? $0.s("on") > $1.s("on") : $0.s("createdAt") > $1.s("createdAt") }
    }
    struct MeetingSummary: Equatable { var total = 0, recent = 0, shared = 0 }
    static func meetingSummary(_ rows: [Rec], now: Date = Date()) -> MeetingSummary {
        let cutoff = Day.shift(Day.iso(now), by: -29)
        return MeetingSummary(total: rows.count, recent: rows.filter { $0.s("on") >= cutoff }.count, shared: rows.filter { $0.b("shared") }.count)
    }
    static func meetingSummaryLine(_ rows: [Rec], now: Date = Date()) -> String {
        let s = meetingSummary(rows, now: now)
        if s.total == 0 { return "Nothing written down yet. Nobody remembers in March how many they got to in January." }
        var line = (s.total == 1 ? "One written down" : "\(s.total) written down") + ", \(s.recent) in the last thirty days."
        if s.shared > 0 { line += " You spoke at " + (s.shared == 1 ? "one of them." : "\(s.shared) of them.") }
        return line
    }
    static func meetingStateLine(_ rows: [Rec], now: Date = Date()) -> String {
        guard let last = sortedMeetings(rows).first else { return "" }
        let d = daysSinceDay(last.s("on"), now: now)
        if d < 1 { return "One today" }
        if d == 1 { return "The last was yesterday" }
        return "The last was \(d) days ago"
    }
    /// The places you actually go, newest first, the same name only once.
    static func usualPlaces(_ rows: [Rec], limit: Int = 6) -> [String] {
        var seen = Set<String>(), out: [String] = []
        for r in sortedMeetings(rows) {
            let n = r.s("where").trimmingCharacters(in: .whitespacesAndNewlines)
            if n.isEmpty || !seen.insert(n.lowercased()).inserted { continue }
            out.append(n)
        }
        return Array(out.prefix(limit))
    }
    static func meetingsAsText(_ rows: [Rec], waiting: [Rec], recent: Bool = true, what: Bool = true, raise: Bool = false, now: Date = Date()) -> String {
        let cutoff = recent ? Day.shift(Day.iso(now), by: -29) : ""
        let list = sortedMeetings(rows).filter { cutoff.isEmpty || $0.s("on") >= cutoff }
        var lines = ["Meetings", "", meetingSummaryLine(rows, now: now), ""]
        if recent { lines.append("The last thirty days:") } else if !list.isEmpty { lines.append("All of them:") }
        if recent || !list.isEmpty { lines.append("") }
        for r in list {
            var head = meetingDay(r.s("on"))
            if !r.s("where").isEmpty { head += " \u{00B7} " + r.s("where") }
            if r.b("shared") { head += " \u{00B7} shared" }
            lines.append(head)
            if !r.s("what").isEmpty && what { lines.append("    " + r.s("what")) }
        }
        if list.isEmpty { lines.append("Nothing in that stretch.") }
        lines.append("")
        if raise && !waiting.isEmpty {
            lines.append("To bring up:")
            for n in waiting { lines.append("\u{2022} " + n.s("body")) }
            lines.append("")
        }
        lines.append(copiedFrom + dayText(Day.iso(now)) + ".")
        return lines.joined(separator: "\n")
    }

    // MARK: Messages

    static let roles: [(role: String, label: String)] = [("sponsor", "Your sponsor"), ("sponsee", "Your sponsee"), ("spouse", "Your spouse")]
    static let openers = ["Can we talk when you get a minute?", "I am struggling tonight.", "Just checking in.", "Thank you for earlier."]

    struct Person: Equatable { let role: String; let label: String; let name: String; let phone: String }
    /// Who there is to write to: the roles with a name or a number, in order. A name alone is enough.
    @MainActor static func messagePeople(_ store: Store) -> [Person] {
        roles.compactMap { r in
            let n = store.text(r.role + "Name").trimmingCharacters(in: .whitespacesAndNewlines)
            let p = store.text(r.role + "Phone").trimmingCharacters(in: .whitespacesAndNewlines)
            return (n.isEmpty && p.isEmpty) ? nil : Person(role: r.role, label: r.label, name: n, phone: p)
        }
    }
    static func whoText(_ role: String, people: [Person]) -> String {
        if let p = people.first(where: { $0.role == role }), !p.name.isEmpty { return p.name }
        return (roles.first { $0.role == role }?.label.lowercased()) ?? "them"
    }
    static func howText(_ how: String) -> String {
        ["text": "By text", "shared": "Shared", "copied": "Copied"][how] ?? "Taken out of the app"
    }
    static func dialDigits(_ phone: String) -> String { phone.filter { $0 == "+" || $0.isNumber } }
    static func smsHref(phone: String, text: String) -> String {
        guard !phone.isEmpty else { return "" }
        return "sms:" + dialDigits(phone) + "?body=" + (text.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "")
    }
    static func sortedMessages(_ rows: [Rec]) -> [Rec] { rows.sorted { $0.s("sentAt") > $1.s("sentAt") } }
    static func messageSummaryLine(_ rows: [Rec], now: Date = Date()) -> String {
        if rows.isEmpty { return "Nothing sent from here yet." }
        let cutoff = Day.shift(Day.iso(now), by: -29)
        let recent = rows.filter { $0.s("on") >= cutoff }.count
        return (rows.count == 1 ? "One sent from here" : "\(rows.count) sent from here")
            + ", " + (recent == 1 ? "one" : "\(recent)") + " in the last thirty days."
    }
    static func messageStateLine(_ rows: [Rec], people: [Person], now: Date = Date()) -> String {
        guard let last = sortedMessages(rows).first else { return "Nothing sent yet" }
        let d = daysSince(last.s("sentAt"), now: now)
        if d < 1 { return "You wrote to \(whoText(last.s("who"), people: people)) today" }
        if d == 1 { return "The last was yesterday" }
        return "The last was \(d) days ago"
    }
    /// The new row for a message that has really left. Empty text is refused: a draft is not a record.
    static func messageRecord(who: String, text: String, how: String, now: Date = Date()) -> Rec? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return nil }
        return Rec(["id": .str(uid("msg")), "who": .str(who), "text": .str(t), "how": .str(how),
                    "sentAt": .str(ISO.string(now)), "on": .str(Day.iso(now))])
    }
    /// An opener goes under what is already written, never over it.
    static func appendOpener(_ existing: String, _ opener: String) -> String {
        let e = existing.replacingOccurrences(of: "\\s+$", with: "", options: .regularExpression)
        return e.isEmpty ? opener + " " : e + "\n" + opener + " "
    }
    /// "Say it again": the old words go under whatever is in the box.
    static func appendSent(_ existing: String, _ old: String) -> String {
        let e = existing.replacingOccurrences(of: "\\s+$", with: "", options: .regularExpression)
        return e.isEmpty ? old : e + "\n" + old
    }
    static let sendingNothing = "There is nothing in the box yet."

    // MARK: The draft — this device only (UserDefaults), written at once, never in the list or the backup

    static let draftKey = "ams-big-12s:message-draft"
    static func loadDraft(_ d: UserDefaults = .standard) -> (who: String, text: String)? {
        guard let raw = d.dictionary(forKey: draftKey), let t = raw["text"] as? String,
              !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return (raw["who"] as? String ?? "sponsor", t)
    }
    static func saveDraft(who: String, text: String, _ d: UserDefaults = .standard) {
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { d.removeObject(forKey: draftKey); return }
        d.set(["who": who, "text": text, "updatedAt": ISO.string()], forKey: draftKey)
    }
    static func clearDraft(_ d: UserDefaults = .standard) { d.removeObject(forKey: draftKey) }
}

/// Which craving the "start again" sheet should carry its date from, handed over by the craving screen (not saved anywhere).
@MainActor enum PeopleHandoff { static var cravingId: String? }

import Foundation
import SwiftUI

// LANE: steps — the rules (counting, questions, defects, copy-out text, the log's summary) kept apart from the screens,
// so each one can be tested on its own. Spec: docs/spec/lane-steps.md.

extension JV {
    func sText(_ k: String) -> String { self[k]?.string ?? "" }
    func sList(_ k: String) -> [JV] { self[k]?.array ?? [] }
    func sInt(_ k: String) -> Int { Int(self[k]?.number ?? 0) }
}

struct StateOpt: Hashable, Identifiable {
    let id: String
    let label: String
    let hint: String?
    init(_ v: JV) { id = v.sText("id"); label = v.sText("label"); hint = v["hint"]?.string }
}

struct FieldSpec: Hashable, Identifiable {
    let id: String
    let label: String
    let hint: String?
    let isPrivate: Bool
    init(_ v: JV) {
        id = v.sText("id"); label = v.sText("label")
        let h = v.sText("hint"), p = v.sText("prompt")
        hint = !h.isEmpty ? h : (p.isEmpty ? nil : p)
        isPrivate = v["private"]?.bool ?? false
    }
    init(id: String, label: String, hint: String? = nil) { self.id = id; self.label = label; self.hint = hint; isPrivate = false }
}

struct StepQuestion: Hashable, Identifiable {
    let id: String
    let text: String
    let own: Bool
}

struct StepProgress: Equatable {
    var notes = 0, answered = 0, questions = 0, work = 0
    var noun = ""
    var lastAt: String?
    var total: Int { notes + answered + work }
}

struct TraditionProgress: Equatable {
    var notes = 0, answered = 0, questions = 0, log = 0
    var lastAt: String?
    var total: Int { notes + answered + log }
}

struct Defect: Identifiable {
    var id: String { key }
    let key: String
    let text: String
    var from: [String]
    var count: Int
    var row: Rec?
}

struct CopyOptions: Equatable {
    var answers = true, notes = true, work = true, everyAnswer = false, held = false
}

@MainActor
enum StepsLogic {
    static var lib: Library { Library.shared }

    // MARK: Words & dates

    /// A day as "12 Mar 2026". A timestamp is taken on the reader's own calendar.
    static func dayText(_ iso: String) -> String {
        if iso.isEmpty { return "" }
        if iso.contains("T"), let d = ISO.parse(iso) { return Day.short(Day.iso(d)) }
        return Day.short(String(iso.prefix(10)))
    }

    /// "12 Mar 2026 · 15:04" — twenty-four hours, no a.m. or p.m. anywhere.
    static func dateTime(_ iso: String) -> String {
        guard let d = ISO.parse(iso) else { return "" }
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return Day.short(Day.iso(d)) + " · " + String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }

    /// "Mar 12" — and the year only when it is not this one.
    static func shortDate(_ iso: String) -> String {
        guard let d = ISO.parse(iso) else { return "" }
        let sameYear = Calendar.current.component(.year, from: d) == Calendar.current.component(.year, from: Date())
        return sameYear ? d.formatted(.dateTime.month(.abbreviated).day()) : d.formatted(.dateTime.month(.abbreviated).day().year())
    }

    /// "Thu 12 Mar", year only when not this one (the log's day).
    static func meetingDay(_ iso: String) -> String {
        guard let d = Day.date(String(iso.prefix(10))) else { return iso }
        let sameYear = Calendar.current.component(.year, from: d) == Calendar.current.component(.year, from: Date())
        return sameYear ? d.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
                        : d.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().year())
    }

    static func firstWords(_ text: String, _ n: Int) -> String {
        let words = text.split(whereSeparator: \.isWhitespace)
        return words.count <= n ? words.joined(separator: " ") : words.prefix(n).joined(separator: " ") + "…"
    }

    /// The step's own wording, from the book; the numeral the book runs into the first word is dropped.
    static func wording(_ step: JV) -> String {
        guard let ref = BookRef(step["text"]), let p = lib.paragraph(ref) else { return "" }
        return p.replacingOccurrences(of: "^\\s*\\d{1,2}\\s*\\.\\s*", with: "", options: .regularExpression)
    }

    // MARK: Questions (steps and Traditions share them)

    static func questions(_ owner: JV, store: Store, hidden: Bool = false) -> [StepQuestion] {
        let id = owner.sText("id")
        let hid = store.data.stepPrefs.obj("hidden")
        var all = owner.sList("questions").map { StepQuestion(id: $0.sText("id"), text: $0.sText("text"), own: false) }
        all += (store.data.stepPrefs.obj("custom")[id]?.array ?? []).map { StepQuestion(id: $0.sText("id"), text: $0.sText("text"), own: true) }
        return all.filter { (hid[$0.id]?.bool ?? false) == hidden }
    }

    static func setHidden(_ qid: String, _ hidden: Bool, store: Store) {
        store.setStepPrefs { r in
            var h = r.obj("hidden")
            if hidden { h[qid] = .bool(true) } else { h[qid] = nil }
            r.set("hidden", JV.obj(h))
        }
    }

    @discardableResult
    static func addQuestion(_ ownerId: String, _ text: String, store: Store) -> StepQuestion? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return nil }
        let q = StepQuestion(id: uid("q"), text: t, own: true)
        store.setStepPrefs { r in
            var c = r.obj("custom")
            var list = c[ownerId]?.array ?? []
            list.append(.obj(["id": .str(q.id), "text": .str(q.text)]))
            c[ownerId] = .arr(list)
            r.set("custom", JV.obj(c))
        }
        return q
    }

    static func deleteQuestion(_ ownerId: String, _ qid: String, store: Store) {
        store.setStepPrefs { r in
            var c = r.obj("custom")
            c[ownerId] = .arr((c[ownerId]?.array ?? []).filter { $0.sText("id") != qid })
            r.set("custom", JV.obj(c))
            var h = r.obj("hidden"); h[qid] = nil
            r.set("hidden", JV.obj(h))
        }
    }

    /// Notes against an owner ("stepId" or "traditionId"), not answers, newest first.
    static func notes(_ key: String, _ ownerId: String, store: Store) -> [Rec] {
        store.rows(.notes).filter { $0.s(key) == ownerId && $0.sOpt("questionId") == nil }.sorted { $0.s("createdAt") > $1.s("createdAt") }
    }

    /// Answers to one question, newest first — the newest is "the answer", the rest are its history.
    static func answers(_ key: String, _ ownerId: String, _ qid: String, store: Store) -> [Rec] {
        store.rows(.notes).filter { $0.s(key) == ownerId && $0.s("questionId") == qid }.sorted { $0.s("createdAt") > $1.s("createdAt") }
    }

    // MARK: Inventory rows

    /// A step's rows, oldest first ("a list that grew").
    static func invRows(_ stepId: String, _ tableId: String? = nil, store: Store) -> [Rec] {
        store.rows(.inventory).filter { $0.s("stepId") == stepId && (tableId == nil || $0.s("tableId") == tableId) }
            .sorted { $0.s("createdAt") < $1.s("createdAt") }
    }

    static func rowState(_ r: Rec, _ stepId: String) -> String? {
        let v = r.obj("states")[stepId]?.string
        return (v?.isEmpty ?? true) ? nil : v
    }

    static func tableId(_ work: JV) -> String { work["tableId"]?.string ?? work.sText("kind") }

    /// Where a step's work reads its rows: its own, or — step nine — step eight's.
    static func rowsForWork(_ step: JV, store: Store) -> [Rec] {
        guard let work = step["work"] else { return [] }
        if let from = work["from"], let w = from["work"]?.string {
            guard let source = lib.step(from.sText("stepId")), let sw = source["work"] else { return [] }
            return invRows(from.sText("stepId"), sw["tableId"]?.string ?? w, store: store)
        }
        return invRows(step.sText("id"), tableId(work), store: store)
    }

    static func rowIsEmpty(_ values: [String: String]) -> Bool {
        !values.values.contains { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    static func nonEmpty(_ r: Rec, _ id: String) -> Bool { !(r.obj("values")[id]?.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    // MARK: Progress — the only place that decides

    static func workCount(_ step: JV, store: Store) -> Int {
        guard let work = step["work"] else { return 0 }
        let id = step.sText("id")
        if work["from"]?["work"] != nil {
            let mine = work.sList("fields").map { $0.sText("id") }
            return rowsForWork(step, store: store).filter { r in
                if rowState(r, id) != nil { return true }
                return mine.contains { nonEmpty(r, $0) }
            }.count
        }
        return store.rows(.inventory).filter { $0.s("stepId") == id }.count
    }

    static func noun(_ step: JV, _ count: Int) -> String {
        let c = step["work"]?["count"]
        let one = c?.sText("one") ?? "entry", many = c?.sText("many") ?? "entries"
        return count == 1 ? one : many
    }

    static func stepProgress(_ step: JV, store: Store) -> StepProgress {
        let id = step.sText("id")
        let qs = questions(step, store: store)
        let answered = qs.filter { !answers("stepId", id, $0.id, store: store).isEmpty }.count
        let rows = workCount(step, store: store)
        var p = StepProgress(notes: notes("stepId", id, store: store).count, answered: answered, questions: qs.count, work: rows,
                             noun: noun(step, rows), lastAt: nil)
        var latest = ""
        func consider(_ s: String) { if !s.isEmpty && s > latest { latest = s } }
        for n in store.rows(.notes) where n.s("stepId") == id { consider(n.sOpt("createdAt") ?? n.s("updatedAt")) }
        for r in store.rows(.inventory) where r.s("stepId") == id { consider(r.sOpt("updatedAt") ?? r.s("createdAt")) }
        if step["work"]?["from"]?["work"] != nil {
            for r in rowsForWork(step, store: store) where rowState(r, id) != nil { consider(r.sOpt("updatedAt") ?? r.s("createdAt")) }
        }
        p.lastAt = latest.isEmpty ? nil : latest
        return p
    }

    /// "3 of 8 answered · 2 notes · 5 sittings" — only what is there; a step with nothing written says nothing.
    static func progressLine(_ p: StepProgress) -> String {
        var parts: [String] = []
        if p.answered > 0 { parts.append("\(p.answered) of \(p.questions) answered") }
        if p.notes > 0 { parts.append(p.notes == 1 ? "1 note" : "\(p.notes) notes") }
        if p.work > 0 { parts.append("\(p.work) \(p.noun)") }
        return parts.joined(separator: " · ")
    }

    static func traditionProgress(_ t: JV, store: Store) -> TraditionProgress {
        let id = t.sText("id")
        let qs = questions(t, store: store)
        let answered = qs.filter { !answers("traditionId", id, $0.id, store: store).isEmpty }.count
        let log = tradLog(for: id, store: store)
        var p = TraditionProgress(notes: notes("traditionId", id, store: store).count, answered: answered, questions: qs.count, log: log.count, lastAt: nil)
        var stamps = store.rows(.notes).filter { $0.s("traditionId") == id }.map { $0.sOpt("updatedAt") ?? $0.s("createdAt") }
        stamps += log.map { $0.sOpt("updatedAt") ?? $0.s("createdAt") }
        p.lastAt = stamps.filter { !$0.isEmpty }.max()
        return p
    }

    /// The log's own word is "seen", for one and for many.
    static func traditionProgressLine(_ p: TraditionProgress) -> String {
        var parts: [String] = []
        if p.answered > 0 { parts.append("\(p.answered) of \(p.questions) answered") }
        if p.notes > 0 { parts.append(p.notes == 1 ? "1 note" : "\(p.notes) notes") }
        if p.log > 0 { parts.append("\(p.log) seen") }
        return parts.joined(separator: " · ")
    }

    // MARK: Streak (steps ten and eleven)

    /// Days in a row, counted back from today — or from yesterday when today is not written yet.
    static func streak(days: Set<String>, today: String) -> Int {
        var cursor = days.contains(today) ? today : Day.shift(today, by: -1)
        var run = 0
        while days.contains(cursor) { run += 1; cursor = Day.shift(cursor, by: -1) }
        return run
    }

    static func stepStreak(_ step: JV, store: Store, today: String = Day.iso()) -> Int {
        guard let work = step["work"], work.sText("kind").hasPrefix("daily") else { return 0 }
        return streak(days: Set(rowsForWork(step, store: store).compactMap { $0.sOpt("on") }), today: today)
    }

    static func dailyLine(rows: Int, run: Int) -> String {
        if rows == 0 { return "Nothing written yet." }
        return (run > 0 ? "\(run) \(run == 1 ? "day" : "days") running · " : "") + "\(rows) \(rows == 1 ? "entry" : "entries") in all"
    }

    // MARK: Step six: the defects carried through from step four

    static func defectKey(_ text: String) -> String {
        text.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces).lowercased()
    }

    static func carriedDefects(_ step: JV, store: Store) -> [Defect] {
        guard let work = step["work"], let from = work["from"], !from.sList("columns").isEmpty else { return [] }
        let fromId = from.sText("stepId")
        let fromWork = lib.step(fromId)?["work"]
        let mine = invRows(step.sText("id"), tableId(work), store: store)
        var order: [String] = []
        var byKey: [String: Defect] = [:]
        for spec in from.sList("columns") {
            let tid = spec.sText("tableId"), cid = spec.sText("columnId")
            let title = fromWork?.sList("tables").first { $0.sText("id") == tid }?.sText("title") ?? tid
            for r in invRows(fromId, tid, store: store) {
                let text = (r.obj("values")[cid]?.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if text.isEmpty { continue }
                let key = defectKey(text)
                if byKey[key] == nil {
                    byKey[key] = Defect(key: key, text: text, from: [], count: 0, row: mine.first { ($0.obj("values")["key"]?.string ?? "") == key })
                    order.append(key)
                }
                if !byKey[key]!.from.contains(title) { byKey[key]!.from.append(title) }
                byKey[key]!.count += 1
            }
        }
        return order.compactMap { byKey[$0] }
    }

    /// Step six writes a row of its own the first time a defect is answered or marked — never before.
    static func saveDefect(_ step: JV, _ d: Defect, answer: String? = nil, state: String?? = nil, store: Store) {
        let sid = step.sText("id")
        var row = d.row ?? Rec(["stepId": .str(sid), "tableId": .str(tableId(step["work"] ?? .null))])
        var values = row.obj("values")
        values["key"] = .str(d.key); values["defect"] = .str(d.text)
        if let answer { values["answer"] = .str(answer.trimmingCharacters(in: .whitespacesAndNewlines)) }
        var states = row.obj("states")
        if let state { if let s = state { states[sid] = .str(s) } else { states[sid] = nil } }
        row.set("values", JV.obj(values)); row.set("states", JV.obj(states))
        store.save(.inventory, row)
    }

    /// Names in step four's conduct pass not yet on step eight's list (case-insensitive, once each).
    static func carryableNames(_ work: JV, rows: [Rec], store: Store) -> [String] {
        guard let from = work["from"] else { return [] }
        var have = Set(rows.map { ($0.obj("values")["who"]?.string ?? "").trimmingCharacters(in: .whitespaces).lowercased() })
        var found: [String] = []
        for src in from.sList("columns") {
            for r in invRows(from.sText("stepId"), src.sText("tableId"), store: store) {
                let name = (r.obj("values")[src.sText("columnId")]?.string ?? "").trimmingCharacters(in: .whitespaces)
                if name.isEmpty || have.contains(name.lowercased()) { continue }
                have.insert(name.lowercased()); found.append(name)
            }
        }
        return found
    }

    // MARK: The Traditions' log

    static func tradLog(for traditionId: String? = nil, store: Store) -> [Rec] {
        store.rows(.tradlog).filter { traditionId == nil || $0.s("traditionId") == traditionId }.sorted {
            $0.s("on") != $1.s("on") ? $0.s("on") > $1.s("on") : $0.s("createdAt") > $1.s("createdAt")
        }
    }

    static func tradLogSummary(_ rows: [Rec]) -> String {
        if rows.isEmpty { return "Nothing written down yet." }
        let missed = rows.filter { $0["held"]?.bool == false }.count
        let n = Set(rows.map { $0.s("traditionId") }.filter { !$0.isEmpty }).count
        var line = (rows.count == 1 ? "One entry" : "\(rows.count) entries") + ", across " + (n == 1 ? "one of the twelve" : "\(n) of the twelve") + "."
        if missed > 0 { line += " " + (missed == 1 ? "One of them went the other way." : "\(missed) of them went the other way.") }
        return line
    }

    /// Saves one log entry; refuses an empty "what happened". Returns an error line, or nil when saved.
    static func saveTradLog(id: String?, createdAt: String?, traditionId: String, on: String, held: Bool, what: String, learned: String, store: Store) -> String? {
        let w = what.trimmingCharacters(in: .whitespacesAndNewlines)
        if w.isEmpty { return "There is nothing written down." }
        var r = Rec()
        if let id { r.id = id }
        if let createdAt, !createdAt.isEmpty { r.set("createdAt", createdAt) }
        r.set("traditionId", traditionId); r.set("on", on.isEmpty ? Day.iso() : on); r.set("held", held)
        r.set("what", w); r.set("learned", learned.trimmingCharacters(in: .whitespacesAndNewlines))
        store.save(.tradlog, r)
        return nil
    }

    /// The line under "More from the 1939 book" — four states, each with its own words.
    static func groundLine(live: Int, hasSeed: Bool) -> String {
        let since = " The book was written before the Traditions existed, so what is here is the ground rather than the rule."
        if live > 0 && hasSeed { return (live == 1 ? "One more passage" : "\(live) more passages") + " behind this one, besides the one above." + since }
        if live > 0 { return (live == 1 ? "One passage" : "\(live) passages") + " the 1939 book gives this one." + since }
        if hasSeed { return "That passage is all the 1939 book gives this one." + since }
        return "The 1939 book does not speak to this one. It was written before there were groups for it to be about."
    }

    static func seedRef(_ t: JV) -> JV? { t.sList("references").first { $0["seedText"]?.string != nil } }

    // MARK: Copying a step out

    private static let looseLabels = ["text": "", "note": "Note", "defect": "Defect", "answer": "What I wrote"]

    static func fieldSpecs(_ work: JV) -> [FieldSpec] {
        var out: [FieldSpec] = []
        var seen = Set<String>()
        func add(_ list: [JV]) {
            for f in list { let id = f.sText("id"); if id.isEmpty || seen.contains(id) { continue }; seen.insert(id); out.append(FieldSpec(f)) }
        }
        add(work.sList("columns")); add(work.sList("fields")); add(work.sList("parts"))
        for t in work.sList("tables") { add(t.sList("columns")) }
        if !work.sList("lists").isEmpty { out.append(FieldSpec(id: "text", label: "")) }
        return out
    }

    static func privateFields(_ step: JV) -> [FieldSpec] {
        guard let w = step["work"] else { return [] }
        return fieldSpecs(w).filter(\.isPrivate)
    }

    private static func pushValue(_ lines: inout [String], _ indent: String, _ label: String, _ value: String) {
        let parts = value.components(separatedBy: "\n")
        lines.append(indent + (label.isEmpty ? "" : label + ": ") + parts[0])
        for p in parts.dropFirst() { lines.append(indent + p) }
    }

    private static func stateLabel(_ work: JV, _ id: String?) -> String {
        guard let id else { return "" }
        let all = work.sList("states") + work.sList("statuses")
        return all.first { $0.sText("id") == id }?.sText("label") ?? ""
    }

    private static func workLines(_ step: JV, _ opts: CopyOptions, store: Store) -> [String] {
        guard let work = step["work"] else { return [] }
        let sid = step.sText("id")
        var specs = fieldSpecs(work)
        var titles: [String: String] = [:]
        func titlesOf(_ w: JV) -> [String: String] {
            var t: [String: String] = [:]
            for x in w.sList("tables") { t[x.sText("id")] = x.sText("title") }
            for x in w.sList("lists") { t[x.sText("id")] = x.sText("title") }
            return t
        }
        titles = titlesOf(work)
        var rows: [Rec]
        if let from = work["from"], from["work"] != nil {
            if let source = lib.step(from.sText("stepId"))?["work"] {
                var merged = fieldSpecs(source)
                for s in specs where !merged.contains(where: { $0.id == s.id }) { merged.append(s) }
                specs = merged
                titles = titlesOf(source).merging(titles) { _, b in b }
            }
            let mine = work.sList("fields").map { $0.sText("id") }
            rows = rowsForWork(step, store: store).filter { r in rowState(r, sid) != nil || mine.contains { nonEmpty(r, $0) } }
        } else {
            rows = invRows(sid, store: store)
        }
        if rows.isEmpty { return [] }
        var order: [String] = []
        var groups: [String: [Rec]] = [:]
        for r in rows { let k = r.s("tableId"); if groups[k] == nil { order.append(k) }; groups[k, default: []].append(r) }
        var lines: [String] = []
        for key in order {
            if order.count > 1, let t = titles[key], !t.isEmpty { lines.append(t); lines.append("") }
            for (i, r) in (groups[key] ?? []).enumerated() { lines += rowLines(work, specs, r, i + 1, sid, opts) }
        }
        return lines
    }

    private static func rowLines(_ work: JV, _ specs: [FieldSpec], _ row: Rec, _ position: Int, _ sid: String, _ opts: CopyOptions) -> [String] {
        var lines: [String] = []
        let values = row.obj("values")
        let chosen = stateLabel(work, rowState(row, sid))
        lines.append((row.sOpt("on").map(dayText) ?? "\(position).") + (chosen.isEmpty ? "" : " — " + chosen))
        let watch = work.sList("watch")
        let flags = watch.filter { !(values[$0.sText("id")]?.string ?? "").isEmpty }
        if !flags.isEmpty { lines.append("   " + flags.map { $0.sText("label") }.joined(separator: ", ")) }
        var printed: Set<String> = ["key"]
        for w in watch { printed.insert(w.sText("id")) }
        for f in specs {
            printed.insert(f.id)
            if f.isPrivate && !opts.held { continue }
            let v = (values[f.id]?.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !v.isEmpty { pushValue(&lines, "   ", f.label, v) }
        }
        for id in values.keys.sorted() where !printed.contains(id) {
            let v = (values[id]?.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !v.isEmpty { pushValue(&lines, "   ", looseLabels[id] ?? "", v) }
        }
        lines.append("")
        return lines
    }

    static func stepAsText(_ step: JV, _ opts: CopyOptions, store: Store, today: String = Day.iso()) -> String {
        var lines: [String] = []
        let sid = step.sText("id")
        func heading(_ t: String) { lines.append(""); lines.append(t); lines.append("———") }
        lines.append("Step \(step.sInt("number")) · \(step.sText("shortTitle"))")
        let w = wording(step)
        if !w.isEmpty { lines.append("“" + w + "”") }

        if opts.answers {
            let qs = questions(step, store: store)
            var answered: [(StepQuestion, [Rec])] = []
            for q in qs {
                let all = answers("stepId", sid, q.id, store: store)
                if all.isEmpty { continue }
                answered.append((q, opts.everyAnswer ? all : Array(all.prefix(1))))
            }
            if !answered.isEmpty {
                heading("Questions and answers")
                for (i, item) in answered.enumerated() {
                    lines.append("\(i + 1). \(item.0.text)")
                    for a in item.1 { lines.append("   " + dayText(a.s("createdAt"))); pushValue(&lines, "   ", "", a.s("body")) }
                    lines.append("")
                }
                let left = qs.count - answered.count
                if left > 0 { lines.append("\(left) \(left == 1 ? "question" : "questions") not answered yet.") }
            }
        }
        if opts.notes {
            let ns = notes("stepId", sid, store: store)
            if !ns.isEmpty {
                heading("Notes on this step")
                for n in ns { lines.append(dayText(n.s("createdAt"))); pushValue(&lines, "", "", n.s("body")); lines.append("") }
            }
        }
        if opts.work {
            let wl = workLines(step, opts, store: store)
            if !wl.isEmpty { heading("The work of this step"); lines += wl }
        }
        lines.append("")
        lines.append("Copied from AMS Big 12S on " + dayText(today) + ".")
        let text = lines.joined(separator: "\n").replacingOccurrences(of: "\n{3,}", with: "\n\n", options: .regularExpression)
        return text.trimmingCharacters(in: .whitespacesAndNewlines) + "\n"
    }

    /// One table as plain text ("Copy this table").
    static func tableAsText(_ step: JV, _ tableId: String, store: Store) -> String {
        guard let table = step["work"]?.sList("tables").first(where: { $0.sText("id") == tableId }) else { return "" }
        var out = [table.sText("title"), ""]
        for (i, r) in invRows(step.sText("id"), tableId, store: store).enumerated() {
            out.append("\(i + 1).")
            for c in table.sList("columns") {
                let v = r.obj("values")[c.sText("id")]?.string ?? ""
                if !v.isEmpty { out.append("   \(c.sText("label")): \(v)") }
            }
            out.append("")
        }
        return out.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

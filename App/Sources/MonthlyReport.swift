import SwiftUI
import UIKit

// LANE app (pick 44): once a month, everything as a readable PDF in the BU folder.
// The text model (MonthlyReport) is kept apart from the drawing (MonthlyPDF) so the order and the words can be tested.

/// One piece of the readable copy.
struct MonthlyBlock: Equatable {
    enum Style { case heading, sub, line, quote }
    let style: Style
    let text: String
}
struct MonthlySection: Equatable {
    let title: String
    var blocks: [MonthlyBlock]
}

enum MonthlyReport {
    /// The order the sections come in.
    static let sectionTitles = ["Notes", "Step work", "Cravings", "Meetings", "Check-ins", "Gratitude", "Service"]

    static func fileName(_ now: Date = Date()) -> String { "Big 12S \u{2014} \(monthYear(now)).pdf" }
    static func monthYear(_ d: Date) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US"); f.dateFormat = "LLLL yyyy"; return f.string(from: d)
    }
    static func dayText(_ iso: String) -> String { Day.short(String(iso.prefix(10))) }
    static func dateTimeText(_ iso: String) -> String {
        guard let d = ISO.parse(iso) else { return dayText(iso) }
        return d.formatted(.dateTime.day().month(.abbreviated).year().hour().minute())
    }

    // MARK: Month due

    static func monthKey(_ d: Date = Date()) -> String {
        let c = Calendar.current.dateComponents([.year, .month], from: d)
        return String(format: "%04d-%02d", c.year ?? 0, c.month ?? 0)
    }
    /// Made the first time the app opens in a new month, and only when a folder is chosen.
    static func isDue(lastDoneMonth: String?, now: Date = Date(), hasFolder: Bool) -> Bool {
        hasFolder && lastDoneMonth != monthKey(now)
    }

    // MARK: The text model

    @MainActor static func sections(_ data: BigData, library: Library = .shared) -> [MonthlySection] {
        [notes(data, library), stepWork(data, library), cravings(data), meetings(data), checkins(data), gratitude(data), service(data)]
    }

    private static func newestFirst(_ rows: [Rec], _ key: String = "createdAt") -> [Rec] { rows.sorted { $0.s(key) > $1.s(key) } }

    static func notes(_ data: BigData, _ lib: Library) -> MonthlySection {
        var s = MonthlySection(title: "Notes", blocks: [])
        let all = data.rows(.notes).filter { $0.sOpt("stepId") == nil }
        func group(_ title: String, _ rows: [Rec], place: Bool = false) {
            guard !rows.isEmpty else { return }
            s.blocks.append(.init(style: .sub, text: title))
            for n in newestFirst(rows) {
                var head = dayText(n.s("createdAt"))
                if place, let sec = n.sOpt("sectionId") { head += " \u{00B7} " + lib.place(sec) }
                s.blocks.append(.init(style: .line, text: head))
                s.blocks.append(.init(style: .quote, text: n.s("body")))
            }
        }
        group("For my sponsor", all.filter { $0.s("tag") == "sponsor" })
        group("For my sponsee", all.filter { $0.s("tag") == "sponsee" })
        group("For a meeting", all.filter { $0.s("tag") == "meeting" })
        group("Traditions", all.filter { $0.sOpt("traditionId") != nil && !["sponsor", "sponsee", "meeting"].contains($0.s("tag")) })
        group("In the book", all.filter { $0.sOpt("sectionId") != nil && $0.sOpt("traditionId") == nil && !["sponsor", "sponsee", "meeting"].contains($0.s("tag")) }, place: true)
        group("My own reflections", all.filter { $0.sOpt("sectionId") == nil && $0.sOpt("traditionId") == nil && !["sponsor", "sponsee", "meeting"].contains($0.s("tag")) })
        if s.blocks.isEmpty { s.blocks.append(.init(style: .line, text: "Nothing written down.")) }
        return s
    }

    @MainActor static func stepWork(_ data: BigData, _ lib: Library) -> MonthlySection {
        var s = MonthlySection(title: "Step work", blocks: [])
        let notes = data.rows(.notes), inv = data.rows(.inventory)
        let hidden = data.stepPrefs.obj("hidden"), custom = data.stepPrefs.obj("custom")
        for step in lib.stepList {
            let sid = step.sText("id")
            var qs = step.sList("questions").map { ($0.sText("id"), $0.sText("text")) }
            qs += (custom[sid]?.array ?? []).map { ($0.sText("id"), $0.sText("text")) }
            let stepNotes = notes.filter { $0.s("stepId") == sid }
            let rows = inv.filter { $0.s("stepId") == sid }.sorted { $0.s("createdAt") < $1.s("createdAt") }
            var blocks: [MonthlyBlock] = []
            for (qid, text) in qs where !(hidden[qid]?.bool ?? false) || stepNotes.contains(where: { $0.s("questionId") == qid }) {
                let answers = newestFirst(stepNotes.filter { $0.s("questionId") == qid })
                guard !answers.isEmpty else { continue }
                blocks.append(.init(style: .line, text: text))
                for (i, a) in answers.enumerated() {
                    blocks.append(.init(style: .quote, text: (i == 0 ? "" : "Earlier, " + dayText(a.s("createdAt")) + ": ") + a.s("body")))
                }
            }
            for n in newestFirst(stepNotes.filter { $0.sOpt("questionId") == nil }) {
                blocks.append(.init(style: .line, text: "Note \u{00B7} " + dayText(n.s("createdAt"))))
                blocks.append(.init(style: .quote, text: n.s("body")))
            }
            if !rows.isEmpty, let work = step["work"] {
                let specs = StepsLogic.fieldSpecs(work)
                var tableTitles: [String: String] = [:]
                for t in work.sList("tables") + work.sList("lists") { tableTitles[t.sText("id")] = t.sText("title") }
                var shownTable = ""
                for (i, r) in rows.enumerated() {
                    let tid = r.s("tableId")
                    if tid != shownTable, let t = tableTitles[tid], !t.isEmpty { blocks.append(.init(style: .line, text: t)); shownTable = tid }
                    var lines: [String] = []
                    let values = r.obj("values")
                    var printed = Set<String>()
                    for f in specs {
                        printed.insert(f.id)
                        let v = (values[f.id]?.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        if !v.isEmpty { lines.append(f.label.isEmpty ? v : f.label + ": " + v) }
                    }
                    for k in values.keys.sorted() where !printed.contains(k) {
                        let v = (values[k]?.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        if !v.isEmpty && k != "key" { lines.append(v) }
                    }
                    guard !lines.isEmpty else { continue }
                    blocks.append(.init(style: .line, text: (r.sOpt("on").map(dayText) ?? "\(i + 1).")))
                    blocks.append(.init(style: .quote, text: lines.joined(separator: "\n")))
                }
            }
            if !blocks.isEmpty {
                s.blocks.append(.init(style: .sub, text: "Step \(step.sInt("number")) \u{00B7} " + step.sText("shortTitle")))
                s.blocks += blocks
            }
        }
        if s.blocks.isEmpty { s.blocks.append(.init(style: .line, text: "Nothing written down.")) }
        return s
    }

    /// Every craving, the ones that did not pass too: when, how long, how it ended.
    static func cravings(_ data: BigData) -> MonthlySection {
        var s = MonthlySection(title: "Cravings", blocks: [])
        let rows = People.sortedCravings(data.rows(.cravings))
        for r in rows {
            let how: String
            if r.sOpt("endedAt") == nil { how = "still open" }
            else { how = r.s("outcome") == "drank" ? "I drank" : "it passed" }
            let len = People.minutes(r).map { People.length($0) } ?? "not timed"
            s.blocks.append(.init(style: .line, text: "\(dateTimeText(r.s("startedAt"))) \u{00B7} \(len) \u{00B7} \(how)"))
            if let w = r.sOpt("what") { s.blocks.append(.init(style: .quote, text: w)) }
        }
        if rows.isEmpty { s.blocks.append(.init(style: .line, text: "Nothing written down.")) }
        return s
    }

    static func meetings(_ data: BigData) -> MonthlySection {
        var s = MonthlySection(title: "Meetings", blocks: [])
        let rows = People.sortedMeetings(data.rows(.meetings))
        for r in rows {
            var head = dayText(r.s("on"))
            if let w = r.sOpt("where") { head += " \u{00B7} " + w }
            if r.b("shared") { head += " \u{00B7} shared" }
            s.blocks.append(.init(style: .line, text: head))
            if let w = r.sOpt("what") { s.blocks.append(.init(style: .quote, text: w)) }
        }
        if rows.isEmpty { s.blocks.append(.init(style: .line, text: "Nothing written down.")) }
        return s
    }

    static func checkins(_ data: BigData) -> MonthlySection {
        var s = MonthlySection(title: "Check-ins", blocks: [])
        let rows = data.rows(.checkins).filter { !People.checkinIsEmpty($0) }.sorted { $0.s("on") > $1.s("on") }
        for r in rows {
            let spec = People.checkinSpec(r.s("who"))
            s.blocks.append(.init(style: .line, text: spec.title + " \u{00B7} " + dayText(r.s("on"))))
            var lines: [String] = []
            for f in spec.fields {
                var v = People.value(r, f.id).trimmingCharacters(in: .whitespacesAndNewlines)
                if v.isEmpty { continue }
                if let c = f.choices.first(where: { $0.value == v }) { v = c.label }
                lines.append(f.label + " " + v)
            }
            let n = r.s("notes").trimmingCharacters(in: .whitespacesAndNewlines)
            if !n.isEmpty { lines.append(People.checkinNotesLabel + ": " + n) }
            s.blocks.append(.init(style: .quote, text: lines.joined(separator: "\n")))
        }
        if rows.isEmpty { s.blocks.append(.init(style: .line, text: "Nothing written down.")) }
        return s
    }

    static func gratitude(_ data: BigData) -> MonthlySection {
        var s = MonthlySection(title: "Gratitude", blocks: [])
        let rows = data.rows(.gratitude).filter { !$0.strings("lines").filter { !$0.isEmpty }.isEmpty }.sorted { $0.s("on") > $1.s("on") }
        for r in rows {
            s.blocks.append(.init(style: .line, text: dayText(r.s("on"))))
            s.blocks.append(.init(style: .quote, text: r.strings("lines").filter { !$0.isEmpty }.joined(separator: "\n")))
        }
        if rows.isEmpty { s.blocks.append(.init(style: .line, text: "Nothing written down.")) }
        return s
    }

    /// Service rows are another lane's shape; every written field is kept, in a steady order.
    static func service(_ data: BigData) -> MonthlySection {
        var s = MonthlySection(title: "Service", blocks: [])
        let skip: Set<String> = ["id", "_mt", "createdAt", "updatedAt"]
        let rows = data.rows(.service)
        for r in rows {
            let parts = r.f.keys.sorted().filter { !skip.contains($0) }.compactMap { k -> String? in
                guard let v = r.f[k]?.string?.trimmingCharacters(in: .whitespacesAndNewlines), !v.isEmpty else { return nil }
                return v
            }
            guard !parts.isEmpty else { continue }
            s.blocks.append(.init(style: .line, text: parts.joined(separator: " \u{00B7} ")))
        }
        if s.blocks.isEmpty { s.blocks.append(.init(style: .line, text: "Nothing written down.")) }
        return s
    }

    /// The whole thing as plain text (also what the tests read).
    @MainActor static func plainText(_ data: BigData, now: Date = Date()) -> String {
        var out = ["Big 12S \u{2014} " + monthYear(now), "Made on " + dayText(Day.iso(now)) + ".", ""]
        for sec in sections(data) {
            out.append(sec.title.uppercased()); out.append("")
            for b in sec.blocks { out.append(b.text) }
            out.append("")
        }
        return out.joined(separator: "\n")
    }
}

// MARK: Drawing: A4, calm type

enum MonthlyPDF {
    static let page = CGRect(x: 0, y: 0, width: 595.2, height: 841.8)
    static let margin: CGFloat = 56

    @MainActor static func render(_ data: BigData, now: Date = Date()) -> Data {
        let text = NSMutableAttributedString()
        func add(_ s: String, _ font: UIFont, _ color: UIColor, before: CGFloat = 0, after: CGFloat = 4, indent: CGFloat = 0) {
            let p = NSMutableParagraphStyle()
            p.paragraphSpacingBefore = before; p.paragraphSpacing = after; p.lineSpacing = 2
            p.firstLineHeadIndent = indent; p.headIndent = indent
            text.append(NSAttributedString(string: s + "\n", attributes: [.font: font, .foregroundColor: color, .paragraphStyle: p]))
        }
        let serif = { (size: CGFloat, w: UIFont.Weight) -> UIFont in
            let base = UIFont.systemFont(ofSize: size, weight: w)
            return base.fontDescriptor.withDesign(.serif).map { UIFont(descriptor: $0, size: size) } ?? base
        }
        add("Big 12S \u{2014} " + MonthlyReport.monthYear(now), serif(26, .semibold), .black, after: 2)
        add("Made on " + MonthlyReport.dayText(Day.iso(now)) + ". Everything you have written, in one place.", .systemFont(ofSize: 11), .darkGray, after: 10)
        for sec in MonthlyReport.sections(data) {
            add(sec.title, serif(19, .semibold), UIColor(red: 0.20, green: 0.27, blue: 0.55, alpha: 1), before: 18, after: 6)
            for b in sec.blocks {
                switch b.style {
                case .heading: add(b.text, serif(16, .semibold), .black, before: 8)
                case .sub: add(b.text, .systemFont(ofSize: 13, weight: .semibold), UIColor(red: 0.45, green: 0.30, blue: 0.10, alpha: 1), before: 10, after: 4)
                case .line: add(b.text, .systemFont(ofSize: 11, weight: .medium), .darkGray, before: 4, after: 1)
                case .quote: add(b.text, serif(12, .regular), .black, after: 3, indent: 10)
                }
            }
        }
        // One text container per page; the layout manager fills them in turn.
        let storage = NSTextStorage(attributedString: text)
        let layout = NSLayoutManager()
        storage.addLayoutManager(layout)
        let size = CGSize(width: page.width - 2 * margin, height: page.height - 2 * margin - 12)
        var containers: [NSTextContainer] = []
        repeat {
            let c = NSTextContainer(size: size); c.lineFragmentPadding = 0
            layout.addTextContainer(c); containers.append(c)
            layout.ensureLayout(for: c)
        } while NSMaxRange(layout.glyphRange(for: containers.last!)) < layout.numberOfGlyphs && containers.count < 400
        let renderer = UIGraphicsPDFRenderer(bounds: page, format: {
            let f = UIGraphicsPDFRendererFormat()
            f.documentInfo = [kCGPDFContextTitle as String: "Big 12S \u{2014} " + MonthlyReport.monthYear(now)]
            return f
        }())
        return renderer.pdfData { ctx in
            for (i, c) in containers.enumerated() {
                ctx.beginPage()
                let range = layout.glyphRange(for: c)
                layout.drawGlyphs(forGlyphRange: range, at: CGPoint(x: margin, y: margin))
                let foot = "Big 12S \u{00B7} \(i + 1)" as NSString
                foot.draw(at: CGPoint(x: margin, y: page.height - margin + 6), withAttributes: [.font: UIFont.systemFont(ofSize: 9), .foregroundColor: UIColor.gray])
            }
        }
    }
}

// MARK: Making it, and remembering the month

@MainActor
enum Monthly {
    static let doneKey = "monthlyPdfMonth", lastKey = "monthlyPdfLast"

    /// Saves the PDF into the BU folder and remembers the month. Returns the file name, or nil if it could not be written.
    @discardableResult
    static func make(_ store: Store, now: Date = Date(), defaults: UserDefaults = .standard) -> String? {
        let url = store.copiesURL.appendingPathComponent(MonthlyReport.fileName(now))
        do {
            try MonthlyPDF.render(store.data, now: now).write(to: url, options: .atomic)
            defaults.set(MonthlyReport.monthKey(now), forKey: doneKey)
            defaults.set(now.timeIntervalSince1970, forKey: lastKey)
            return url.lastPathComponent
        } catch { return nil }
    }

    /// The first time the app opens in a new month, with a folder chosen.
    static func runIfDue(_ store: Store, now: Date = Date(), defaults: UserDefaults = .standard) {
        guard !store.isTestRun,
              MonthlyReport.isDue(lastDoneMonth: defaults.string(forKey: doneKey), now: now, hasFolder: store.chosenFolder != nil),
              store.rowsTotal > 0 else { return }
        if make(store, now: now, defaults: defaults) != nil { store.showToast("This month's readable PDF is in BU", action: "") }
    }

    static func lastText(defaults: UserDefaults = .standard) -> String {
        let t = defaults.double(forKey: lastKey)
        return t > 0 ? MonthlyReport.dayText(Day.iso(Date(timeIntervalSince1970: t))) : "not yet"
    }
}

extension Store { var rowsTotal: Int { data.rowCount } }

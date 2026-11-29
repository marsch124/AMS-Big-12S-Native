import SwiftUI
import UIKit

// LANE: steps (3.2) — picks 25–28: step four's tables as a printable PDF, the step 10 / 11 reminders, step eleven's two
// prayer cards (the book's own paragraphs, by reference) and the dated timeline of earlier answers.

// MARK: Pick 25 — step four as a PDF in the classic columns

struct StepsPDFTable: Equatable {
    let title: String
    let columns: [String]
    let rows: [[String]]
}

@MainActor
enum StepsPDF {
    /// One table per pass of the step's work, the column titles exactly as the work definition gives them,
    /// each row's values in column order (a blank stays blank).
    static func tables(step: JV, store: Store) -> [StepsPDFTable] {
        guard let work = step["work"] else { return [] }
        return work.sList("tables").map { t in
            let cols = t.sList("columns")
            let rows = StepsLogic.invRows(step.sText("id"), t.sText("id"), store: store).map { r in
                cols.map { (r.obj("values")[$0.sText("id")]?.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
            }
            return StepsPDFTable(title: t.sText("title"), columns: cols.map { $0.sText("label") }, rows: rows)
        }
    }

    static func heading(step: JV, date: String) -> String {
        "Step \(step.sInt("number")) · \(step.sText("shortTitle")) — \(date)"
    }

    /// A4 landscape, a header with the date on every page, each table with its columns, rows wrapping as they need.
    nonisolated static func draw(tables: [StepsPDFTable], head: String) -> Data {
        let page = CGRect(x: 0, y: 0, width: 842, height: 595)
        let m: CGFloat = 36
        let width = page.width - 2 * m
        let titleFont = UIFont.systemFont(ofSize: 15, weight: .semibold)
        let headFont = UIFont.systemFont(ofSize: 10, weight: .semibold)
        let cellFont = UIFont.systemFont(ofSize: 10)

        func height(_ s: String, _ font: UIFont, _ w: CGFloat) -> CGFloat {
            ceil((s as NSString).boundingRect(with: CGSize(width: w, height: .greatestFiniteMagnitude),
                                              options: [.usesLineFragmentOrigin], attributes: [.font: font], context: nil).height)
        }
        func draw(_ s: String, _ font: UIFont, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ color: UIColor = .black) {
            (s as NSString).draw(with: CGRect(x: x, y: y, width: w, height: 1000), options: [.usesLineFragmentOrigin],
                                 attributes: [.font: font, .foregroundColor: color], context: nil)
        }

        return UIGraphicsPDFRenderer(bounds: page).pdfData { ctx in
            var y = m
            func newPage() {
                ctx.beginPage()
                draw(head, UIFont.systemFont(ofSize: 11), m, m - 12, width, .darkGray)
                y = m + 14
            }
            newPage()
            for t in tables {
                let cw = width / CGFloat(max(1, t.columns.count))
                let hh = (t.columns.map { height($0, headFont, cw - 8) }.max() ?? 12) + 8
                func tableHeader() {
                    UIColor(white: 0.92, alpha: 1).setFill()
                    UIBezierPath(rect: CGRect(x: m, y: y, width: width, height: hh)).fill()
                    for (i, c) in t.columns.enumerated() { draw(c, headFont, m + CGFloat(i) * cw + 4, y + 4, cw - 8) }
                    y += hh
                }
                if y + 20 + hh + 30 > page.height - m { newPage() }
                draw(t.title, titleFont, m, y, width); y += 22
                tableHeader()
                let shown = t.rows.isEmpty ? Array(repeating: Array(repeating: "", count: t.columns.count), count: 4) : t.rows
                for r in shown {
                    let rh = max(24, (r.map { height($0, cellFont, cw - 8) }.max() ?? 0) + 8)
                    if y + rh > page.height - m { newPage(); tableHeader() }
                    for (i, v) in r.enumerated() { draw(v, cellFont, m + CGFloat(i) * cw + 4, y + 4, cw - 8) }
                    UIColor(white: 0.75, alpha: 1).setStroke()
                    let line = UIBezierPath(); line.move(to: CGPoint(x: m, y: y + rh)); line.addLine(to: CGPoint(x: m + width, y: y + rh)); line.lineWidth = 0.5; line.stroke()
                    y += rh
                }
                y += 20
            }
        }
    }

    static func render(step: JV, store: Store, date: String = Day.long(Day.iso())) -> Data {
        draw(tables: tables(step: step, store: store), head: heading(step: step, date: date))
    }

    static func fileURL(step: JV) -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("Step \(step.sInt("number")) \(step.sText("shortTitle")).pdf")
    }
}

struct StepsShareItem: Identifiable { let id = UUID(); let url: URL }

struct StepsActivitySheet: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: [url], applicationActivities: nil) }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

struct StepsPrintButton: View {
    let step: JV
    @EnvironmentObject var store: Store
    @State private var item: StepsShareItem?
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button {
                let url = StepsPDF.fileURL(step: step)
                do { try StepsPDF.render(step: step, store: store).write(to: url, options: .atomic); item = StepsShareItem(url: url) }
                catch { store.showToast("Could not make the PDF", action: "") }
            } label: { Label("Print or save as PDF", systemImage: "printer").frame(maxWidth: .infinity) }
                .buttonStyle(MainButtonStyle(color: Theme.steps)).accessibilityIdentifier("steps-print-pdf")
            StepsHint("The three tables in their classic columns, on A4 sideways, dated today. You see it before it goes anywhere.")
        }
        .sheet(item: $item) { StepsActivitySheet(url: $0.url) }
    }
}

// MARK: Picks 26 and 27 — reminders

struct StepsReminderRow: View {
    let reminderId: String
    let title: String
    @State private var on = false
    @State private var time = Date()
    @State private var denied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Toggle(title, isOn: Binding(get: { on }, set: { v in
                    on = v
                    Task { if let r = Reminders.daily.first(where: { $0.id == reminderId }) { denied = !(await Reminders.set(r, on: v, time: StepsExtras.hhmm(time))); if denied { on = false } } }
                })).font(.body).accessibilityIdentifier(reminderId + ".row")
                if on {
                    DatePicker("Time", selection: Binding(get: { time }, set: { d in
                        time = d
                        Task { if let r = Reminders.daily.first(where: { $0.id == reminderId }) { _ = await Reminders.set(r, on: true, time: StepsExtras.hhmm(d)) } }
                    }), displayedComponents: .hourAndMinute).labelsHidden().frame(minHeight: 44)
                        .accessibilityIdentifier(reminderId + ".time")
                }
            }
            if denied { Text("Notifications are off for Big 12S. Turn them on in iPhone Settings › Notifications.").font(.footnote).foregroundStyle(.orange) }
        }
        .tint(Theme.steps)
        .onAppear { on = Reminders.isOn(reminderId); time = StepsExtras.date(Reminders.time(reminderId)) }
    }
}

/// Step eleven's two quick cards: the book's own paragraph, a way into the reader there, and the reminder.
struct StepsStep11Cards: View {
    @EnvironmentObject var router: Router
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            card("In the morning", ref: StepsExtras.step11Morning, reminder: "rem.step11.morning", remind: "Remind me in the morning", key: "morning")
            card("In the evening", ref: StepsExtras.step11Evening, reminder: "rem.step11.evening", remind: "Remind me in the evening", key: "evening")
        }
    }

    private func card(_ title: String, ref: BookRef, reminder: String, remind: String, key: String) -> some View {
        let lib = Library.shared
        let index = lib.resolve(ref)
        let text = lib.paragraph(ref)
        return Card(edge: Theme.steps) {
            Text(title).font(.headline).foregroundStyle(Theme.steps).accessibilityAddTraits(.isHeader)
            if let text, let index {
                FoldingText(text: text).font(Theme.bookFont(size: 16, serif: true)).accessibilityIdentifier("step11-\(key)-text")
                Button { router.read(ref.sectionId, para: index) } label: {
                    Text("\(lib.place(ref.sectionId)) ›").font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                }.tint(Theme.steps).accessibilityIdentifier("step11-\(key)-open")
            } else {
                Text("Not found in the text now loaded.").font(.footnote).foregroundStyle(.secondary)
            }
            StepsReminderRow(reminderId: reminder, title: remind)
        }
        .accessibilityIdentifier("step11-card-\(key)")
    }
}

// MARK: Pick 28 — earlier answers as a dated timeline

@MainActor
enum StepsExtras {
    /// Step eleven's two prayers, found by their opening words (the same anchors as the step's work).
    static let step11Morning = BookRef(sectionId: "ch06", anchor: "On awakening let us think about the twenty-four hours ahead")
    static let step11Evening = BookRef(sectionId: "ch06", anchor: "When we retire at night")

    /// Every answer, newest first by when it was first written; the id breaks a tie so the order never shifts.
    static func timelineOrder(_ rows: [Rec]) -> [Rec] {
        rows.sorted { a, b in a.s("createdAt") != b.s("createdAt") ? a.s("createdAt") > b.s("createdAt") : a.id > b.id }
    }

    static func hhmm(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }
    static func date(_ s: String) -> Date {
        let p = s.split(separator: ":").compactMap { Int($0) }
        return Calendar.current.date(bySettingHour: p.first ?? 8, minute: p.count > 1 ? p[1] : 0, second: 0, of: Date()) ?? Date()
    }
}

struct StepsTimelineSheet: View {
    let kind: StepsOwnerKind
    let owner: JV
    let question: StepQuestion
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    private var color: Color { kind == .step ? Theme.steps : Theme.traditions }

    var body: some View {
        let rows = StepsExtras.timelineOrder(StepsLogic.answers(kind.key, owner.sText("id"), question.id, store: store))
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(question.text).font(.subheadline).italic().foregroundStyle(.secondary).padding(.bottom, 12)
                    ForEach(Array(rows.enumerated()), id: \.element.id) { i, a in
                        NavigationLink {
                            StepsTimelineDetail(kind: kind, owner: owner, question: question, answerId: a.id)
                        } label: { row(a, first: i == 0, last: i == rows.count - 1) }
                            .buttonStyle(.plain).accessibilityIdentifier("steps-timeline-row-\(a.id)")
                    }
                    if rows.isEmpty { StepsHint("Nothing written yet.") }
                }
                .padding(16).frame(maxWidth: 700).frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Your answers over time").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.accessibilityIdentifier("steps-timeline-done") } }
        }
        .tint(color)
        .presentationDetents([.medium, .large])
        .accessibilityIdentifier("steps-timeline")
    }

    private func row(_ a: Rec, first: Bool, last: Bool) -> some View {
        HStack(alignment: .top, spacing: 10) {
            ZStack(alignment: .top) {
                Rectangle().fill(color.opacity(0.3)).frame(width: 1.5).padding(.top, first ? 8 : 0).frame(maxHeight: last ? 10 : .infinity, alignment: .top)
                Circle().fill(first ? color : color.opacity(0.55)).frame(width: 10, height: 10).padding(.top, 5)
            }.frame(width: 14)
            VStack(alignment: .leading, spacing: 2) {
                Text(StepsLogic.dateTime(a.s("createdAt")) + (first ? " · latest" : "")).font(.caption.weight(.semibold)).foregroundStyle(first ? color : .secondary)
                Text(a.s("body")).font(.body).lineLimit(3).multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 16)
        }
        .frame(minHeight: 44).contentShape(Rectangle())
    }
}

/// One answer, whole — with its edit.
struct StepsTimelineDetail: View {
    let kind: StepsOwnerKind
    let owner: JV
    let question: StepQuestion
    let answerId: String
    @EnvironmentObject var store: Store
    @State private var editing = false
    private var color: Color { kind == .step ? Theme.steps : Theme.traditions }

    var body: some View {
        let rec = store.rows(.notes).first { $0.id == answerId }
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if let rec {
                    Text(StepsLogic.dateTime(rec.s("createdAt"))).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    Text(rec.s("body")).font(.body).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                    let upd = rec.s("updatedAt")
                    if !upd.isEmpty, StepsLogic.dayText(upd) != StepsLogic.dayText(rec.s("createdAt")) {
                        Text("Edited " + StepsLogic.dateTime(upd)).font(.caption).foregroundStyle(.tertiary)
                    }
                    Button { editing = true } label: { Label("Edit", systemImage: "pencil").frame(maxWidth: .infinity) }
                        .buttonStyle(MainButtonStyle(color: color)).accessibilityIdentifier("steps-timeline-edit")
                } else {
                    StepsHint("This answer is no longer here.")
                }
            }
            .padding(16).frame(maxWidth: 700).frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Answer").navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $editing) { StepsNoteSheet(kind: kind, owner: owner, existing: rec, question: question) }
    }
}

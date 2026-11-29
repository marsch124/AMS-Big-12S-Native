import SwiftUI

// LANE craving: three short lines a day (.gratitude rows: { id, on: "yyyy-MM-dd", lines: [String] }).
struct GratitudeScreen: View {
    @EnvironmentObject var store: Store
    @State private var today = Day.iso()
    @State private var drafts = ["", "", ""]
    @State private var loaded = false
    @FocusState private var focus: Int?
    private let tint = CravingRules.gratitudeColor

    private var earlier: [Rec] {
        store.rows(.gratitude).filter { $0.s("on") != today && CravingRules.writtenCount([$0], on: $0.s("on")) > 0 }
            .sorted { $0.s("on") > $1.s("on") }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Three short lines about today. Small is fine. Saved as you write.").font(.subheadline).foregroundStyle(.secondary)
            PeopleHeading(text: "Today", color: tint)
            VStack(spacing: 0) {
                ForEach(0..<3, id: \.self) { i in
                    TextField("Line \(i + 1)", text: Binding(get: { drafts[i] }, set: { drafts[i] = $0; save(i) }), axis: .vertical)
                        .lineLimit(1...4)
                        .focused($focus, equals: i)
                        .padding(.horizontal, 12).frame(minHeight: 44)
                        .accessibilityIdentifier("gratitude-line-\(i + 1)")
                    if i < 2 { Divider().padding(.leading, 12) }
                }
            }
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            if !earlier.isEmpty {
                PeopleHeading(text: "Earlier days", color: tint)
                ForEach(earlier) { r in
                    Card(edge: tint) {
                        Text(People.meetingDay(r.s("on"))).font(.subheadline.weight(.semibold)).foregroundStyle(tint)
                        ForEach(Array(CravingRules.lines(r).enumerated().filter { !$0.element.isEmpty }), id: \.offset) { _, t in
                            Text(t).font(.body).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .accessibilityIdentifier("gratitude-day-\(r.s("on"))")
                }
            }
        }
        .peoplePage("Three good things")
        .onAppear {
            today = Day.iso()
            if !loaded { drafts = CravingRules.lines(CravingRules.gratitudeRow(store.rows(.gratitude), on: today)); loaded = true }
        }
    }

    /// Saved as you type, into the one row for today.
    private func save(_ i: Int) {
        store.save(.gratitude, CravingRules.settingLine(store.rows(.gratitude), on: today, index: i, to: drafts[i]))
    }
}

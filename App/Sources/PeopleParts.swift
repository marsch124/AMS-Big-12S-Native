import SwiftUI
import UIKit

/// A row that does something: symbol, label, a line under it, and "›" (going somewhere), "+"/"–" (opening in place).
struct PeopleRow: View {
    let symbol: String
    let label: String
    var note: String = ""
    var color: Color = .accentColor
    var trailing: String = "\u{203A}"
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.body.weight(.semibold)).foregroundStyle(color).frame(width: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text(label).font(.body.weight(.medium)).foregroundStyle(.primary).multilineTextAlignment(.leading)
                if !note.isEmpty { Text(note).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading) }
            }
            Spacer(minLength: 4)
            Text(trailing).font(.body.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// Rows stacked in one rounded panel with hairlines between them.
struct PeoplePanel<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 0) { content }
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct PeopleHeading: View {
    let text: String
    let color: Color
    var body: some View { Text(text).font(.headline).foregroundStyle(color).padding(.top, 6).accessibilityAddTraits(.isHeader) }
}

struct PeopleChip: View {
    let label: String
    let active: Bool
    let color: Color
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(label).font(.subheadline.weight(.medium)).padding(.horizontal, 12).padding(.vertical, 7)
                .foregroundStyle(active ? Color.white : color)
                .background(active ? color : color.opacity(0.13), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// Wraps chips onto as many lines as they need.
struct PeopleFlow: Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 320
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
        for s in subviews {
            let z = s.sizeThatFits(.unspecified)
            if x + z.width > w, x > 0 { x = 0; y += row + spacing; row = 0 }
            x += z.width + spacing; row = max(row, z.height)
        }
        return CGSize(width: w, height: y + row)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for s in subviews {
            let z = s.sizeThatFits(.unspecified)
            if x + z.width > bounds.maxX, x > bounds.minX { x = bounds.minX; y += row + spacing; row = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(z))
            x += z.width + spacing; row = max(row, z.height)
        }
    }
}

/// The system share sheet, telling us whether the words really went (so nothing is recorded when they back out).
struct PeopleActivityView: UIViewControllerRepresentable {
    let text: String
    let done: (Bool) -> Void
    func makeUIViewController(context: Context) -> UIActivityViewController {
        let c = UIActivityViewController(activityItems: [text], applicationActivities: nil)
        c.completionWithItemsHandler = { _, completed, _, _ in done(completed) }
        return c
    }
    func updateUIViewController(_ c: UIActivityViewController, context: Context) {}
}

struct PeopleCopyOption: Identifiable { let id: String; let label: String; var on: Bool }

/// "Copy this out": tick what goes, read the whole text, then the clipboard. Nothing is sent by the app.
struct PeopleCopySheet: View {
    let title: String
    @State var options: [PeopleCopyOption]
    let compose: ([String: Bool]) -> String
    var note: (([String: Bool], String) -> String)? = nil
    var color: Color = .accentColor
    @Environment(\.dismiss) private var dismiss

    private var flags: [String: Bool] { Dictionary(uniqueKeysWithValues: options.map { ($0.id, $0.on) }) }

    var body: some View {
        let text = compose(flags)
        NavigationStack {
            Form {
                Section {
                    Text("Only what you tick goes, and nothing is sent by this app \u{2014} it is put on the clipboard for you to paste wherever you like.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                if !options.isEmpty {
                    Section {
                        ForEach($options) { $o in Toggle(o.label, isOn: $o.on).tint(color).accessibilityIdentifier("copy-opt-\(o.id)") }
                    }
                }
                Section("What will be copied") {
                    Text(text).font(.footnote).textSelection(.enabled).accessibilityIdentifier("copy-preview")
                    Text(note?(flags, text) ?? "About \(text.split(whereSeparator: \.isWhitespace).count) words.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section {
                    Button("Copy") { copyOut(text); dismiss() }
                        .buttonStyle(MainButtonStyle(color: color)).listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                        .accessibilityIdentifier("copy-copy")
                    ShareLink(item: text) { Text("Share\u{2026}").frame(maxWidth: .infinity) }.accessibilityIdentifier("copy-share")
                }
            }
            .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() }.accessibilityIdentifier("copy-close") } }
        }
        .presentationDetents([.large])
    }
}

/// A sheet's Cancel / Save pair.
struct PeopleSheetButtons: View {
    var saveTitle = "Save"
    var color: Color
    var canSave = true
    let cancel: () -> Void
    let save: () -> Void
    var body: some View {
        HStack(spacing: 10) {
            Button("Cancel", action: cancel).buttonStyle(.bordered).tint(color).accessibilityIdentifier("sheet-cancel")
            Button(saveTitle, action: save).buttonStyle(MainButtonStyle(color: color)).disabled(!canSave).accessibilityIdentifier("sheet-save")
        }
    }
}

extension View {
    /// The page body every people screen shares: scrolling, centred, grouped background.
    func peoplePage(_ title: String) -> some View {
        ScrollView { self.padding(.horizontal, 16).padding(.bottom, 24).frame(maxWidth: 700).frame(maxWidth: .infinity) }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
    }
}

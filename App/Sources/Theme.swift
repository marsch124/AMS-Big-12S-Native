import SwiftUI

/// One colour per part of the app, for its headings, buttons and marks — Apple's system colours,
/// so each reads well by day and by night. A colour means one part only (no teal anywhere).
enum Theme {
    static let today = Color.indigo
    static let read = Color.blue
    static let steps = Color.purple
    static let traditions = Color.brown
    static let notes = Color.orange
    static let search = Color.gray
    static let craving = Color(red: 0.85, green: 0.35, blue: 0.19)     // coral: the one that should never be looked for
    static let meeting = Color.green
    static let write = Color(white: 0.48)
    static let settings = Color.gray
    static let message = Color.pink      // saying something to someone

    // One colour per person (sponsor, sponsee, spouse) — the same wherever that person appears.
    static let sponsor = Color.purple
    static let sponsee = Color(red: 0.73, green: 0.46, blue: 0.09)     // amber
    static let spouse = Color(red: 0.78, green: 0.16, blue: 0.36)     // crimson

    static func person(_ who: String) -> Color {
        switch who { case "sponsee": return sponsee; case "spouse": return spouse; default: return sponsor }
    }

    /// Book text: a serif by default (the web app's "serif"), or the system font.
    static func bookFont(size: CGFloat, serif: Bool) -> Font {
        serif ? .system(size: size, design: .serif) : .system(size: size)
    }
}

/// A rounded tile filled with its part's colour (front page, option 2 of the look picture).
struct ColourTile: View {
    let title: String
    var subtitle: String? = nil
    let symbol: String
    let color: Color
    var tall = true

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: symbol).font(.title3.weight(.semibold))
            if tall { Spacer(minLength: 6) }
            Text(title).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
            if let subtitle { Text(subtitle).font(.caption).opacity(0.9).lineLimit(1) }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, minHeight: tall ? 78 : 0, alignment: .leading)
        .padding(12)
        .background(color.gradient, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 14))
    }
}

/// A white (night: dark) card on the grouped background.
struct Card<Content: View>: View {
    var edge: Color? = nil
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 6) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(alignment: .leading) {
                if let edge { UnevenRoundedRectangle(topLeadingRadius: 12, bottomLeadingRadius: 12).fill(edge).frame(width: 4) }
            }
    }
}

/// The full-colour main button of a screen (never grey).
struct MainButtonStyle: ButtonStyle {
    var color: Color = .accentColor
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(color.opacity(configuration.isPressed ? 0.8 : 1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

/// The toast line at the bottom, with its Undo.
struct ToastView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        if let t = store.toast {
            HStack(spacing: 12) {
                Text(t.text).font(.subheadline).foregroundStyle(.white).lineLimit(2)
                Spacer(minLength: 0)
                if let action = t.action, !t.actionLabel.isEmpty {
                    Button(t.actionLabel) { action(); store.hideToast() }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(.yellow)
                        .accessibilityIdentifier("toast-action")
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(Color.black.opacity(0.85), in: Capsule())
            .padding(.horizontal, 16).padding(.bottom, 60)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .accessibilityIdentifier("toast")
        }
    }
}

/// Copy text to the clipboard, and say so.
@MainActor func copyOut(_ text: String, said: String = "Copied") {
    UIPasteboard.general.string = text
    Store.shared.showToast(said, action: "")
}

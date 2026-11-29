import SwiftUI

// LANE app (pick 48): three short screens for someone new, once per device.
enum Onboarding {
    static let seenKey = "welcomeSeen"
    /// Shown once per device; never in a test run unless `-welcome` is given.
    static func shouldShow(seen: Bool, isTestRun: Bool, args: [String] = ProcessInfo.processInfo.arguments) -> Bool {
        if args.contains("-welcome") { return !seen }
        return !seen && !isTestRun
    }
    static let pages: [(symbol: String, title: String, text: String)] = [
        ("book.closed", "Big 12S", "The 1939 book, your own notes, and the steps, side by side. Nothing here scores you."),
        ("lifebuoy", "If it is bad", "\u{201C}I have a craving\u{201D} is always at the top of Today. One tap, and it is there."),
        ("lock.icloud", "Your data stays yours", "Pick your folder in iCloud Drive once. Everything you write is kept there, and nowhere else."),
    ]
}

struct WelcomeView: View {
    @EnvironmentObject var store: Store
    @AppStorage(Onboarding.seenKey) private var seen = false
    @State private var page = 0
    @Environment(\.dismiss) private var dismiss
    private let colors: [Color] = [Theme.read, Theme.craving, Theme.today]

    var body: some View {
        let p = Onboarding.pages[page], color = colors[page]
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button("Skip") { finish() }
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityIdentifier("welcome-skip")
            }
            .padding(.horizontal, 16)
            Spacer()
            VStack(spacing: 16) {
                Image(systemName: p.symbol).font(.system(size: 64)).foregroundStyle(color).accessibilityHidden(true)
                Text(p.title).font(.title.weight(.semibold)).foregroundStyle(color).multilineTextAlignment(.center)
                    .accessibilityIdentifier("welcome-title")
                Text(p.text).font(.body).multilineTextAlignment(.center).foregroundStyle(.primary)
                if page == 2 {
                    if store.chosenFolder != nil { Label(store.placeName, systemImage: "checkmark.circle").font(.subheadline).foregroundStyle(color) }
                    FolderChooser(label: "Choose folder").buttonStyle(.bordered).tint(color)
                }
            }
            .padding(.horizontal, 28).frame(maxWidth: 520)
            Spacer()
            HStack(spacing: 8) {
                ForEach(0..<Onboarding.pages.count, id: \.self) { i in Circle().fill(i == page ? color : Color.secondary.opacity(0.3)).frame(width: 8, height: 8) }
            }.padding(.bottom, 14).accessibilityHidden(true)
            Button { if page < 2 { withAnimation { page += 1 } } else { finish() } } label: {
                Text(page < 2 ? "Next" : "Start").font(.headline).frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(MainButtonStyle(color: color))
            .padding(.horizontal, 28).padding(.bottom, 24).frame(maxWidth: 520)
            .accessibilityIdentifier(page < 2 ? "welcome-next" : "welcome-start")
        }
        .background(Color(.systemGroupedBackground))
        .interactiveDismissDisabled()
    }

    private func finish() { seen = true; dismiss() }
}

import AppIntents
import Foundation

/// "I have a craving" — opens the app on the craving screen. Used by the Control Center / Lock Screen button and by Siri.
/// Compiled into the app AND the widget extension; it only runs inside the app (openAppWhenRun).
struct OpenCravingIntent: AppIntent {
    static let title: LocalizedStringResource = "I have a craving"
    static let description = IntentDescription("Opens Big 12S on the craving page.")
    static let openAppWhenRun: Bool = true

    @MainActor func perform() async throws -> some IntentResult {
        #if !WIDGET_EXTENSION
        SystemLinks.openCraving()
        #endif
        return .result()
    }
}

/// The craving link, and the Home Screen quick-action type, in one place (both targets see it).
enum SystemShared {
    static let cravingURL = URL(string: "big12s://craving")!
    static let quickActionCraving = "io.github.marsch124.amsbig12s.craving"
    /// Maps a quick-action type to the link it opens (nil = not ours).
    static func link(forQuickAction type: String) -> URL? { type == quickActionCraving ? cravingURL : nil }
}

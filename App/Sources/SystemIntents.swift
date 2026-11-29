import AppIntents
import SwiftUI
import UIKit

/// Opens the craving page (app target only).
enum SystemLinks {
    @MainActor static func openCraving() { Links.open(SystemShared.cravingURL) }
}

/// Siri: "I have a craving in Big 12S".
struct SystemShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: OpenCravingIntent(),
                    phrases: ["I have a craving in \(.applicationName)", "Open craving in \(.applicationName)"],
                    shortTitle: "I have a craving", systemImageName: "lifebuoy")
    }
}

/// Home Screen quick action ("I have a craving") — warm and cold launch.
final class SystemAppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let c = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        c.delegateClass = SystemSceneDelegate.self
        return c
    }
}

final class SystemSceneDelegate: NSObject, UIWindowSceneDelegate {
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        if let item = connectionOptions.shortcutItem { handle(item) }
    }
    func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem) async -> Bool {
        await MainActor.run { handle(shortcutItem) }
    }
    @discardableResult @MainActor private func handle(_ item: UIApplicationShortcutItem) -> Bool {
        guard let url = SystemShared.link(forQuickAction: item.type) else { return false }
        Links.open(url); return true
    }
}

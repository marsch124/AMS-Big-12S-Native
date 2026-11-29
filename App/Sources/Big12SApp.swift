import SwiftUI
import UserNotifications

@main
struct Big12SApp: App {
    @StateObject private var store = Store.shared
    init() { UNUserNotificationCenter.current().delegate = NotificationRouter.shared }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .onAppear { UIApplication.shared.isIdleTimerDisabled = store.flag("keepAwake") }
                .onChange(of: store.flag("keepAwake")) { _, on in UIApplication.shared.isIdleTimerDisabled = on }
        }
        .commands { AppCommands() }
    }
}

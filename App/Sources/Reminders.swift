import Foundation
import UserNotifications
import SwiftUI

/// Every reminder the app can give, kept on THIS device (a phone rings, an iPad need not). Each one opens a page when tapped.
/// Morning passage · Step 10 evening review · Step 11 morning and evening · before a regular group · after a craving (20 min).
enum Reminders {
    struct Daily: Identifiable, Hashable {
        let id: String          // also the notification id and the UserDefaults key prefix
        let title: String       // as shown in Settings › Reminders
        let body: String        // the notification's words
        let route: String       // big12s:// link it opens
        let defaultTime: String // "07:30"
    }

    static let daily: [Daily] = [
        Daily(id: "rem.passage", title: "Today's passage", body: "Today's passage is waiting.", route: "big12s://today", defaultTime: "07:30"),
        Daily(id: "rem.step11.morning", title: "Step 11 — morning", body: "A moment with the morning words of step eleven.", route: "big12s://step/step11", defaultTime: "07:00"),
        Daily(id: "rem.step11.evening", title: "Step 11 — evening", body: "A moment with the evening words of step eleven.", route: "big12s://step/step11", defaultTime: "21:30"),
        Daily(id: "rem.step10", title: "Step 10 — evening review", body: "Time for the evening review.", route: "big12s://step/step10", defaultTime: "21:00"),
    ]

    // MARK: This device's choices

    static func isOn(_ id: String) -> Bool { UserDefaults.standard.bool(forKey: id + ".on") }
    static func time(_ id: String) -> String {
        UserDefaults.standard.string(forKey: id + ".time") ?? (daily.first { $0.id == id }?.defaultTime ?? "08:00")
    }

    static func set(_ r: Daily, on: Bool, time: String) async -> Bool {
        UserDefaults.standard.set(on, forKey: r.id + ".on")
        UserDefaults.standard.set(time, forKey: r.id + ".time")
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [r.id])
        guard on else { return true }
        guard await allowed() else { UserDefaults.standard.set(false, forKey: r.id + ".on"); return false }
        let p = time.split(separator: ":").compactMap { Int($0) }
        var when = DateComponents(); when.hour = p.first ?? 8; when.minute = p.count > 1 ? p[1] : 0
        try? await center.add(request(r.id, title: "Big 12S", body: r.body, route: r.route,
                                      trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: true)))
        return true
    }

    /// One reminder at a set moment (a group starting soon, a craving to close). Replaces any with the same id.
    static func once(id: String, at date: Date, title: String = "Big 12S", body: String, route: String) async {
        guard date > Date(), await allowed() else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        let secs = max(1, date.timeIntervalSinceNow)
        try? await center.add(request(id, title: title, body: body, route: route,
                                      trigger: UNTimeIntervalNotificationTrigger(timeInterval: secs, repeats: false)))
    }

    /// Weekly on a weekday (1 = Sunday … 7 = Saturday) at a time — for a regular group.
    static func weekly(id: String, weekday: Int, hour: Int, minute: Int, body: String, route: String) async {
        guard await allowed() else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        var when = DateComponents(); when.weekday = weekday; when.hour = hour; when.minute = minute
        try? await center.add(request(id, title: "Big 12S", body: body, route: route,
                                      trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: true)))
    }

    static func cancel(_ id: String) { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id]) }

    static func allowed() async -> Bool {
        let c = UNUserNotificationCenter.current()
        let s = await c.notificationSettings()
        if s.authorizationStatus == .notDetermined { return (try? await c.requestAuthorization(options: [.alert, .sound])) ?? false }
        return s.authorizationStatus == .authorized || s.authorizationStatus == .provisional
    }

    private static func request(_ id: String, title: String, body: String, route: String, trigger: UNNotificationTrigger) -> UNNotificationRequest {
        let c = UNMutableNotificationContent()
        c.title = title; c.body = body; c.sound = .default; c.userInfo = ["route": route]
        return UNNotificationRequest(identifier: id, content: c, trigger: trigger)
    }
}

/// Taps on a reminder open its page; reminders also show while the app is open.
final class NotificationRouter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationRouter()
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .sound] }
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        if let s = response.notification.request.content.userInfo["route"] as? String, let url = URL(string: s) {
            await MainActor.run { Links.open(url) }
        }
    }
}

/// big12s:// links — from the icon menu, Control Center, Siri, widgets, Live Activities and reminders.
/// big12s://craving · big12s://today · big12s://step/<id> · big12s://tradition/<id> · big12s://meeting · big12s://read/<sectionId>/<para> · big12s://notes · big12s://gratitude
enum Links {
    @MainActor static func open(_ url: URL) {
        guard url.scheme == "big12s" else { return }
        let r = Router.shared
        let parts = url.pathComponents.filter { $0 != "/" }
        switch url.host ?? "" {
        case "craving": r.tab = .today; r.paths[.today] = [.craving]
        case "today": r.tab = .today; r.paths[.today] = []
        case "step": if let id = parts.first { r.tab = .steps; r.paths[.steps] = [.step(id)] }
        case "tradition": if let id = parts.first { r.tab = .steps; r.paths[.steps] = [.tradition(id)] }
        case "meeting": r.tab = .today; r.paths[.today] = [.meeting]
        case "read": if let s = parts.first { r.read(s, para: parts.count > 1 ? Int(parts[1]) : nil) }
        case "notes": r.tab = .notes; r.paths[.notes] = []
        case "gratitude": r.tab = .today; r.paths[.today] = [.gratitude]
        case "groups": r.tab = .today; r.paths[.today] = [.meeting, .groups]
        case "service": r.tab = .today; r.paths[.today] = [.meeting, .service]
        default: break
        }
    }
}

/// Settings › Reminders — every daily reminder on this device, with its time.
struct RemindersSection: View {
    @State private var refresh = 0
    @State private var denied = false
    var body: some View {
        Section {
            ForEach(Reminders.daily) { r in
                let on = Reminders.isOn(r.id)
                HStack {
                    Toggle(r.title, isOn: Binding(get: { on }, set: { v in Task { denied = !(await Reminders.set(r, on: v, time: Reminders.time(r.id))); refresh += 1 } }))
                        .accessibilityIdentifier(r.id)
                    if on {
                        DatePicker("", selection: Binding(get: { date(Reminders.time(r.id)) }, set: { d in
                            Task { _ = await Reminders.set(r, on: true, time: hhmm(d)); refresh += 1 }
                        }), displayedComponents: .hourAndMinute).labelsHidden()
                    }
                }
            }
            if denied { Text("Notifications are off for Big 12S. Turn them on in iPhone Settings › Notifications.").font(.footnote).foregroundStyle(.orange) }
        } header: { Text("Reminders") } footer: {
            Text("On this device only. A tap on a reminder opens its page. Regular groups have their own reminder on the meeting screen.")
        }
        .id(refresh)
    }
    private func date(_ s: String) -> Date {
        let p = s.split(separator: ":").compactMap { Int($0) }
        return Calendar.current.date(bySettingHour: p.first ?? 8, minute: p.count > 1 ? p[1] : 0, second: 0, of: Date()) ?? Date()
    }
    private func hhmm(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }
}

import Foundation
import UserNotifications

/// Fires macOS notifications only on health *transitions*, never on steady
/// state — otherwise every poll of a down service would spam the user.
final class NotificationService {
    private var lastLevelByKey: [String: HealthLevel] = [:]

    /// UNUserNotificationCenter requires a real .app bundle — calling it from a
    /// bare `swift run` executable throws (bundleProxyForCurrentProcess is nil)
    /// and crashes the app. Gate every access on there being a bundle identifier
    /// so the app runs (without notifications) even unbundled.
    private var notificationsAvailable: Bool {
        Bundle.main.bundleIdentifier != nil
    }

    func requestAuthorizationIfNeeded() {
        guard notificationsAvailable else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func notifyIfTransitioned(key: String, serverName: String, componentName: String, newLevel: HealthLevel) {
        let previous = lastLevelByKey[key]
        lastLevelByKey[key] = newLevel

        guard previous != nil, previous != newLevel else { return }
        guard newLevel == .critical || newLevel == .unreachable else { return }
        guard notificationsAvailable else { return }

        let content = UNMutableNotificationContent()
        content.title = "\(serverName) — \(componentName)"
        content.body = newLevel.label
        content.sound = .default

        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}

import Foundation
import UserNotifications

/// The phone's notifications.
struct SystemAlertCenter: AlertCenter {
    private var center: UNUserNotificationCenter { .current() }

    func permission() async -> AlertPermission {
        #if DEBUG
            // A UI test cannot take a permission back that an earlier test was given.
            if ProcessInfo.processInfo.arguments.contains("-notificationsDenied") { return .denied }
        #endif
        return switch await center.notificationSettings().authorizationStatus {
        case .notDetermined: .notAsked
        case .denied: .denied
        default: .allowed
        }
    }

    func askForPermission() async -> AlertPermission {
        // It throws for the same reasons for which the status says no.
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
        return await permission()
    }

    func post(_ message: AlertMessage, at date: Date?) async throws {
        let content = UNMutableNotificationContent()
        content.title = message.title
        content.body = message.body
        content.sound = .default
        content.threadIdentifier = "budgets"
        content.userInfo = BudgetLink.userInfo(for: message.category)
        let seconds = date.map { max($0.timeIntervalSinceNow, 1) }
        let trigger = seconds.map { UNTimeIntervalNotificationTrigger(timeInterval: $0, repeats: false) }
        try await center.add(UNNotificationRequest(identifier: message.id, content: content, trigger: trigger))
    }

    func remove(_ ids: [String]) async {
        guard !ids.isEmpty else { return }
        center.removePendingNotificationRequests(withIdentifiers: ids)
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }

    func waiting() async -> Set<String> { Set(await center.pendingNotificationRequests().map(\.identifier)) }

    func removeAll() {
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }
}

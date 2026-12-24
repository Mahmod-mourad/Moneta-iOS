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
        try await center.add(Self.request(message.id, content, at: date))
    }

    func move(_ id: String, to date: Date) async throws {
        guard let old = await center.pendingNotificationRequests().first(where: { $0.identifier == id }) else { return }
        // The same identifier replaces the old one.
        try await center.add(Self.request(id, old.content, at: date))
    }

    static func request(_ id: String, _ content: UNNotificationContent, at date: Date?) -> UNNotificationRequest {
        guard let date, let content = content.mutableCopy() as? UNMutableNotificationContent else {
            return UNNotificationRequest(identifier: id, content: content, trigger: nil)
        }
        // A trigger with an interval only tells when it would come if it started now.
        content.userInfo[dateKey] = date
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(date.timeIntervalSinceNow, 1), repeats: false)
        return UNNotificationRequest(identifier: id, content: content, trigger: trigger)
    }

    static func date(of request: UNNotificationRequest) -> Date {
        request.content.userInfo[dateKey] as? Date ?? .distantPast
    }

    private static let dateKey = "date"

    func remove(_ ids: [String]) async {
        guard !ids.isEmpty else { return }
        center.removePendingNotificationRequests(withIdentifiers: ids)
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }

    func waiting() async -> [String: Date] {
        let requests = await center.pendingNotificationRequests()
        return Dictionary(requests.map { ($0.identifier, Self.date(of: $0)) }) { $1 }
    }

    func removeAll() {
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }
}

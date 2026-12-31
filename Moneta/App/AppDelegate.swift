import AppIntents
import Budgets
import Core
import Transfers
import UIKit
import UserNotifications

/// The callbacks that only exist here: taps on a notification, and pushes from a server.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    let environment = AppEnvironment.make()
    private let logger = AppLogger.make(category: "push")

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // For the shortcut that opens a note.
        AppDependencyManager.shared.add(dependency: self.environment.router)
        // Before this returns, or a tap that starts the app is lost.
        UNUserNotificationCenter.current().delegate = self
        // Never asks the person anything. Without a paid Apple account it fails, and the app works without it.
        application.registerForRemoteNotifications()
        return true
    }

    /// Also with the app open: the person may be on another screen.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }

    /// Not the async form of this method: that one tells the system it is done from another thread, and UIKit stops
    /// the app for it.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        let budget = BudgetLink(userInfo: userInfo)
        let transfer = TransferLink(userInfo: userInfo)
        // The system calls this on the main thread.
        MainActor.assumeIsolated {
            if let budget { environment.router.receive(.budget(budget)) }
            if let transfer { environment.router.receive(.transfer(transfer)) }
        }
        completionHandler()
    }

    /// A silent push says only that something changed. What it is comes from the server, over the normal session.
    func application(
        _ application: UIApplication, didReceiveRemoteNotification userInfo: [AnyHashable: Any]
    ) async -> UIBackgroundFetchResult {
        await environment.syncInBackground() ? .newData : .noData
    }

    func application(
        _ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        // The mock API sends no pushes, so the token has nowhere to go (ADR 028).
        logger.info("Registered for remote notifications")
    }

    func application(
        _ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: any Error
    ) {
        logger.info("Remote notifications are not available")
    }
}

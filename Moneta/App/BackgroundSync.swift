import BackgroundTasks
import Core
import Foundation
import Sync

/// Asks the system to wake the app for a short sync. The system decides if and when that happens, often hours later
/// or never, so it is a bonus: everything unsent is also sent the next time the app is opened.
enum BackgroundSync {
    static let taskID = "com.moneta.app.sync"

    /// Call when the app goes to the background. Asks only when there is something to send.
    static func schedule(for sync: SyncEngine) async {
        guard await sync.hasUnsentEdits() else { return }
        let request = BGAppRefreshTaskRequest(identifier: taskID)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            // Always on the simulator, and on a phone where Background App Refresh is off.
            AppLogger.make(category: "sync").info("A background sync could not be scheduled")
        }
    }
}

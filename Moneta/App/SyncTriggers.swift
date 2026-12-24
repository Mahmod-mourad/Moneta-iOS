import Core
import Sync

/// Starts a sync when the network comes back. The first value only says how things are.
struct SyncTriggers {
    let sync: SyncEngine
    let connectivity: any ConnectivityMonitoring

    /// Runs until its task is cancelled.
    func watchConnectivity() async {
        var wasOffline = false
        for await isOnline in connectivity.updates() {
            if isOnline, wasOffline { await sync.sync() }
            wasOffline = !isOnline
        }
    }
}

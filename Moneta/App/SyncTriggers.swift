import Core
import Sync

/// Starts a sync when the app is opened and when the network comes back.
struct SyncTriggers {
    let sync: SyncEngine
    let connectivity: any ConnectivityMonitoring

    /// Syncs once, and then calls `afterRun` whenever a run ends, whoever started it: an edit, a pull to refresh, the
    /// network. Also after one that failed. Runs until its task is cancelled.
    @MainActor
    func syncAndWatch(afterRun: @MainActor () async -> Void) async {
        // Listening first, so that the end of a short run is not missed.
        let statuses = await sync.statuses(of: "")
        async let first: Void = sync.sync()
        var wasSyncing = false
        for await status in statuses {
            let isSyncing = status.phase == .syncing
            if wasSyncing, !isSyncing { await afterRun() }
            wasSyncing = isSyncing
        }
        await first
    }

    /// The first value only says how things are. Runs until its task is cancelled.
    func watchConnectivity() async {
        var wasOffline = false
        for await isOnline in connectivity.updates() {
            if isOnline, wasOffline { await sync.sync() }
            wasOffline = !isOnline
        }
    }
}

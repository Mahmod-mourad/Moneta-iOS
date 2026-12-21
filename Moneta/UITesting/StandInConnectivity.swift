#if DEBUG
    import Core
    import Foundation

    /// With `-uiTesting -standInOfflineAfter 6` the app is told it is online, then, 6 seconds
    /// later, that it is offline, for every screen. It stands in for `NWPathMonitor`, which a test cannot switch off,
    /// so it proves the screens react to the signal, not that the system monitor works.
    struct StandInConnectivity: ConnectivityMonitoring {
        let seconds: Double
        private let started = Date()

        init?(arguments: [String]) {
            guard arguments.contains("-uiTesting"),
                  let flag = arguments.firstIndex(of: "-standInOfflineAfter"),
                  arguments.indices.contains(flag + 1), let seconds = Double(arguments[flag + 1])
            else { return nil }
            self.seconds = seconds
        }

        func updates() -> AsyncStream<Bool> {
            // Every screen that asks gets the same answer for the same moment, like the real monitor.
            let remaining = seconds - Date().timeIntervalSince(started)
            return AsyncStream { continuation in
                continuation.yield(remaining > 0)
                guard remaining > 0 else { return continuation.finish() }
                let task = Task {
                    try? await Task.sleep(for: .seconds(remaining))
                    continuation.yield(false)
                }
                continuation.onTermination = { _ in task.cancel() }
            }
        }
    }
#endif

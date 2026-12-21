import Foundation
import Network

/// Whether the device has a network path. It cannot tell whether our server answers.
public protocol ConnectivityMonitoring: Sendable {
    /// The current value first, then every change, until the task is cancelled.
    func updates() -> AsyncStream<Bool>
}

public struct NetworkPathConnectivity: ConnectivityMonitoring {
    public init() {}

    public func updates() -> AsyncStream<Bool> {
        AsyncStream { continuation in
            let monitor = NWPathMonitor()
            monitor.pathUpdateHandler = { continuation.yield($0.status == .satisfied) }
            continuation.onTermination = { _ in monitor.cancel() }
            monitor.start(queue: DispatchQueue(label: "com.moneta.connectivity"))
        }
    }
}

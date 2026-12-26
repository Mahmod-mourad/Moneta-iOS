import Foundation
import MetricKit

/// Turns what MetricKit delivers, about once a day on a real phone, into `HealthReport`s.
/// iOS 27 has a newer `MetricManager`. This one also covers iOS 26, which the app supports (ADR 024).
public final class MetricKitListener: NSObject, MXMetricManagerSubscriber {
    private let store: HealthReportStore

    public init(store: HealthReportStore) {
        self.store = store
        super.init()
    }

    public func start() {
        MXMetricManager.shared.add(self)
    }

    public func didReceive(_ payloads: [MXMetricPayload]) {
        save(payloads.map { HealthReport($0) })
    }

    public func didReceive(_ payloads: [MXDiagnosticPayload]) {
        save(payloads.map { HealthReport($0) })
    }

    /// The payloads are not `Sendable`, so they are read here, on MetricKit's own queue.
    private func save(_ reports: [HealthReport]) {
        Task { [store] in await store.add(reports) }
    }
}

import Foundation
import Insights
import Observability
import Transfers

/// Connects what the features report to the counters on this phone. Nothing is sent anywhere (ADR 024).
@MainActor
final class Telemetry {
    let events: EventCounter
    let health: HealthReportStore
    private let listener: MetricKitListener
    /// One after the other, so that clearing at log out cannot be overtaken by an older event.
    private var last: Task<Void, Never>?

    init(folder: URL) {
        events = EventCounter(folder: folder)
        health = HealthReportStore(folder: folder)
        listener = MetricKitListener(store: health)
    }

    func start() { listener.start() }

    func count(_ event: AnalyticsEvent) {
        enqueue { [events] in await events.record(event) }
    }

    /// At log out: how the last person used the app is not for the next one.
    func clearEvents() {
        enqueue { [events] in await events.clear() }
    }

    /// Everything counted so far is written.
    func finish() async { await last?.value }

    private func enqueue(_ work: @escaping @Sendable () async -> Void) {
        last = Task { [last] in
            await last?.value
            await work()
        }
    }
}

extension AnalyticsEvent {
    init(_ result: TransferResult) {
        switch result {
        case .completed: self = .transfer(.completed)
        case .refused: self = .transfer(.refused)
        case .declined: self = .transfer(.declined)
        case .unknown: self = .transfer(.unknown)
        }
    }

    init(_ event: InsightsEvent) {
        switch event {
        case let .questionAnswered(usedModel): self = .question(usedModel ? .answeredWithModel : .answeredByRules)
        case .questionUnclear: self = .question(.unclear)
        case .questionIncomplete: self = .question(.incomplete)
        case .questionFailed: self = .question(.failed)
        case .suggestionAccepted: self = .suggestion(.accepted)
        case .suggestionDismissed: self = .suggestion(.dismissed)
        }
    }

    init(_ tab: AppTab) {
        switch tab {
        case .home: self = .screen(.home)
        case .transactions: self = .screen(.transactions)
        case .transfer: self = .screen(.transfer)
        case .settings: self = .screen(.settings)
        }
    }
}

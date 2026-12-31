import Foundation
import Insights
import Observability
import Transfers

/// Reports from MetricKit about the app, not about a person, so they stay after a log out (ADR 024).
@MainActor
final class Telemetry {
    let health: HealthReportStore
    private let listener: MetricKitListener

    init(folder: URL) {
        health = HealthReportStore(folder: folder)
        listener = MetricKitListener(store: health)
    }

    func start() { listener.start() }
}

/// What one signed-in person did, as counts in their own folder. Nothing is sent anywhere (ADR 024).
@MainActor
final class SessionCounts {
    /// Nil when the person has no folder. Then nothing is counted.
    private let events: EventCounter?
    private var isClosed = false
    /// One after the other, so that the last step of `close()` is the last thing that happens.
    private var last: Task<Void, Never>?

    init(folder: URL?) {
        events = folder.map { EventCounter(folder: $0.appending(path: "Counts")) }
    }

    /// A transfer or a question may finish after its person has logged out. It is not counted then.
    func count(_ event: AnalyticsEvent) {
        guard !isClosed else { return }
        enqueue { await $0.record(event) }
    }

    /// At log out, or when someone else signs in.
    func close() {
        guard !isClosed else { return }
        isClosed = true
        enqueue { await $0.clear() }
    }

    /// Everything counted so far is written.
    func finish() async { await last?.value }

    func all() async -> EventCounter.Counts {
        await finish()
        return await events?.all() ?? [:]
    }

    private func enqueue(_ work: @escaping @Sendable (EventCounter) async -> Void) {
        guard let events else { return }
        last = Task { [last] in
            await last?.value
            await work(events)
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
        case .bankAnswered: self = .question(.answeredByBank)
        case .bankFailed: self = .question(.bankFailed)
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

import Foundation
@testable import Moneta
import Observability
import Testing
import Transfers

@MainActor
struct TelemetryTests {
    private func makeTelemetry() -> Telemetry {
        Telemetry(folder: URL.temporaryDirectory.appending(path: "telemetry-\(UUID().uuidString)"))
    }

    @Test func eventsAreCountedInOrderAndClearedAtLogOut() async {
        let telemetry = makeTelemetry()
        for tab in AppTab.allCases { telemetry.count(AnalyticsEvent(tab)) }
        telemetry.clearEvents()
        telemetry.count(.sessionOpened)
        await telemetry.finish()
        #expect(await telemetry.events.all().values.map(\.self) == [["sessionOpened": 1]])
    }

    @Test func eachTransferResultHasItsOwnEvent() {
        let results: [TransferResult] = [.completed, .refused, .declined, .unknown]
        #expect(results.map { AnalyticsEvent($0).name } == [
            "transfer.completed", "transfer.refused", "transfer.declined", "transfer.unknown"
        ])
    }

    @Test func theBundledFlagsTurnEverythingOnAndAnArgumentTurnsOneOff() {
        #expect(AppEnvironment.flags(for: []) == FeatureFlags())
        let flags = AppEnvironment.flags(for: ["-flagOff", "askMoneta"])
        #expect(!flags.isOn(.askMoneta))
        #expect(flags.isOn(.categorySuggestions))
    }
}

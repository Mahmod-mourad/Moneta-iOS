@testable import Auth
import Foundation
import Insights
@testable import Moneta
import Observability
import Testing
import Transfers

@MainActor
struct TelemetryTests {
    private func makeEnvironment() -> AppEnvironment { AppEnvironment.make(arguments: ["-uiTesting"]) }

    private func user(_ id: String) -> SessionUser { SessionUser(id: id) }

    @Test func aSessionCountsWhatHappensInIt() async {
        let counts = makeEnvironment().session(for: user("a")).counts
        for tab in AppTab.allCases { counts.count(AnalyticsEvent(tab)) }
        #expect(await counts.all().values.map { $0.values.reduce(0, +) } == [5])
    }

    /// A slow transfer can end after its person has left. It belongs to nobody's counts then.
    @Test func aLogOutClearsTheCountsAndNothingLateIsAdded() async {
        let environment = makeEnvironment()
        let first = environment.session(for: user("a")).counts
        environment.removeSavedData()
        first.count(.transfer(.completed))
        #expect(await first.all().isEmpty)
        let second = environment.session(for: user("a")).counts
        #expect(await second.all().values.map(\.self) == [["sessionOpened": 1]])
    }

    /// An expired session has no log out.
    @Test func theNextPersonDoesNotGetTheCountsOfAnExpiredSession() async {
        let environment = makeEnvironment()
        let first = environment.session(for: user("a")).counts
        first.count(.screen(.ask))
        await first.finish()
        let second = environment.session(for: user("b")).counts
        first.count(.transfer(.unknown))
        #expect(await first.all().isEmpty)
        #expect(await second.all().values.map(\.self) == [["sessionOpened": 1]])
    }

    @Test func eachInsightsEventHasItsOwnName() {
        let events: [(InsightsEvent, String)] = [
            (.questionAnswered(usedModel: true), "question.answeredWithModel"),
            (.questionAnswered(usedModel: false), "question.answeredByRules"),
            (.bankAnswered, "question.answeredByBank"),
            (.bankFailed, "question.bankFailed"),
            (.questionUnclear, "question.unclear"), (.questionIncomplete, "question.incomplete"),
            (.questionFailed, "question.failed"), (.suggestionAccepted, "suggestion.accepted"),
            (.suggestionDismissed, "suggestion.dismissed")
        ]
        for (event, name) in events { #expect(AnalyticsEvent(event).name == name) }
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

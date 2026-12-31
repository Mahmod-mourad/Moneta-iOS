import Foundation

/// The bank's assistant. It gets the question itself, so it is only asked when the person says so.
protocol BankAssistant: Sendable {
    /// - Throws: `BankProblem`, or `CancellationError`.
    func ask(
        _ question: String, timeZone: TimeZone, onLookUp: @escaping @Sendable (BankLookUp) async -> Void
    ) async throws -> BankAnswer
}

struct AskBankUseCase: Sendable {
    /// The limit of the server. A longer question would be refused as a whole.
    static let longestQuestion = 500

    let assistant: any BankAssistant
    /// Where "last month" begins and ends for the person.
    var timeZone: @Sendable () -> TimeZone = { .current }

    func execute(
        _ question: String, onLookUp: @escaping @Sendable (BankLookUp) async -> Void
    ) async throws -> BankAnswer {
        try await assistant.ask(
            String(question.prefix(Self.longestQuestion)), timeZone: timeZone(), onLookUp: onLookUp
        )
    }
}

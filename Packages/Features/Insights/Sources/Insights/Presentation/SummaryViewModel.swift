import Observation

@MainActor
@Observable
final class SummaryViewModel {
    private(set) var summary: MonthlySummary?
    private let summarize: SummarizeMonthUseCase

    init(summarize: SummarizeMonthUseCase) {
        self.summarize = summarize
    }

    /// A failure hides the card: the rest of the screen still works.
    func load() async {
        summary = try? await summarize.execute()
    }
}

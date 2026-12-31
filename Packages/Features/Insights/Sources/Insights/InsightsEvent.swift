/// What happened, without the question, the shop or the category, so the app can count it.
public enum InsightsEvent: Sendable, Equatable {
    case questionAnswered(usedModel: Bool)
    case questionUnclear
    case questionIncomplete
    case questionFailed
    case bankAnswered
    case bankFailed
    case suggestionAccepted
    case suggestionDismissed

    init(_ outcome: AskOutcome) {
        switch outcome {
        case let .answer(answer): self = .questionAnswered(usedModel: answer.usedModel)
        case .unclear: self = .questionUnclear
        case .incomplete: self = .questionIncomplete
        }
    }
}

import SwiftUI

enum BankAssistantStrings {
    static func lookUpKey(_ lookUp: BankLookUp?) -> String {
        "insights.bank.lookUp." + (lookUp?.rawValue ?? "start")
    }

    static func problemKey(_ problem: BankProblem) -> String {
        "insights.bank.problem." + problem.rawValue
    }

    /// What stands in place of the words when the bank did not let them through.
    static func words(_ answer: BankAnswer, locale: Locale) -> String {
        if let text = answer.text { return text.withIsolatedNumbers }
        let key = answer.figures.isEmpty ? "insights.bank.noAnswer" : "insights.bank.noWords"
        return InsightsStrings.string(key, locale: locale)
    }

    /// What VoiceOver says when the state changes. Nil when there is nothing to say.
    static func announcement(_ state: BankAssistantViewModel.State, locale: Locale) -> String? {
        switch state {
        case .idle: nil
        case let .asking(lookUp): InsightsStrings.string(lookUpKey(lookUp), locale: locale)
        case let .answered(answer): words(answer, locale: locale)
        case let .failed(problem): InsightsStrings.string(problemKey(problem), locale: locale)
        }
    }
}

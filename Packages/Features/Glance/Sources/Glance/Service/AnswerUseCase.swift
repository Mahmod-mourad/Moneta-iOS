import Core
import Foundation

/// The sentence for a question to Siri or Shortcuts, from the same numbers as the widgets.
struct AnswerUseCase: Sendable {
    enum Question: Sendable { case balance, monthSpending }

    let store: GlanceStore

    /// - Parameter locale: The language of the phone and not the one chosen in the app: Siri speaks with the phone's voice,
    ///   and the question was asked in it.
    func execute(_ question: Question, now: Date, locale: Locale = .current) -> String {
        // The entry knows whether the month is over and whether the numbers are old.
        guard let entry = GlanceTimeline.entries(for: store.read(), seen: [], now: now).first else { return "" }
        let text = GlanceText(locale)
        guard case let .shown(numbers, isOld) = entry.state else {
            return text(entry.state == .hidden ? "glance.answer.hidden" : "glance.answer.empty")
        }
        let (amount, sum): (Money?, GlanceNumbers.Sum) = question == .balance
            ? (numbers.total, .total) : (numbers.monthSpending, .monthSpending)
        guard let amount else { return text("glance.answer.unknown") }
        let key = question == .balance ? "glance.answer.balance" : "glance.answer.spending"
        var sentences = [text(key, amount.formatted(locale: text.locale))]
        if numbers.converted.contains(sum) { sentences.append(text("glance.answer.converted")) }
        if isOld, let savedAt = entry.savedAt { sentences.append(text("glance.answer.old", text.day(savedAt))) }
        return sentences.joined(separator: " ")
    }
}

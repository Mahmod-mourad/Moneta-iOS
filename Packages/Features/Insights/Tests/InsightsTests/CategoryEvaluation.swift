import Foundation
import Testing
@testable import Insights

/// A measurement on synthetic names, run by hand with `TEST_RUNNER_MODEL_EVAL=1`.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["MODEL_EVAL"] != nil))
struct CategoryEvaluation {
    private struct Score {
        var total = 0, answered = 0, right = 0

        mutating func add(_ answer: String?, expected: String) {
            total += 1
            answered += answer == nil ? 0 : 1
            right += answer == expected ? 1 : 0
        }

        var line: String { "right \(right)/\(total), answered \(answered), right of answered \(right)/\(answered)" }
    }

    @Test func report() async {
        var scores: [String: Score] = [:]
        for (expected, list) in categoryFixtures {
            for (index, merchant) in list.split(separator: "|").map(String.init).enumerated() {
                let language = index < 6 ? "en" : "ar"
                let keyword = KeywordCategorizer.category(for: merchant)
                let model = try? await OnDeviceCategorizer().category(for: merchant)
                let shown = SuggestionPolicy.suggestion(current: "", keyword: keyword, model: model)
                scores["keywords \(language)", default: Score()].add(keyword, expected: expected)
                scores["model    \(language)", default: Score()].add(model, expected: expected)
                scores["shown    \(language)", default: Score()].add(shown?.category, expected: expected)
            }
        }
        for (name, score) in scores.sorted(by: { $0.key < $1.key }) { print("EVAL \(name): \(score.line)") }
    }
}

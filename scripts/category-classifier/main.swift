// Measures a Create ML text classifier on the category fixtures (ADR 022). Nothing it makes ships.
//   scripts/category-classifier/run.sh [maxent|bert]
import CreateML
import Foundation

struct Sample {
    let text: String
    let category: String
    let isArabic: Bool
}

func samples(_ lists: [(category: String, text: String)]) -> [Sample] {
    lists.flatMap { list in
        list.text.split(separator: "|").map { name in
            let text = name.trimmingCharacters(in: .whitespacesAndNewlines)
            let isArabic = text.unicodeScalars.contains { (0x0600...0x06FF).contains($0.value) }
            return Sample(text: text, category: list.category, isArabic: isArabic)
        }
    }
}

func train(_ rows: [Sample], _ algorithm: MLTextClassifier.ModelAlgorithmType) throws -> MLTextClassifier {
    var parameters = MLTextClassifier.ModelParameters(validation: .none)
    parameters.algorithm = algorithm
    return try MLTextClassifier(
        trainingData: Dictionary(grouping: rows, by: \.category).mapValues { $0.map(\.text) }, parameters: parameters
    )
}

func report(_ name: String, _ results: [(sample: Sample, answer: String?)]) {
    for isArabic in [false, true] {
        let rows = results.filter { $0.sample.isArabic == isArabic }
        let right = rows.count { $0.answer == $0.sample.category }
        let answered = rows.count { $0.answer != nil }
        print("EVAL \(name) \(isArabic ? "ar" : "en"): right \(right)/\(rows.count), answered \(answered)")
    }
}

let useBERT = CommandLine.arguments.dropFirst().first == "bert"
let algorithm: MLTextClassifier.ModelAlgorithmType = useBERT
    ? .transferLearning(.bertEmbedding, revision: 1) : .maxEnt(revision: 1)
let label = useBERT ? "bert" : "maxent"
let training = samples(trainingNames.map { ($0.category, $0.names) })
let fixtures = samples(categoryFixtures.map { ($0.category, $0.merchants) })
let seen = Set(training.map { $0.text.lowercased() })
let overlap = fixtures.filter { seen.contains($0.text.lowercased()) }
precondition(overlap.isEmpty, "Training names in the test set: \(overlap.map(\.text))")
print("training \(training.count), test \(fixtures.count)")

let clock = ContinuousClock()
var model: MLTextClassifier?
let trainingTime = try clock.measure { model = try train(training, algorithm) }
guard let model else { fatalError("No model") }
var results: [(sample: Sample, answer: String?)] = []
let time = try clock.measure {
    results = try fixtures.map { ($0, try model.prediction(from: $0.text)) }
}
report("\(label) trained on the separate list", results)

/// A model always answers. With a confidence limit it can stay silent, as the app does.
for limit in [0.5, 0.8] {
    report("\(label) confidence over \(limit)", try fixtures.map { sample in
        let best = try model.predictionWithConfidence(from: sample.text).max { $0.value < $1.value }
        return (sample, best.flatMap { $0.value > limit ? $0.key : nil })
    })
}

let file = URL.temporaryDirectory.appending(path: "categories-\(label).mlmodel")
try model.write(to: file)
let size = try FileManager.default.attributesOfItem(atPath: file.path)[.size] as? Int ?? 0
print("EVAL \(label): training \(trainingTime), \(time / fixtures.count) per name on this Mac, \(size / 1024) KB")

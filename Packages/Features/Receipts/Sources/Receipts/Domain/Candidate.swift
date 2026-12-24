import CoreGraphics
import Core
import Foundation

/// Something that may be what was looked for. Never used before the person has seen it.
struct Candidate<Value: Equatable & Sendable>: Equatable, Sendable {
    enum Certainty: Equatable, Sendable { case high, medium, low }

    let value: Value
    /// 0 to 1. Points for how it was found, times how sure the recognizer is. Not a measured probability.
    let score: Double
    /// Where it is in the picture.
    let box: CGRect

    var certainty: Certainty { score >= 0.75 ? .high : score >= 0.45 ? .medium : .low }
}

/// What a receipt may say, the best guess first.
struct ReceiptReading: Equatable, Sendable {
    var totals: [Candidate<Decimal>] = []
    var currencies: [Candidate<Currency>] = []
    var dates: [Candidate<Date>] = []
    var merchants: [Candidate<String>] = []

    /// No amount and no date: probably not a receipt.
    var isEmpty: Bool { totals.isEmpty && dates.isEmpty }
}

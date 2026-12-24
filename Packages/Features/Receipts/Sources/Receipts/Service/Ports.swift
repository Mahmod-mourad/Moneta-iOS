import CoreGraphics
import Foundation

/// Reads the text in a picture.
protocol TextRecognizing: Sendable {
    func blocks(in jpeg: Data) async throws -> [TextBlock]
}

/// Turns any picture into the one that is kept.
protocol ImagePreparing: Sendable {
    /// Smaller, upright, and without what the camera wrote into it, such as the place.
    func prepare(_ data: Data) async throws -> Data
}

/// The receipts on this phone.
protocol ReceiptsRepository: Sendable {
    /// The newest first.
    func all() async throws -> [Receipt]
    func add(_ receipt: Receipt, jpeg: Data) async throws
    func link(_ id: UUID, to transactionID: String?) async throws
    func delete(_ id: UUID) async throws
    /// - Parameter pixels: The longest side. Nothing larger is ever put in memory.
    func image(_ id: UUID, pixels: Int) async throws -> CGImage
    func erase() async
}

enum ReceiptProblem: Error, Equatable {
    /// Not a picture, damaged, or far too large.
    case unreadableImage
    /// The person's folder could not be made.
    case nowhereToKeep
}

/// Loads transactions from a date on.
typealias TransactionsProvider = @Sendable (Date) async throws -> [ReceiptTransaction]

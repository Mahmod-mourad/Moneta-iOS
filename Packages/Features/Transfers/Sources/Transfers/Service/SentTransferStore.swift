/// Keeps the one transfer that has no answer yet, on the device. The Data layer implements it; tests fake it.
protocol SentTransferStore: Sendable {
    /// Throws when it is not safely on disk. Then nothing may be sent.
    func save(_ transfer: SentTransfer) throws
    /// Nil when there is none. Throws when there is one that cannot be read.
    func load() throws -> SentTransfer?
    func clear()
}

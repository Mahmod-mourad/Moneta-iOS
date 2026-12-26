import Foundation

/// Something to tell the person above the list. The same in both list implementations.
enum TransactionNotice: Hashable {
    case offline
    /// Older rows are being loaded; the list reaches back to this time.
    case loadingHistory(since: Date)
    case historyFailed(since: Date)
    /// The last refresh failed and the rows are saved ones.
    case savedData
    /// The search has older matches than the ones shown.
    case searchNewest
    case searchSaved
    /// Edits that the server does not have yet.
    case unsent(Int, isSending: Bool)
    /// Nothing is unsent, but changes made elsewhere could not be read.
    case notesNotUpdated
    /// Edits that wait for the person. `first` is one of them that can be opened.
    case needsAttention(Int, first: String?)
}

/// What goes under the last row.
enum TransactionFooter: Hashable {
    case loading
    case retry
}

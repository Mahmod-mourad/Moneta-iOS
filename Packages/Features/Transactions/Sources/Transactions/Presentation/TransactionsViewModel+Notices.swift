/// What is said above and under the list.
extension TransactionsViewModel {
    var notices: [TransactionNotice] {
        var notices: [TransactionNotice] = []
        if !isOnline { notices.append(.offline) }
        if syncStatus.needsAttention > 0 {
            let first = feed?.rows.first { $0.syncState == .needsAttention }?.id
            notices.append(.needsAttention(syncStatus.needsAttention, first: first))
        }
        if syncStatus.pending > 0 {
            notices.append(.unsent(syncStatus.pending, isSending: syncStatus.phase == .syncing))
        } else if case .waiting = syncStatus.phase, isOnline, failure == nil {
            notices.append(.notesNotUpdated)
        }
        if filter.isActive, let since = coveredSince {
            if isLoadingHistory {
                notices.append(.loadingHistory(since: since))
            } else if historyFailed {
                notices.append(.historyFailed(since: since))
            }
        }
        if trimmedQuery.isEmpty {
            if failure != nil, isOnline { notices.append(.savedData) }
        } else if search?.truncated == true {
            notices.append(.searchNewest)
        } else if search?.savedOnly == true {
            notices.append(.searchSaved)
        }
        return notices
    }

    var footer: TransactionFooter? {
        if isLoadingMore { return .loading }
        return moreFailed && trimmedQuery.isEmpty ? .retry : nil
    }
}

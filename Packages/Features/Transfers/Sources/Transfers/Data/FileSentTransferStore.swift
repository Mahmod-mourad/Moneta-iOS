import Core
import Foundation

/// One small file in the person's folder. It goes with the folder at log out, and is not in device backups.
struct FileSentTransferStore: SentTransferStore {
    /// Nil when the person has no folder. Nothing can be saved then, so nothing is sent.
    let folder: URL?

    private var file: URL? { folder?.appending(path: "transfer-in-flight.json") }

    func save(_ transfer: SentTransfer) throws {
        guard let file else { throw CocoaError(.fileNoSuchFile) }
        let data = try JSONEncoder().encode(SentTransferDTO(transfer))
        try data.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    func load() throws -> SentTransfer? {
        guard let file, FileManager.default.fileExists(atPath: file.path) else { return nil }
        let dto = try JSONDecoder().decode(SentTransferDTO.self, from: Data(contentsOf: file))
        guard let transfer = dto.transfer else { throw CocoaError(.fileReadCorruptFile) }
        return transfer
    }

    func clear() {
        guard let file, FileManager.default.fileExists(atPath: file.path) else { return }
        do {
            try FileManager.default.removeItem(at: file)
        } catch {
            // The next start asks the bank about it and finds the answer, so nothing goes wrong with money.
            AppLogger.make(category: "transfers").error("An answered transfer could not be removed from the device")
        }
    }
}

/// What is in the file. Amounts are text, as everywhere outside the app: a JSON number may pass through a Double.
private struct SentTransferDTO: Codable {
    private static let currentVersion = 2

    let version: Int
    let key: String
    let sentAt: Date
    let fromAccountID: String
    let amountText: String
    let currency: String
    let recipientName: String
    let ibanText: String
    let reference: String
    let quote: QuoteDTO
    let approval: ApprovalDTO

    init(_ sent: SentTransfer) {
        version = Self.currentVersion
        key = sent.key.value
        sentAt = sent.sentAt
        fromAccountID = sent.draft.fromAccountID
        amountText = sent.draft.amountText
        currency = sent.draft.currency.rawValue
        recipientName = sent.draft.recipientName
        ibanText = sent.draft.ibanText
        reference = sent.draft.reference
        quote = QuoteDTO(
            id: sent.quote.id, fromAccountId: sent.quote.fromAccountID,
            amount: sent.quote.amount.twoDecimals, currency: sent.quote.amount.currency.rawValue,
            rate: sent.quote.rate.map { "\($0)" }, fee: sent.quote.fee.twoDecimals,
            debitAmount: sent.quote.debit.twoDecimals,
            debitCurrency: sent.quote.debit.currency.rawValue, expiresAt: sent.quote.expiresAt
        )
        approval = ApprovalDTO(keyId: sent.approval.keyID, signature: sent.approval.signature)
    }

    /// Nil for a file of another version or with a value that makes no sense.
    var transfer: SentTransfer? {
        guard version == Self.currentVersion, !key.isEmpty, let currency = Currency(rawValue: currency),
              let price = TransferMapper.quote(from: quote)
        else { return nil }
        let draft = TransferDraft(
            fromAccountID: fromAccountID, amountText: amountText, currency: currency,
            recipientName: recipientName, ibanText: ibanText, reference: reference
        )
        return SentTransfer(
            draft: draft, quote: price, key: IdempotencyKey(key),
            approval: TransferApproval(keyID: approval.keyId, signature: approval.signature), sentAt: sentAt
        )
    }
}

import Foundation

struct QuoteRequestDTO: Encodable, Sendable {
    let fromAccountId: String
    let amount: String
    let currency: String
}

/// Also written to disk, as part of a transfer that has no answer yet.
struct QuoteDTO: Codable, Sendable {
    let id: String
    let fromAccountId: String
    let amount: String
    let currency: String
    let rate: String?
    let fee: String
    let debitAmount: String
    let debitCurrency: String
    let expiresAt: Date
}

struct RecipientDTO: Codable, Sendable {
    let name: String
    let iban: String
}

struct TransferRequestDTO: Encodable, Sendable {
    let quoteId: String
    let fromAccountId: String
    let amount: String
    let currency: String
    let recipient: RecipientDTO
    let reference: String
    let approval: ApprovalDTO
}

/// Also written to disk, because a transfer that is sent again needs the same signature.
struct ApprovalDTO: Codable, Sendable {
    let keyId: String
    let signature: String
}

struct SigningKeyRequestDTO: Encodable, Sendable {
    let publicKey: String
    let password: String?
}

struct SigningKeyDTO: Decodable, Sendable {
    let id: String
}

struct TransferDTO: Decodable, Sendable {
    let id: String
    let status: String
    let amount: String
    let currency: String
    let debitAmount: String
    let debitCurrency: String
    let fee: String
    let rate: String?
    let recipient: RecipientDTO
    let reference: String
    let createdAt: Date
    let updatedAt: Date
}

struct TransferListDTO: Decodable, Sendable {
    let items: [TransferDTO]
}

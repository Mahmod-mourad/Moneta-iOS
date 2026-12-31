import Foundation
import MonetaNetworking

enum TransferEndpoints {
    static func quote(_ body: QuoteRequestDTO) -> Endpoint<QuoteDTO> {
        .post("/transfer-quotes", body: body)
    }

    /// A transfer can take a moment to book, and a dropped answer is handled by looking it up by key,
    /// so the call gives up sooner than the client's default.
    static func submit(_ body: TransferRequestDTO, key: IdempotencyKey) -> Endpoint<TransferDTO> {
        .post("/transfers", body: body, headers: ["Idempotency-Key": key.value], timeout: .seconds(15))
    }

    static func registerKey(_ body: SigningKeyRequestDTO) -> Endpoint<SigningKeyDTO> {
        .post("/signing-keys", body: body)
    }

    static func status(id: String) -> Endpoint<TransferDTO> {
        .get("/transfers/\(id)")
    }

    static func lookup(key: IdempotencyKey) -> Endpoint<TransferListDTO> {
        .get("/transfers", query: [URLQueryItem(name: "idempotencyKey", value: key.value)])
    }
}

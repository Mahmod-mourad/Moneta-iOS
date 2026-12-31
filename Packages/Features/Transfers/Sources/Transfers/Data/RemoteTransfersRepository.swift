import Core
import Foundation
import MonetaNetworking
import NetworkingBridge

/// Talks to the bank's server. It sends nothing the Domain did not validate and confirm.
struct RemoteTransfersRepository: TransfersRepository {
    let client: APIClient
    let door: SessionDoor

    func quote(for transfer: ValidatedTransfer) async throws(TransferError) -> Quote {
        let body = QuoteRequestDTO(
            fromAccountId: transfer.fromAccountID,
            amount: transfer.amount.twoDecimals,
            currency: transfer.amount.currency.rawValue
        )
        let dto: QuoteDTO
        do {
            dto = try await send(TransferEndpoints.quote(body))
        } catch {
            throw TransferErrorClassifier.classifyRead(error)
        }
        guard let quote = TransferMapper.quote(from: dto) else { throw .notSent(.unknown) }
        // The screen and the Face ID text show this quote, so it must be a quote for this request.
        guard quote.fromAccountID == transfer.fromAccountID, quote.amount == transfer.amount else {
            throw .notSent(.unknown)
        }
        return quote
    }

    func submit(_ confirmed: ConfirmedTransfer) async throws(TransferError) -> TransferReceipt {
        let transfer = confirmed.review.transfer
        let body = TransferRequestDTO(
            quoteId: confirmed.review.quote.id,
            fromAccountId: transfer.fromAccountID,
            amount: transfer.amount.twoDecimals,
            currency: transfer.amount.currency.rawValue,
            recipient: RecipientDTO(name: transfer.recipientName, iban: transfer.iban.value),
            reference: transfer.reference,
            approval: ApprovalDTO(keyId: confirmed.approval.keyID, signature: confirmed.approval.signature)
        )
        let dto: TransferDTO
        do {
            dto = try await send(TransferEndpoints.submit(body, key: confirmed.key))
        } catch {
            throw TransferErrorClassifier.classifySubmit(error)
        }
        // The server answered, so the transfer exists. A body this app cannot read changes nothing
        // about that, which is why it is an unknown outcome and not a failure.
        guard let receipt = TransferMapper.receipt(from: dto) else { throw .unknownOutcome }
        return receipt
    }

    func registerKey(_ publicKey: Data, password: String?) async throws(KeyRegistrationError) -> String {
        let body = SigningKeyRequestDTO(publicKey: publicKey.base64EncodedString(), password: password)
        do {
            return try await send(TransferEndpoints.registerKey(body)).id
        } catch APIError.forbidden {
            throw password == nil ? .passwordRequired : .wrongPassword
        } catch {
            throw .notRegistered(APIErrorMapping.translate(error) as? AppError ?? .unknown)
        }
    }

    func receipt(id: String) async throws(TransferError) -> TransferReceipt {
        let dto: TransferDTO
        do {
            dto = try await send(TransferEndpoints.status(id: id))
        } catch {
            throw TransferErrorClassifier.classifyRead(error)
        }
        guard let receipt = TransferMapper.receipt(from: dto) else { throw .notSent(.unknown) }
        return receipt
    }

    func receipt(forKey key: IdempotencyKey) async throws(TransferError) -> TransferReceipt? {
        let list: TransferListDTO
        do {
            list = try await send(TransferEndpoints.lookup(key: key))
        } catch {
            throw TransferErrorClassifier.classifyRead(error)
        }
        guard let first = list.items.first else { return nil }
        guard let receipt = TransferMapper.receipt(from: first) else { throw .unknownOutcome }
        return receipt
    }

    private func send<Response>(_ endpoint: Endpoint<Response>) async throws -> Response {
        guard !door.isClosed else { throw APIError.sessionExpired }
        return try await client.send(endpoint)
    }
}

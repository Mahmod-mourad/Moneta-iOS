#if DEBUG
    import Foundation
    import MonetaNetworking
    import Synchronization

    /// The transfer part of the stand-in bank, for UI tests. It keeps one ledger, so a balance on Home
    /// really changes after a transfer, and one transfer per key, like the real server.
    ///
    /// `-standInTransfer <mode>` picks the behaviour:
    /// `ok` (default), `insufficient`, `invalidIBAN`, `limit`, `conflictOnce`, `lostResponseOnce`,
    /// `unknownForever`, `declined`, `stayPending`.
    final class StandInTransfers: Sendable {
        private struct Saved: Sendable {
            let id: String
            let bodyData: Data
            let sentAt: Date
            let reads: Int

            var body: [String: Any] { StandInTransfers.json(bodyData) }
        }

        private struct Ledger {
            var mainBalanceCents = 482_035
            var saved: [String: Saved] = [:]
            var submits = 0
            var conflictServed = false
            var lostServed = false
        }

        private let mode: String
        private let ledger = Mutex(Ledger())

        init(arguments: [String]) {
            mode = arguments.firstIndex(of: "-standInTransfer")
                .flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil } ?? "ok"
        }

        /// The balance of the main account as the stand-in bank reports it.
        var mainBalance: String {
            let cents = ledger.withLock { $0.mainBalanceCents }
            return "\(cents / 100).\(String(format: "%02d", cents % 100))"
        }

        /// What was sent so far, newest first, as rows of the demo's history.
        var sent: [StandInDemo.Row] {
            ledger.withLock { Array($0.saved.values) }.sorted { $0.id > $1.id }.map { saved in
                let recipient = saved.body["recipient"] as? [String: Any]
                return StandInDemo.Row(
                    id: saved.id, bookedAt: saved.sentAt, merchant: recipient?["name"] as? String ?? "",
                    category: "Transfer", cents: -Self.cents(saved.body["amount"] as? String)
                )
            }
        }

        func handles(_ path: String) -> Bool {
            path == "/transfer-quotes" || path == "/transfers" || path.hasPrefix("/transfers/")
        }

        func respond(to request: URLRequest) throws -> HTTPResponse {
            let path = request.url?.path ?? ""
            switch (request.httpMethod ?? "GET", path) {
            case ("POST", "/transfer-quotes"): return quote(request)
            case ("POST", "/transfers"): return try submit(request)
            case ("GET", "/transfers"): return lookup(request)
            default: return status(of: String(path.dropFirst("/transfers/".count)))
            }
        }

        // MARK: Quote

        private func quote(_ request: URLRequest) -> HTTPResponse {
            let body = Self.json(request.httpBody)
            let amount = body["amount"] as? String ?? "0.00"
            let currency = body["currency"] as? String ?? "EUR"
            let json = """
            {"id":"qt_\(UUID().uuidString.prefix(8))","fromAccountId":"\(body["fromAccountId"] as? String ?? "")",
            "amount":"\(amount)","currency":"\(currency)","rate":null,"fee":"0.00","debitAmount":"\(amount)",
            "debitCurrency":"\(currency)","expiresAt":"2099-01-01T00:00:00.000Z"}
            """
            return HTTPResponse(status: 201, data: Data(json.utf8))
        }

        // MARK: Submit

        private func submit(_ request: URLRequest) throws -> HTTPResponse {
            let key = request.value(forHTTPHeaderField: "Idempotency-Key") ?? ""
            let body = Self.json(request.httpBody)
            if let existing = ledger.withLock({ $0.saved[key] }) {
                return HTTPResponse(status: 200, data: Data(Self.transfer(existing, status: "pending").utf8))
            }
            if let refusal = refusal(for: body) { return refusal }
            let cents = Self.cents(body["amount"] as? String)
            let outcome: Outcome = ledger.withLock { ledger in
                ledger.submits += 1
                if mode == "conflictOnce", !ledger.conflictServed {
                    ledger.conflictServed = true
                    return .conflict
                }
                ledger.mainBalanceCents -= cents
                let saved = Saved(
                    id: "trf_\(String(format: "%05d", ledger.submits))",
                    bodyData: request.httpBody ?? Data(),
                    sentAt: Date(),
                    reads: 0
                )
                ledger.saved[key] = saved
                if mode == "lostResponseOnce", !ledger.lostServed {
                    ledger.lostServed = true
                    return .lost
                }
                return mode == "unknownForever" ? .lost : .created(saved)
            }
            switch outcome {
            case .conflict: return Self.error(409, "balance_changed")
            case .lost: throw URLError(.networkConnectionLost)
            case let .created(saved): return HTTPResponse(
                    status: 201,
                    data: Data(Self.transfer(saved, status: "pending").utf8)
                )
            }
        }

        private enum Outcome {
            case conflict
            case lost
            case created(Saved)
        }

        private func refusal(for _: [String: Any]) -> HTTPResponse? {
            switch mode {
            case "insufficient": Self.error(422, "insufficient_funds")
            case "invalidIBAN": Self.error(422, "invalid_iban")
            case "limit": Self.error(422, "limit_exceeded")
            default: nil
            }
        }

        // MARK: Lookup and status

        private func lookup(_ request: URLRequest) -> HTTPResponse {
            if mode == "unknownForever" { return HTTPResponse(status: 500) }
            let key = URLComponents(url: request.url ?? URL(filePath: "/"), resolvingAgainstBaseURL: false)?
                .queryItems?.first { $0.name == "idempotencyKey" }?.value ?? ""
            guard let saved = ledger.withLock({ $0.saved[key] }) else {
                return HTTPResponse(status: 200, data: Data(#"{"items":[]}"#.utf8))
            }
            return HTTPResponse(
                status: 200,
                data: Data(#"{"items":[\#(Self.transfer(saved, status: "pending"))]}"#.utf8)
            )
        }

        private func status(of id: String) -> HTTPResponse {
            let result: (Saved, String)? = ledger.withLock { ledger in
                guard let key = ledger.saved.first(where: { $0.value.id == id })?.key, let saved = ledger.saved[key]
                else { return nil }
                ledger.saved[key] = Saved(
                    id: saved.id, bodyData: saved.bodyData, sentAt: saved.sentAt, reads: saved.reads + 1
                )
                // The first read says pending. A later one gives the final answer.
                let settled = saved.reads >= 1 && mode != "stayPending"
                let final = mode == "declined" ? "failed" : "completed"
                if settled, final == "failed", saved.reads == 1 {
                    ledger.mainBalanceCents += Self.cents(saved.body["amount"] as? String)
                }
                return (saved, settled ? final : "pending")
            }
            guard let (saved, state) = result else { return Self.error(404, "not_found") }
            return HTTPResponse(status: 200, data: Data(Self.transfer(saved, status: state).utf8))
        }

        // MARK: Helpers

        private static func transfer(_ saved: Saved, status: String) -> String {
            let body = saved.body
            let recipient = body["recipient"] as? [String: Any] ?? [:]
            let amount = body["amount"] as? String ?? "0.00"
            let sentAt = saved.sentAt.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true))
            return """
            {"id":"\(saved.id)","status":"\(status)","fromAccountId":"acc_main","amount":"\(amount)",
            "currency":"\(body["currency"] as? String ?? "EUR")","debitAmount":"\(amount)","debitCurrency":"EUR",
            "fee":"0.00","rate":null,"recipient":{"name":"\(recipient["name"] as? String ?? "")",
            "iban":"\(recipient["iban"] as? String ?? "")"},"reference":"\(body["reference"] as? String ?? "")",
            "createdAt":"\(sentAt)","updatedAt":"\(sentAt)"}
            """
        }

        private static func error(_ status: Int, _ code: String) -> HTTPResponse {
            let body = #"{"error":{"code":"\#(code)","message":"stand-in","requestId":"r"}}"#
            return HTTPResponse(status: status, data: Data(body.utf8))
        }

        fileprivate static func json(_ data: Data?) -> [String: Any] {
            (data.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]) ?? [:]
        }

        private static func cents(_ amount: String?) -> Int {
            let parts = (amount ?? "0").split(separator: ".")
            return (Int(parts.first ?? "0") ?? 0) * 100 + (parts.count > 1 ? Int(parts[1].prefix(2)) ?? 0 : 0)
        }
    }
#endif

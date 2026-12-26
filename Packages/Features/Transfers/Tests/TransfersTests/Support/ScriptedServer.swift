import Foundation
import MonetaNetworking
import Synchronization

/// A server whose answers the test queues, in order. It keeps every request it was sent.
final class ScriptedServer: HTTPTransport {
    enum Step: Sendable {
        case answer(Int, String)
        case fail(URLError.Code)
    }

    private let steps = Mutex<[Step]>([])
    private let received = Mutex<[URLRequest]>([])
    private let action = Mutex<(@Sendable () -> Void)?>(nil)

    func queue(_ step: Step...) {
        steps.withLock { $0.append(contentsOf: step) }
    }

    /// Something that happens while a request is on its way.
    func onRequest(_ action: @escaping @Sendable () -> Void) { self.action.withLock { $0 = action } }

    var requests: [URLRequest] { received.withLock { $0 } }

    func send(_ request: URLRequest) async throws -> HTTPResponse {
        received.withLock { $0.append(request) }
        action.withLock { $0 }?()
        let step = steps.withLock { $0.isEmpty ? nil : $0.removeFirst() }
        switch step {
        case let .answer(status, json): return HTTPResponse(status: status, data: Data(json.utf8))
        case let .fail(code): throw URLError(code)
        case nil: return HTTPResponse(status: 500, data: Data())
        }
    }

    var client: APIClient {
        var configuration = APIClientConfiguration(baseURL: URL(filePath: "/"))
        configuration.retryPolicy.maxAttempts = 1
        return APIClient(configuration: configuration, transport: self)
    }
}

func errorBody(_ code: String) -> String {
    #"{"error":{"code":"\#(code)","message":"A message the app must never show","requestId":"r"}}"#
}

let transferJSON = """
{"id":"trf_00001","status":"pending","fromAccountId":"acc_main","amount":"100.00","currency":"EUR",
"debitAmount":"100.00","debitCurrency":"EUR","fee":"0.00","rate":null,
"recipient":{"name":"Alex Example","iban":"DE89370400440532013000"},"reference":"Rent",
"createdAt":"2026-12-22T10:00:00.000Z","updatedAt":"2026-12-22T10:00:00.000Z"}
"""

let quoteJSON = """
{"id":"qt_1","fromAccountId":"acc_main","amount":"100.00","currency":"USD","rate":"0.920000","fee":"1.00",
"debitAmount":"93.00","debitCurrency":"EUR","expiresAt":"2026-12-22T10:05:00.000Z"}
"""

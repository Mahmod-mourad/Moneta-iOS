import Foundation

/// Checks the status of a response and decodes the body.
enum ResponseValidator {
    /// Returns the decoded body for a 2xx response, or throws the ``APIError`` for the status.
    static func decode<Response: Decodable & Sendable>(
        _ response: HTTPResponse,
        as _: Response.Type
    ) throws(APIError) -> Response {
        guard (200 ... 299).contains(response.status) else { throw error(for: response) }
        if let empty = EmptyResponse() as? Response { return empty }
        guard !response.data.isEmpty else { throw .decoding }
        do {
            return try JSONCoding.makeDecoder().decode(Response.self, from: response.data)
        } catch {
            throw .decoding
        }
    }

    /// The error for a non-2xx status. Only the short `error.code` is read from the body, and only
    /// when it is lower case letters and underscores, so a server error page or a message can not
    /// turn into text on screen or in a log.
    static func error(for response: HTTPResponse) -> APIError {
        switch response.status {
        case 400, 422: .validation(status: response.status, code: errorCode(in: response))
        case 401: .unauthorized
        case 403: .forbidden
        case 404: .notFound
        case 409: .conflict(code: errorCode(in: response))
        case 429: .rateLimited(retryAfter: retryAfter(in: response))
        case 500 ... 599: .server(status: response.status)
        default: .unexpectedStatus(response.status)
        }
    }

    private struct Problem: Decodable {
        struct Detail: Decodable { let code: String }
        let error: Detail
    }

    /// `error.code` from the shared error shape, or nil when there is none or it looks odd.
    static func errorCode(in response: HTTPResponse) -> String? {
        guard let problem = try? JSONCoding.makeDecoder().decode(Problem.self, from: response.data) else { return nil }
        let code = problem.error.code
        let valid = !code.isEmpty && code.utf8.count <= 40
            && code.utf8.allSatisfy { ($0 >= UInt8(ascii: "a") && $0 <= UInt8(ascii: "z")) || $0 == UInt8(ascii: "_") }
        return valid ? code : nil
    }

    /// `Retry-After` as whole seconds. The date form is not supported and reads as no hint.
    static func retryAfter(in response: HTTPResponse) -> Duration? {
        guard let raw = response.header("retry-after")?.trimmingCharacters(in: .whitespaces),
              !raw.isEmpty,
              raw.utf8.allSatisfy({ $0 >= UInt8(ascii: "0") && $0 <= UInt8(ascii: "9") }),
              let seconds = Int(raw)
        else { return nil }
        return .seconds(seconds)
    }
}

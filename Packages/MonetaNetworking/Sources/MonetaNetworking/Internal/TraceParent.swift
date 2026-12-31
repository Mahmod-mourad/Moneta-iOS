import Foundation

/// The W3C header that begins a trace on the phone. The servers go on with it, so the id in a log line here finds
/// everything they did for this request.
///
/// It holds the digits of the request id and nothing else. Each request has a new one, so it cannot follow a person.
enum TraceParent {
    static let name = "traceparent"

    /// Nil when the id is not a UUID: a made-up trace would be worse than none.
    static func header(requestID: String) -> String? {
        guard let id = UUID(uuidString: requestID) else { return nil }
        let trace = id.uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        // Version, trace, the step on the phone, and "please keep it".
        return "00-\(trace)-\(trace.suffix(16))-01"
    }
}

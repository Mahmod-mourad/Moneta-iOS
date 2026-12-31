import Foundation

/// Puts the pieces of an answer together and hands out each event when it is complete.
///
/// It works on bytes: a piece can end in the middle of a line, and in the middle of an Arabic letter. A line ends with
/// `\n` or `\r\n`. The third way of the standard, `\r` alone, is not read.
struct EventReader {
    private var rest = Data()

    mutating func read(_ piece: Data) -> [ServerEvent] {
        rest.append(contentsOf: piece.lazy.filter { $0 != UInt8(ascii: "\r") })
        var events: [ServerEvent] = []
        while let end = rest.firstRange(of: Data("\n\n".utf8)) {
            let block = rest[rest.startIndex ..< end.lowerBound]
            if let event = Self.event(in: block) { events.append(event) }
            rest = Data(rest[end.upperBound...])
        }
        return events
    }

    /// Nil for a block without data, such as the lines that only say that the server is still there.
    private static func event(in block: Data) -> ServerEvent? {
        var name = "message"
        var data: [Data] = []
        for line in block.split(separator: UInt8(ascii: "\n")) {
            if let value = value(of: "event:", in: line) { name = String(bytes: value, encoding: .utf8) ?? name }
            if let value = value(of: "data:", in: line) { data.append(value) }
        }
        guard !data.isEmpty else { return nil }
        return ServerEvent(name: name, data: Data(data.joined(separator: [UInt8(ascii: "\n")])))
    }

    private static func value(of field: String, in line: Data) -> Data? {
        guard line.starts(with: field.utf8) else { return nil }
        let value = line.dropFirst(field.utf8.count)
        return Data(value.first == UInt8(ascii: " ") ? value.dropFirst() : value)
    }
}

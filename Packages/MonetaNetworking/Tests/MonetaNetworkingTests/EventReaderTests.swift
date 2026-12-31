import Foundation
@testable import MonetaNetworking
import Testing

struct EventReaderTests {
    private func events(_ pieces: [Data]) -> [ServerEvent] {
        var reader = EventReader()
        return pieces.flatMap { reader.read($0) }
    }

    private let answer = "event: step\ndata: {\"tool\":\"a\"}\n\n: still here\n\n"
        + "event: answer\ndata: {\"text\":\"أنفقت\"}\n\n"

    /// Also in the middle of a line, and of a letter.
    @Test(arguments: [1, 2, 3, 7, 1000])
    func readsTheSameEventsHoweverTheAnswerIsCut(size: Int) {
        let bytes = Data(answer.utf8)
        let pieces = stride(from: 0, to: bytes.count, by: size).map { bytes[$0 ..< min($0 + size, bytes.count)] }
        #expect(events(pieces) == [
            ServerEvent(name: "step", data: Data("{\"tool\":\"a\"}".utf8)),
            ServerEvent(name: "answer", data: Data("{\"text\":\"أنفقت\"}".utf8))
        ])
    }

    @Test func readsLinesThatEndAsOnWindowsAndDataOnSeveralLines() {
        #expect(events([Data("event:step\r\ndata: 1\r\ndata:2\r\n\r\n".utf8)]) == [
            ServerEvent(name: "step", data: Data("1\n2".utf8))
        ])
        #expect(events([Data("data: 1\n\n".utf8)]).map(\.name) == ["message"])
    }

    @Test func anEventWithoutItsEndIsNotHandedOut() {
        #expect(events([Data("event: answer\ndata: {}\n".utf8)]).isEmpty)
    }

    @Test func dataThatDoesNotFitIsADecodingError() {
        let event = ServerEvent(name: "step", data: Data("[]".utf8))
        #expect(throws: APIError.decoding) { try event.decoded(as: [String: String].self) }
    }
}

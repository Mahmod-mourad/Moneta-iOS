import Foundation
import Testing
@testable import Core

struct TemporaryFilesTests {
    let folder = URL.temporaryDirectory.appending(path: "TemporaryFilesTests-\(UUID().uuidString)")
    private var names: [String] { (try? FileManager.default.contentsOfDirectory(atPath: folder.path))?.sorted() ?? [] }

    @Test func aNewWriteReplacesTheLastOne() throws {
        let files = TemporaryFiles(folder: folder)
        _ = try files.write([("a.pdf", Data("a".utf8)), ("a.csv", Data())])
        let urls = try files.write([("b.pdf", Data("b".utf8))])
        #expect(names == ["b.pdf"])
        #expect(try Data(contentsOf: urls[0]) == Data("b".utf8))
        files.removeAll()
        #expect(!FileManager.default.fileExists(atPath: folder.path))
    }

    @Test func oneFileThatCannotBeWrittenLeavesNone() {
        let files = TemporaryFiles(folder: folder)
        #expect(throws: (any Error).self) { try files.write([("a.pdf", Data()), ("no/such/folder.pdf", Data())]) }
        #expect(!FileManager.default.fileExists(atPath: folder.path))
        files.removeAll()
    }
}

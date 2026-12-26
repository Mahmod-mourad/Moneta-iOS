@testable import DesignSystem
import Testing

/// A field that grows to more lines still holds one line of text.
struct OneLineTests {
    @Test(arguments: [
        ("Alex", "Alex\n"), ("Alex", "Al\nex"), ("", "\n"),
        // Something was selected when Return was pressed.
        ("Alex Example", "Alex\n")
    ])
    func returnIsNotText(old: String, new: String) {
        #expect(OneLine.isReturn(from: old, to: new))
    }

    @Test(arguments: [
        ("", "Alex\nExample"), ("Alex", "Alex\nExample"), ("Alex Example", "Kim\nLee"), ("Alex", "Alexa")
    ])
    func aPasteIsNotReturn(old: String, new: String) {
        #expect(!OneLine.isReturn(from: old, to: new))
    }

    @Test func theLinesOfAPasteAreJoined() {
        #expect(OneLine.joined("NORTHWIND\nCOFFEE") == "NORTHWIND COFFEE")
        #expect(OneLine.joined("Alex Example\r\n") == "Alex Example")
        #expect(OneLine.joined("\n\nA\n\nB") == "A B")
    }
}

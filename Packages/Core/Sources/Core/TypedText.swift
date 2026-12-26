/// Text that a person typed or pasted, before any rule looks at it.
public enum TypedText {
    /// Without the marks that nobody can see. Arabic apps, PDF files and web pages put them around names and
    /// numbers. Left in, an IBAN that looks right is refused, and a name could change the order of the words in
    /// the Face ID prompt.
    public static func withoutInvisibleMarks(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.filter { !isInvisibleMark($0) }))
    }

    /// Marks for the reading direction, a place where a line may break, and the start of a file. Not the joiners
    /// U+200C and U+200D: they change how Persian words and some emoji look.
    public static func isInvisibleMark(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x061C, 0x200E, 0x200F, 0x202A...0x202E, 0x2066...0x2069: true
        case 0x00AD, 0x200B, 0x2060, 0xFEFF: true
        default: false
        }
    }

    /// Arabic-Indic and Persian digits as the plain ones that every rule and the server expect.
    public static func withASCIIDigits(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.map(asciiDigit)))
    }

    private static func asciiDigit(_ scalar: Unicode.Scalar) -> Unicode.Scalar {
        switch scalar.value {
        case 0x0660...0x0669: Unicode.Scalar(UInt8(scalar.value - 0x0660 + 0x30))
        case 0x06F0...0x06F9: Unicode.Scalar(UInt8(scalar.value - 0x06F0 + 0x30))
        default: scalar
        }
    }
}

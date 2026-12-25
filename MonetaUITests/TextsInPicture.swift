import Vision
import XCTest

/// Apple's audit sometimes reports a text that VoiceOver cannot reach and does not say which one. This reads the
/// picture and compares each word with what VoiceOver gets, so that a missing one is named.
@MainActor
enum TextsInPicture {
    /// Words between the bars that no element has. What a bar covers is left out, because it is blurred.
    static func missing(in app: XCUIApplication) throws -> [String] {
        let elements = app.descendants(matching: .any).allElementsBoundByIndex.filter(\.exists)
        let known = plain(elements.map { "\($0.label) \($0.value as? String ?? "")" }.joined(separator: " "))
        let size = app.frame.size
        let top = app.navigationBars.firstMatch.frame.maxY
        let bottom = app.tabBars.firstMatch.frame.minY

        let request = VNRecognizeTextRequest()
        request.recognitionLanguages = ["en-US", "de-DE", "ar-SA"]
        request.usesLanguageCorrection = false
        try VNImageRequestHandler(data: app.screenshot().pngRepresentation).perform([request])
        let lines = (request.results ?? []).filter { line in
            let box = line.boundingBox
            return (1 - box.maxY) * size.height > top && (1 - box.minY) * size.height < bottom
        }.compactMap { $0.topCandidates(1).first?.string }
        XCTAssertGreaterThan(lines.count, 3, "The picture could not be read, so nothing was compared")
        print("AUDIT-READ|\(lines.joined(separator: " / "))")
        return lines.flatMap { $0.split(separator: " ") }.map(String.init)
            .filter { !plain($0).isEmpty && !known.contains(plain($0)) }
    }

    private static func plain(_ text: String) -> String {
        text.lowercased().filter { $0.isLetter || $0.isNumber }
    }
}

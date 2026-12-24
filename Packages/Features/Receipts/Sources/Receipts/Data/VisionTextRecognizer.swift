import CoreGraphics
import Foundation
import Vision

/// Apple's text recognition. It runs on the phone, and nothing is sent.
struct VisionTextRecognizer: TextRecognizing {
    @concurrent
    func blocks(in jpeg: Data) async throws -> [TextBlock] {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        // Corrections are for sentences. They would change names of shops and codes.
        request.usesLanguageCorrection = false
        // The first language decides which model is used, and only the Arabic one also reads Latin letters.
        request.recognitionLanguages = ["ar-SA", "en-US", "de-DE"].map(Locale.Language.init(identifier:))
        let found = try await request.perform(on: jpeg).compactMap { observation in
            observation.topCandidates(1).first.map { (text: $0, quad: TextQuad(observation)) }
        }
        let lines = TextQuad.upright(found.map(\.quad), in: ImagePreparer.size(jpeg) ?? CGSize(width: 1, height: 1))
        return zip(found, lines).map { found, line in
            TextBlock(
                text: found.text.string, box: found.quad.bounds, line: line, confidence: Double(found.text.confidence)
            )
        }
    }
}

private extension TextQuad {
    /// Vision counts from the bottom.
    init(_ found: RecognizedTextObservation) {
        func flipped(_ point: NormalizedPoint) -> CGPoint { CGPoint(x: point.x, y: 1 - point.y) }
        self.init(
            topLeft: flipped(found.topLeft), topRight: flipped(found.topRight),
            bottomLeft: flipped(found.bottomLeft), bottomRight: flipped(found.bottomRight)
        )
    }
}

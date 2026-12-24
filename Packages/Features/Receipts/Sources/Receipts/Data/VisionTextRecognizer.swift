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
        return try await request.perform(on: jpeg).compactMap { observation in
            guard let text = observation.topCandidates(1).first else { return nil }
            let box = observation.boundingBox.cgRect
            // Vision counts from the bottom.
            let flipped = CGRect(x: box.minX, y: 1 - box.maxY, width: box.width, height: box.height)
            return TextBlock(text: text.string, box: flipped, confidence: Double(text.confidence))
        }
    }
}

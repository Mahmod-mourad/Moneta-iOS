import SwiftUI

enum ChartStyle {
    /// Pale enough to stand back, and still over 3:1 on a card in both appearances.
    static let notChosen = 0.7
}

extension View {
    /// Lets VoiceOver choose in a chart: swipe up or down on what is written over it.
    func chartSteps(_ move: @escaping (Int) -> Void) -> some View {
        accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: move(1)
            case .decrement: move(-1)
            @unknown default: break
            }
        }
    }
}

extension Array where Element: Equatable {
    /// The one `count` places further, or the last one there is.
    func step(_ count: Int, from element: Element?) -> Element? {
        guard let element, let index = firstIndex(of: element) else { return first }
        return self[Swift.min(Swift.max(index + count, 0), self.count - 1)]
    }
}

import SwiftUI

/// Says something aloud that changed by itself, which VoiceOver would not notice. Before what it says about the
/// control that was tapped, or that would cut it off.
public func announce(_ words: String) {
    var words = AttributedString(words)
    words.accessibilitySpeechAnnouncementPriority = .high
    AccessibilityNotification.Announcement(words).post()
}

extension View {
    /// Says `words` aloud each time `count` changes, so the same problem is said again after another try.
    public func speaks(_ words: String?, after count: Int) -> some View {
        onChange(of: count) { if let words { announce(words) } }
    }
}

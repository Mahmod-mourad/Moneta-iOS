import SwiftUI

/// A titled action for the state views (for example "Add transaction").
public struct DSAction {
    public let title: Text
    public let handler: () -> Void

    public init(title: Text, handler: @escaping () -> Void) {
        self.title = title
        self.handler = handler
    }
}

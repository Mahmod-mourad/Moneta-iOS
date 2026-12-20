import SwiftUI

/// Centres a state view's content when it fits, and lets it scroll when it does not
/// (large text sizes, landscape), so the action button is always reachable.
struct StateLayout<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
                .padding(DSSpacing.lg)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            ScrollView {
                content
                    .padding(DSSpacing.lg)
                    .frame(maxWidth: .infinity)
            }
        }
    }
}

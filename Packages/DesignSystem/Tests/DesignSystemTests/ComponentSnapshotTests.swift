import Core
@testable import DesignSystem
import SwiftUI
import Testing

/// One picture per component and per variant: English, Arabic (right to left), dark mode, large text.
/// A change to spacing, color, font or direction that nobody meant shows up as a failing picture.
///
/// Not covered: `ProgressView` (the loading button and `LoadingView`) and `DSTextField`, because
/// `ImageRenderer` cannot draw views backed by UIKit. Those are checked in the UI tests.
private let variants = DSPreviewVariant.allCases

/// The state views scroll when they do not fit, and `ImageRenderer` cannot draw a scroll view.
/// At the largest text size the picture is made tall enough that they fit.
private func stateHeight(_ variant: DSPreviewVariant) -> CGFloat {
    variant == .englishLargeText ? 1100 : 420
}

private func euros(_ text: String) throws -> Money {
    try Money(amount: #require(Decimal(string: text)), currency: .eur)
}

@MainActor
struct ComponentSnapshotTests {
    @Test(arguments: variants) func amountLabelPositive(_ variant: DSPreviewVariant) throws {
        let money = try euros("4820.35")
        Snapshot.check(AmountLabel(money), named: "amount-positive", variant, height: 80)
    }

    @Test(arguments: variants) func amountLabelNegative(_ variant: DSPreviewVariant) throws {
        let money = try euros("-129.90")
        Snapshot.check(AmountLabel(money), named: "amount-negative", variant, height: 80)
    }

    @Test(arguments: variants) func buttons(_ variant: DSPreviewVariant) {
        let stack = VStack(spacing: DSSpacing.md) {
            Button {} label: { Text("ds.preview.primary", bundle: .module) }.buttonStyle(.ds(.primary))
            Button {} label: { Text("ds.preview.secondary", bundle: .module) }.buttonStyle(.ds(.secondary))
            Button {} label: { Text("ds.preview.primary", bundle: .module) }.buttonStyle(.ds(.primary)).disabled(true)
        }
        Snapshot.check(stack, named: "buttons", variant, height: 240)
    }

    @Test(arguments: variants) func card(_ variant: DSPreviewVariant) throws {
        let balance = try euros("4820.35")
        let card = DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.sm) {
                Text("ds.preview.card.title", bundle: .module).font(DSFont.headline)
                AmountLabel(balance)
            }
        }
        Snapshot.check(card, named: "card", variant, height: 160)
    }

    @Test(arguments: variants) func statusBanner(_ variant: DSPreviewVariant) {
        let banner = StatusBanner(systemImage: "wifi.slash", message: Text("ds.preview.error.message", bundle: .module))
        Snapshot.check(banner, named: "banner", variant, height: variant == .englishLargeText ? 300 : 100)
    }

    @Test(arguments: variants) func emptyState(_ variant: DSPreviewVariant) {
        let empty = EmptyStateView(
            systemImage: "tray",
            title: Text("ds.preview.empty.title", bundle: .module),
            message: Text("ds.preview.empty.message", bundle: .module),
            action: DSAction(title: Text("ds.preview.empty.action", bundle: .module)) {}
        )
        Snapshot.check(empty, named: "empty", variant, height: stateHeight(variant))
    }

    @Test(arguments: variants) func errorState(_ variant: DSPreviewVariant) {
        let error = ErrorStateView(
            title: Text("ds.preview.error.title", bundle: .module),
            message: Text("ds.preview.error.message", bundle: .module)
        ) {}
        Snapshot.check(error, named: "error", variant, height: stateHeight(variant))
    }
}

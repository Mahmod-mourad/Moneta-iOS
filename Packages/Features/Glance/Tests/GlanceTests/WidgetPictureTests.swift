import Core
import DesignSystem
@testable import Glance
import SwiftUI
import Testing
import UIKit
import WidgetKit

/// What fits into a widget. With TEST_RUNNER_WIDGET_PICTURES=<folder> it also writes pictures of each state, drawn here and
/// not by the Home Screen.
@MainActor
struct WidgetPictureTests {
    private struct Look { let name: String, language: String, size: DynamicTypeSize, isMedium: Bool, isOld: Bool }

    private static let looks = [
        Look(name: "medium", language: "en", size: .large, isMedium: true, isOld: false),
        Look(name: "medium-old", language: "en", size: .large, isMedium: true, isOld: true),
        Look(name: "medium-ar", language: "ar", size: .large, isMedium: true, isOld: false),
        Look(name: "medium-de", language: "de", size: .xxxLarge, isMedium: true, isOld: true),
        Look(name: "medium-largest", language: "en", size: .accessibility5, isMedium: true, isOld: true),
        Look(name: "small", language: "en", size: .large, isMedium: false, isOld: true),
        Look(name: "small-ar", language: "ar", size: .xxxLarge, isMedium: false, isOld: false),
        Look(name: "small-largest", language: "de", size: .accessibility5, isMedium: false, isOld: true)
    ]

    private func entry(_ look: Look) -> GlanceEntry {
        let budgets = [
            GlanceBudget(
                category: "Dining", name: "Dining", limit: Fixtures.money("1250"), spent: Fixtures.money("1301.55"),
                percent: 104, level: .reached
            ),
            Fixtures.budget("Groceries", 85, .near), Fixtures.budget("Transport", 10)
        ]
        return GlanceEntry(
            date: Fixtures.now, state: .shown(Fixtures.numbers(budgets: budgets), isOld: look.isOld),
            language: look.language, savedAt: Fixtures.now
        )
    }

    private func view(_ look: Look) -> some View {
        BudgetWidgetContent(entry: entry(look), isMedium: look.isMedium) { _, title in
            Button {} label: { title }.buttonStyle(.bordered)
        }
        .dynamicTypeSize(look.size)
    }

    /// The room inside the margins on an iPhone with a 6.1 inch screen.
    private func room(_ look: Look) -> CGSize { CGSize(width: look.isMedium ? 306 : 126, height: 126) }

    @Test func everythingFitsAtEveryTextSize() {
        for look in Self.looks {
            let host = UIHostingController(rootView: view(look).fixedSize(horizontal: false, vertical: true))
            let needed = host.sizeThatFits(in: CGSize(width: room(look).width, height: 1000))
            #expect(needed.height <= room(look).height, "\(look.name) needs \(needed.height)")
        }
    }

    @Test func largerTextHasFewerRows() {
        typealias Content = BudgetWidgetContent<EmptyView>
        #expect(Content.rows(at: .large, isOld: false) == 3)
        #expect(Content.rows(at: .large, isOld: true) == 2)
        #expect(Content.rows(at: .xxxLarge, isOld: false) == 2)
        #expect(Content.rows(at: .accessibility5, isOld: true) == 1)
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["WIDGET_PICTURES"] != nil)) func pictures() throws {
        let folder = URL(filePath: ProcessInfo.processInfo.environment["WIDGET_PICTURES"] ?? "")
        for look in Self.looks {
            let size = room(look)
            try Self.draw(
                view(look).padding(16).background(DSColor.surface), named: look.name,
                size: CGSize(width: size.width + 32, height: size.height + 32), in: folder
            )
        }
        // The ring of the Lock Screen: a number, an old one, hidden, and nothing to show.
        let shown = Fixtures.numbers(budgets: [Fixtures.budget("Groceries", 85, .near)])
        let rings: [(String, GlanceEntry.State)] = [
            ("ring", .shown(shown, isOld: false)), ("ring-old", .shown(shown, isOld: true)), ("ring-hidden", .hidden),
            ("ring-empty", .empty)
        ]
        for (name, state) in rings {
            let entry = GlanceEntry(date: Fixtures.now, state: state, language: "en", savedAt: Fixtures.now)
            try Self.draw(
                BudgetAccessoryView(entry: entry).frame(width: 76, height: 76).padding(12).background(.black)
                    .environment(\.colorScheme, .dark),
                named: name, size: CGSize(width: 100, height: 100), in: folder
            )
        }
    }

    private static func draw(_ view: some View, named name: String, size: CGSize, in folder: URL) throws {
        let host = UIHostingController(rootView: view)
        host.safeAreaRegions = []
        let window = UIWindow(frame: CGRect(origin: .zero, size: size))
        window.rootViewController = host
        window.isHidden = false
        window.layoutIfNeeded()
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        let image = UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { context in
            window.layer.render(in: context.cgContext)
        }
        try #require(image.pngData()).write(to: folder.appending(path: "09-draw-\(name).png"))
    }
}

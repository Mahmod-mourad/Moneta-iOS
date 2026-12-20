import Foundation
import Testing

@testable import Moneta

@MainActor
struct AppRouterTests {
    @Test func startsOnHomeWithEmptyStacks() {
        let router = AppRouter()
        #expect(router.selectedTab == .home)
        for tab in AppTab.allCases {
            #expect(router.path(for: tab).wrappedValue.isEmpty)
        }
    }

    @Test func pushAddsToThatTabOnly() {
        let router = AppRouter()
        router.push(.errorSample, on: .home)
        #expect(router.path(for: .home).wrappedValue == [.errorSample])
        #expect(router.path(for: .transfer).wrappedValue.isEmpty)
    }

    @Test func bindingWritesBackToTheRouter() {
        let router = AppRouter()
        router.push(.loadingSample, on: .home)
        router.path(for: .home).wrappedValue = []
        #expect(router.path(for: .home).wrappedValue.isEmpty)
    }

    @Test func thereAreFourTabsInOrder() {
        #expect(AppTab.allCases == [.home, .transactions, .transfer, .settings])
    }

    @Test func titlesFollowTheChosenLanguage() {
        let arabic = Locale(identifier: "ar")
        let english = Locale(identifier: "en")
        #expect(AppTab.home.title(locale: arabic) == "الرئيسية")
        #expect(AppTab.settings.title(locale: arabic) == "الإعدادات")
        #expect(AppTab.home.title(locale: english) == "Home")
        #expect(AppTab.transfer.title(locale: english) == "Transfer")
    }
}

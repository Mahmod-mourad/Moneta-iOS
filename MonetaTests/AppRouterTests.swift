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
}

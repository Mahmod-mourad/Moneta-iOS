import Budgets
import Foundation
import Testing
import Transfers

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

    /// Whatever was open, a notification shows its budget, with the list to go back to.
    @Test func aBudgetLinkReplacesWhatIsOpenOnHome() {
        let router = AppRouter()
        router.push(.ask, on: .home)
        router.selectedTab = .settings
        router.open(.budget("Rent"))
        #expect(router.selectedTab == .home)
        #expect(router.path(for: .home).wrappedValue == [.budgets, .budget("Rent")])
        router.open(.list)
        #expect(router.path(for: .home).wrappedValue == [.budgets])
    }

    @Test func aNoteFromAShortcutIsOfferedOnce() {
        let router = AppRouter()
        let (first, second) = (UUID(), UUID())
        router.addNoteToNewest("Lunch", id: first)
        #expect(!router.wasOffered(first))
        router.markOffered(first)
        #expect(router.wasOffered(first))
        router.addNoteToNewest("Lunch", id: second)
        #expect(!router.wasOffered(second))
    }

    /// From a notification or a link. It waits for an open sheet, and then the list is under the budget.
    @Test func aRequestForABudgetOpensIt() async {
        let router = AppRouter()
        router.selectedTab = .settings
        router.receive(.budget(.budget("Rent")))
        #expect(router.selectedTab == .settings)
        await router.applyPending { false }
        #expect(router.pending == nil)
        #expect(router.selectedTab == .home)
        #expect(router.path(for: .home).wrappedValue == [.budgets, .budget("Rent")])
    }

    /// From a push of the bank. Whatever was open on the tab, there is one screen above the form.
    @Test func aRequestForATransferOpensItAboveTheForm() async throws {
        let router = AppRouter()
        let link = try #require(URL(string: "moneta://transfers/trf_00001").flatMap { TransferLink($0) })
        router.open(link)
        router.receive(.transfer(link))
        await router.applyPending { false }
        #expect(router.selectedTab == .transfer)
        #expect(router.path(for: .transfer).wrappedValue == [.sentTransfer(link)])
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

@testable import Auth
import Foundation
import Testing

struct SessionStateTests {
    private let layla = UserProfile(
        id: "u_1001", email: "demo@moneta.test", displayName: "Layla Hassan",
        memberSince: Date(timeIntervalSince1970: 1_678_752_000)
    )
    private let sam = UserProfile(
        id: "u_1002", email: "sam@moneta.test", displayName: "Sam Weber",
        memberSince: Date(timeIntervalSince1970: 1_722_556_800)
    )

    // MARK: Launch

    @Test func restoringWithAProfileSignsIn() {
        #expect(SessionState.restoring.applying(.restored(layla)) == .signedIn(layla))
    }

    @Test func restoringWithNothingSavedIsSignedOutWithNoReason() {
        #expect(SessionState.restoring.applying(.restored(nil)) == .signedOut(.noSession))
    }

    @Test(arguments: [true, false])
    func aLateRestoreResultNeverOverridesAnAnswerThatAlreadyArrived(signedIn: Bool) {
        let state: SessionState = signedIn ? .signedIn(layla) : .signedOut(.loggedOut)
        #expect(state.applying(.restored(sam)) == state)
        #expect(state.applying(.restored(nil)) == state)
    }

    // MARK: Signing in and out

    @Test(arguments: [SessionState.restoring, .signedOut(.noSession), .signedOut(.loggedOut), .signedOut(.expired)])
    func signingInWorksFromAnySignedOutState(from state: SessionState) {
        #expect(state.applying(.signedIn(layla)) == .signedIn(layla))
    }

    @Test func signingInAgainReplacesTheProfile() {
        #expect(SessionState.signedIn(layla).applying(.signedIn(sam)) == .signedIn(sam))
    }

    @Test func loggingOutLeavesTheSessionAndRemembersWhy() {
        #expect(SessionState.signedIn(layla).applying(.loggedOut) == .signedOut(.loggedOut))
    }

    @Test func loggingOutWhileSignedOutChangesNothing() {
        let expired = SessionState.signedOut(.expired)
        #expect(expired.applying(.loggedOut) == expired)
    }

    // MARK: Expiry

    @Test func anExpiredSessionShowsTheReason() {
        #expect(SessionState.signedIn(layla).applying(.expired) == .signedOut(.expired))
    }

    @Test func aSessionThatExpiresWhileRestoringShowsTheReasonToo() {
        #expect(SessionState.restoring.applying(.expired) == .signedOut(.expired))
    }

    @Test func aLateExpiryAfterLoggingOutDoesNotShowTheBanner() {
        #expect(SessionState.signedOut(.loggedOut).applying(.expired) == .signedOut(.loggedOut))
        #expect(SessionState.signedOut(.noSession).applying(.expired) == .signedOut(.noSession))
    }

    // MARK: Helpers

    @Test func onlyASignedInStateHasAProfile() {
        #expect(SessionState.signedIn(layla).profile == layla)
        #expect(SessionState.signedIn(layla).isSignedIn)
        for state in [SessionState.restoring, .signedOut(.noSession), .signedOut(.expired)] {
            #expect(state.profile == nil)
            #expect(!state.isSignedIn)
        }
    }
}

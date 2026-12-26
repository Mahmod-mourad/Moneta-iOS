import Core
import Foundation
import Observation
import SwiftUI
import WidgetKit

/// The public entry point of the Glance feature: what widgets, Siri and Shortcuts may show.
///
/// The app publishes numbers here. The widgets read them with ``GlanceProvider``.
@MainActor
@Observable
public final class GlanceModule {
    /// Shared by the app and its widgets, set in the entitlements of both.
    public nonisolated static let appGroup = "group.com.moneta.app"
    private nonisolated static let key = "glance.hidesBalances"

    public nonisolated static var sharedFolder: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
    }

    /// Whether the person hides balances on Home, in widgets and in answers from Siri. It stays after a log out:
    /// showing numbers again must be somebody's choice.
    public var hidesBalances: Bool {
        didSet {
            defaults.set(hidesBalances, forKey: Self.key)
            if hidesBalances { publishing.hide() }
            onChange?()
        }
    }

    /// Called after the switch changed, to publish again at once.
    @ObservationIgnored public var onChange: (() -> Void)?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let publishing: PublishGlanceUseCase

    public init(
        folder: URL? = GlanceModule.sharedFolder, defaults: UserDefaults = .standard,
        now: @escaping () -> Date = { Date() },
        reload: @escaping () -> Void = { WidgetCenter.shared.reloadAllTimelines() }
    ) {
        self.defaults = defaults
        hidesBalances = defaults.bool(forKey: Self.key)
        if folder == nil { AppLogger.make(category: "glance").error("Widgets have no shared folder") }
        publishing = PublishGlanceUseCase(store: GlanceStore(folder: folder), now: now, reload: reload)
    }

    /// Saves what may be shown outside the app.
    ///
    /// - Parameters:
    ///   - isLocked: True when the app lock is on. What the lock protects must not be on the Home Screen.
    ///   - numbers: Asked only when they may be shown. Nil keeps what is there.
    public func publish(isLocked: Bool, language: String, numbers: () async -> GlanceNumbers?) async {
        await publishing.publish(isHidden: hidesBalances || isLocked, language: language, numbers: numbers)
    }

    /// Takes the numbers out before anything else happens: when the app lock is turned on, and at the start of the app.
    public func hide() { publishing.hide() }

    /// Nobody is signed in any more.
    public func remove() { publishing.remove() }

    /// The switch in Settings.
    public func makeSettingsSection() -> some View { HideBalancesView(viewModel: self) }

    /// The answer to "what is my balance", in the language of the phone.
    public nonisolated static func balanceAnswer(
        folder: URL? = sharedFolder, now: Date = Date(), locale: Locale = .current
    ) -> String {
        AnswerUseCase(store: GlanceStore(folder: folder)).execute(.balance, now: now, locale: locale)
    }

    public nonisolated static func spendingAnswer(
        folder: URL? = sharedFolder, now: Date = Date(), locale: Locale = .current
    ) -> String {
        AnswerUseCase(store: GlanceStore(folder: folder)).execute(.monthSpending, now: now, locale: locale)
    }

    /// Marks the warnings in a widget as seen. They come back at a higher level or in another month.
    public nonisolated static func markSeen(_ warnings: [String], folder: URL? = sharedFolder) throws {
        let store = GlanceStore(folder: folder)
        // A widget that was not loaded again yet can still have the button. Its warnings name categories, which must not
        // come back after hiding, or meet the next person.
        guard case .shown = store.read()?.content else { return }
        try store.markSeen(warnings)
    }
}

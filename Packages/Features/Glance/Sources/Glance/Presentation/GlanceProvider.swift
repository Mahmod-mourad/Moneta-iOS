import Foundation
import WidgetKit

/// Reads the shared file. It never asks the bank: a widget has no session, and must not have one.
public struct GlanceProvider: TimelineProvider {
    private let store: GlanceStore

    public init(folder: URL?) { store = GlanceStore(folder: folder) }

    /// Drawn as grey shapes by the system, so the numbers in it are never seen.
    public func placeholder(in context: Context) -> GlanceEntry { .sample }

    /// The widget gallery shows made-up numbers, not the person's.
    public func getSnapshot(in context: Context, completion: @escaping @Sendable (GlanceEntry) -> Void) {
        completion(context.isPreview ? .sample : entries()[0])
    }

    /// No date for the next load: the app asks for one when something changed.
    public func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<GlanceEntry>) -> Void) {
        completion(Timeline(entries: entries(), policy: .never))
    }

    private func entries() -> [GlanceEntry] {
        GlanceTimeline.entries(for: store.read(), seen: store.seen(), now: Date())
    }
}

/// Here and not in the domain, so that the rules about time do not know WidgetKit.
extension GlanceEntry: TimelineEntry {}

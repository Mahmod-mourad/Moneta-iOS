import DesignSystem
import SwiftUI
import WidgetKit

/// What every widget has in common: the language, the background, and the states without numbers.
struct GlanceFrame<Content: View>: View {
    let entry: GlanceEntry
    let link: URL?
    @ViewBuilder let content: (GlanceNumbers, GlanceText) -> Content

    var body: some View {
        let text = GlanceText(entry.language)
        Group {
            switch entry.state {
            case .empty: message("person.crop.circle", text("glance.empty"))
            case .hidden: message("eye.slash", text("glance.hidden"))
            case let .shown(numbers, isOld):
                VStack(alignment: .leading, spacing: DSSpacing.xs) {
                    content(numbers, text)
                    if isOld, let savedAt = entry.savedAt {
                        Label {
                            Text(verbatim: text("glance.old", text.day(savedAt)))
                        } icon: {
                            Image(systemName: "clock")
                        }
                        .font(DSFont.caption)
                        .foregroundStyle(DSColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                // The system covers these while the phone is locked, when the person has set it that way.
                .privacySensitive()
            }
        }
        .containerBackground(DSColor.surface, for: .widget)
        .environment(\.locale, text.locale)
        .environment(\.layoutDirection, text.layoutDirection)
        .widgetURL(link)
    }

    private func message(_ systemImage: String, _ message: String) -> some View {
        VStack(spacing: DSSpacing.sm) {
            Image(systemName: systemImage).font(.title2).foregroundStyle(DSColor.accent).accessibilityHidden(true)
            Text(verbatim: message)
                .font(DSFont.caption)
                .foregroundStyle(DSColor.textPrimary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// A heading over a number that is as large as it fits.
struct GlanceFigure: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.xs) {
            Text(verbatim: title).font(DSFont.caption).foregroundStyle(DSColor.textSecondary)
            Text(verbatim: value)
                .font(.title2.bold().monospacedDigit())
                .foregroundStyle(DSColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .accessibilityElement(children: .combine)
    }
}

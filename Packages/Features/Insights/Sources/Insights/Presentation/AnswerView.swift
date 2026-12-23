import DesignSystem
import SwiftUI

/// The number, what was understood, and the rows behind it.
struct AnswerView: View {
    let answer: SpendingAnswer
    @Environment(\.locale) private var locale

    var body: some View {
        LazyVStack(alignment: .leading, spacing: DSSpacing.md) {
            if answer.isStale { caption(Text("insights.stale", bundle: .module)) }
            if answer.usedModel { caption(Text("insights.aiGenerated", bundle: .module)) }
            figures
            understood
            ForEach(answer.figures.flatMap(\.rows)) { row in
                HStack(spacing: DSSpacing.sm) {
                    VStack(alignment: .leading, spacing: DSSpacing.xs) {
                        Text(verbatim: row.merchant).font(DSFont.body)
                        caption(Text(row.bookedAt, format: .dateTime.day().month().year()))
                    }
                    Spacer(minLength: DSSpacing.sm)
                    AmountLabel(row.amount)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    @ViewBuilder private var figures: some View {
        if answer.figures.isEmpty {
            DSCard { Text("insights.nothing", bundle: .module).font(DSFont.body) }
        }
        ForEach(answer.figures, id: \.amount.currency) { figure in
            DSCard {
                Group {
                    if answer.query.aggregate == .count {
                        Text(figure.rows.count, format: .number)
                    } else {
                        Text(figure.amount.formatted(locale: locale))
                    }
                }
                .font(DSFont.title)
                .accessibilityIdentifier("insights.figure")
            }
        }
    }

    private var understood: some View {
        VStack(alignment: .leading, spacing: DSSpacing.xs) {
            Text("insights.understood", bundle: .module).font(DSFont.caption).bold()
            caption(Text(InsightsStrings.aggregateKey(answer.query.aggregate), bundle: .module))
            if answer.query.categories.isEmpty {
                caption(Text("insights.filter.allSpending", bundle: .module))
            }
            ForEach(answer.query.categories.sorted(), id: \.self) { name in
                caption(Text(InsightsStrings.categoryKey(name), bundle: .module))
            }
            caption(Text(dates))
            if let merchant = answer.query.merchant { caption(Text(verbatim: merchant)) }
            if let account = answer.query.account {
                caption(Text(verbatim: account.name))
            } else {
                caption(Text("insights.filter.allAccounts", bundle: .module))
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var dates: String {
        let style = Date.FormatStyle.dateTime.day().month().year().locale(locale)
        let last = answer.query.range.upperBound.addingTimeInterval(-1)
        return "\(answer.query.range.lowerBound.formatted(style)) – \(last.formatted(style))"
    }

    private func caption(_ text: Text) -> some View {
        text.font(DSFont.caption).foregroundStyle(DSColor.textSecondary)
    }
}

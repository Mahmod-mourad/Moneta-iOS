import DesignSystem
import PDFKit
import SwiftUI

struct ExportButton: View {
    let viewModel: ReportExportViewModel
    let set: ReportSet
    let report: Report
    let text: ReportText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.sm) {
            if viewModel.hasFailed {
                Label {
                    Text(verbatim: text("reports.export.failed"))
                } icon: {
                    Image(systemName: "exclamationmark.circle.fill")
                }
                .font(DSFont.body)
                .foregroundStyle(DSColor.danger)
            }
            Button { Task { await viewModel.make(set, report, text: text) } } label: {
                Text(verbatim: text("reports.export"))
            }
            .buttonStyle(.ds(.primary, isLoading: viewModel.isBusy))
            .disabled(viewModel.isBusy)
            .accessibilityIdentifier("reports.export")
            Text(verbatim: text("reports.export.footer")).font(DSFont.caption).foregroundStyle(DSColor.textSecondary)
        }
    }
}

/// The report as it will be shared.
struct ReportPreview: View {
    let viewModel: ReportExportViewModel
    let text: ReportText
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            if let files = viewModel.files {
                VStack(spacing: 0) {
                    PDFPages(url: files.pdf).accessibilityIdentifier("reports.pdf")
                    VStack(spacing: DSSpacing.sm) {
                        share(files.pdf, "reports.export.sharePDF", "doc.richtext")
                            .buttonStyle(.ds(.primary))
                            .accessibilityIdentifier("reports.share.pdf")
                        share(files.csv, "reports.export.shareCSV", "tablecells")
                            .buttonStyle(.ds(.secondary))
                            .accessibilityIdentifier("reports.share.csv")
                    }
                    .padding(DSSpacing.md)
                    // Larger buttons would leave no room for the report. Holding one shows its text large.
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                }
                .background(DSColor.background)
                .navigationTitle(text("reports.export.title"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button { dismiss() } label: { Text(verbatim: text("reports.done")) }
                            .accessibilityIdentifier("reports.done")
                    }
                }
            }
        }
    }

    private func share(_ file: URL, _ key: String, _ icon: String) -> some View {
        ShareLink(item: file) {
            Label { Text(verbatim: text(key)) } icon: { Image(systemName: icon) }
        }
        .accessibilityShowsLargeContentViewer()
    }
}

private struct PDFPages: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.backgroundColor = .clear
        view.document = PDFDocument(url: url)
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {}
}

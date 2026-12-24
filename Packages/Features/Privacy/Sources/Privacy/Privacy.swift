import DesignSystem
import SwiftUI

/// The public entry point of the Privacy feature. One instance serves one signed-in person.
@MainActor
public final class PrivacyModule {
    private let export: ExportViewModel

    /// - Parameter source: Collects everything the app knows about the person.
    public init(source: @escaping PersonalDataSource) {
        export = ExportViewModel(export: ExportDataUseCase(source: source) { data, date, locale in
            ExportPDF.data(data, exportedAt: date, locale: locale)
        })
    }

    /// The row in Settings that opens the screen.
    public func makeEntry(onOpen: @escaping () -> Void) -> some View {
        Button(action: onOpen) {
            HStack {
                Text("privacy.title", bundle: .module).font(DSFont.body).foregroundStyle(DSColor.textPrimary)
                Spacer()
                Image(systemName: "chevron.forward").foregroundStyle(DSColor.textSecondary).accessibilityHidden(true)
            }
            .padding(DSSpacing.md)
            .frame(minHeight: DSTarget.minimum)
            .background(DSColor.surface, in: RoundedRectangle(cornerRadius: DSRadius.lg))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("privacy.entry")
    }

    /// `deletion` is shown last. The app passes in the part of the Auth feature that deletes the account.
    public func makeScreen(@ViewBuilder deletion: () -> some View) -> some View {
        PrivacyView(viewModel: export, deletion: deletion())
    }

    /// Stops an export that is running and removes its files.
    public func erase() { export.discard() }

    /// Removes files an export left when the app was stopped. Needs nobody signed in: a person can log out on the
    /// lock screen before anything of theirs is built.
    public static func removeExportFiles() { ExportFiles().removeAll() }
}

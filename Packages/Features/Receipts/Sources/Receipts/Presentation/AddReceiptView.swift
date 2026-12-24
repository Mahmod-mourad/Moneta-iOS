import Core
import DesignSystem
import PhotosUI
import SwiftUI

/// A category suggestion from the app. This feature does not know how it is made.
typealias CategoryHint = (String, ReceiptTransaction) -> AnyView

/// Choose a picture, wait, check what was read.
struct AddReceiptView: View {
    @State var viewModel: AddReceiptViewModel
    let hint: CategoryHint?
    let onSaved: () -> Void
    @State private var asksToDiscard = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    var body: some View {
        NavigationStack {
            content
                .background(DSColor.background)
                .navigationTitle(receiptText("receipts.one", locale))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button { if hasSomethingToLose { asksToDiscard = true } else { dismiss() } } label: {
                            Text("receipts.cancel", bundle: .module)
                        }
                        .accessibilityIdentifier("receipts.close")
                    }
                }
                .alert(Text("receipts.discard.question", bundle: .module), isPresented: $asksToDiscard) {
                    Button(role: .destructive) { dismiss() } label: { Text("receipts.discard", bundle: .module) }
                    Button(role: .cancel) {} label: { Text("receipts.discard.no", bundle: .module) }
                } message: {
                    Text("receipts.discard.message", bundle: .module)
                }
        }
        // A scan is in no other place, so a swipe must not throw it away.
        .interactiveDismissDisabled(hasSomethingToLose)
        // It also disappears under the full-screen picture, and then the review has to stay.
        .onDisappear { if viewModel.stage == .reading { viewModel.cancel() } }
        .onChange(of: viewModel.failures) { if let problem = viewModel.problem { say(problem.key, locale) } }
        .onChange(of: viewModel.stage) { _, stage in
            switch stage {
            case .choosing: break
            case .reading: say("receipts.reading", locale)
            case let .review(isEmpty): say(isEmpty ? "receipts.review.nothing" : "receipts.review.footer", locale)
            }
        }
    }

    private var hasSomethingToLose: Bool {
        if case .review = viewModel.phase { true } else { false }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.phase {
        case .choosing: SourcePicker(viewModel: viewModel)
        case .reading:
            VStack(spacing: DSSpacing.lg) {
                LoadingView(message: Text("receipts.reading", bundle: .module))
                Button { viewModel.cancel() } label: { Text("receipts.stop", bundle: .module) }
                    .buttonStyle(.ds(.secondary))
                    .padding(DSSpacing.md)
            }
        case let .review(review):
            ReviewView(viewModel: review, hint: hint) {
                say("receipts.saved", locale)
                onSaved()
                dismiss()
            }
        }
    }
}

extension AddReceiptViewModel.Problem {
    var key: String { self == .image ? "receipts.problem.image" : "receipts.problem.other" }
}

/// The camera or a photo.
private struct SourcePicker: View {
    let viewModel: AddReceiptViewModel
    @State private var photo: PhotosPickerItem?
    @State private var camera = CameraViewModel()
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                if let problem = viewModel.problem {
                    StatusBanner(
                        systemImage: "exclamationmark.triangle",
                        message: Text(LocalizedStringKey(problem.key), bundle: .module)
                    )
                }
                Text("receipts.intro", bundle: .module).font(DSFont.body).foregroundStyle(DSColor.textPrimary)
                cameraButton
                PhotosPicker(selection: $photo, matching: .images) {
                    Label { Text("receipts.fromPhotos", bundle: .module) } icon: { Image(systemName: "photo") }
                }
                .buttonStyle(.ds(.secondary))
                .accessibilityIdentifier("receipts.photos")
                #if DEBUG
                    SamplePictureButton(viewModel: viewModel)
                #endif
            }
            .padding(DSSpacing.md)
        }
        .onChange(of: photo) { _, item in
            guard let item else { return }
            photo = nil
            viewModel.start {
                guard let data = try await item.loadTransferable(type: Data.self) else {
                    throw ReceiptProblem.unreadableImage
                }
                return data
            }
        }
        .dsCover(isPresented: $camera.isShown) {
            DocumentScanner { result in
                camera.isShown = false
                guard let result else { return }
                viewModel.start { try await ReceiptPages.jpeg(try result.get()) }
            }
            .ignoresSafeArea()
        }
    }

    @ViewBuilder private var cameraButton: some View {
        switch camera.state {
        case .missing:
            StatusBanner(systemImage: "camera", message: Text("receipts.camera.missing", bundle: .module))
        case .denied:
            StatusBanner(systemImage: "camera", message: Text("receipts.camera.denied", bundle: .module))
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            } label: {
                Text("receipts.camera.settings", bundle: .module)
            }
            .buttonStyle(.ds(.secondary))
            .accessibilityIdentifier("receipts.settings")
        case .ready:
            Button { Task { await camera.open() } } label: {
                Label { Text("receipts.scan", bundle: .module) } icon: { Image(systemName: "camera") }
            }
            .buttonStyle(.ds(.primary))
            .accessibilityIdentifier("receipts.scan")
        }
    }
}

#if DEBUG
    /// The simulator has no camera. `RECEIPT_IMAGE` names a picture, so a UI test goes through the real recognition.
    private struct SamplePictureButton: View {
        let viewModel: AddReceiptViewModel
        private let path = ProcessInfo.processInfo.environment["RECEIPT_IMAGE"]

        var body: some View {
            if let path {
                Button { viewModel.start { try Data(contentsOf: URL(filePath: path)) } } label: {
                    Text(verbatim: "Sample picture")
                }
                .buttonStyle(.ds(.secondary))
                .accessibilityIdentifier("receipts.sample")
            }
        }
    }
#endif

/// With VoiceOver a screen that changes by itself has to say so.
func say(_ key: String, _ locale: Locale) {
    AccessibilityNotification.Announcement(receiptText(key, locale)).post()
}

/// Text for a title or an announcement, which SwiftUI does not translate again by itself (ADR 003).
func receiptText(_ key: String, _ locale: Locale) -> String {
    Bundle.module.localizedBundle(for: locale).localizedString(forKey: key, value: nil, table: nil)
}

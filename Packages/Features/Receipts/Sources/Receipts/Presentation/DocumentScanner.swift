import AVFoundation
import Observation
import SwiftUI
import VisionKit

/// Whether the camera can be used, and asking for it.
@MainActor
@Observable
final class CameraViewModel {
    enum State: Equatable { case ready, denied, missing }

    private(set) var state: State
    var isShown = false
    private let status: () -> AVAuthorizationStatus
    private let ask: () async -> Bool

    init(
        isSupported: Bool = VNDocumentCameraViewController.isSupported,
        status: @escaping () -> AVAuthorizationStatus = { AVCaptureDevice.authorizationStatus(for: .video) },
        ask: @escaping () async -> Bool = { await AVCaptureDevice.requestAccess(for: .video) }
    ) {
        self.status = status
        self.ask = ask
        state = isSupported ? Self.state(status()) : .missing
        #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-cameraDenied") { state = .denied }
        #endif
    }

    /// The scanner shows a black screen without permission, so it is asked for first.
    func open() async {
        guard state != .missing else { return }
        if status() == .notDetermined {
            state = await ask() ? .ready : .denied
        } else {
            state = Self.state(status())
        }
        isShown = state == .ready
    }

    private static func state(_ status: AVAuthorizationStatus) -> State {
        status == .denied || status == .restricted ? .denied : .ready
    }
}

/// The system's scanner. It finds the edges and straightens the page.
struct DocumentScanner: UIViewControllerRepresentable {
    /// Nil when the person closed it. Only the first page is used.
    let onEnd: (Result<Data, any Error>?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onEnd: onEnd) }

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {}

    @MainActor
    final class Coordinator: NSObject, @MainActor VNDocumentCameraViewControllerDelegate {
        private let onEnd: (Result<Data, any Error>?) -> Void
        init(onEnd: @escaping (Result<Data, any Error>?) -> Void) { self.onEnd = onEnd }

        func documentCameraViewController(
            _ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan
        ) {
            guard scan.pageCount > 0, let data = scan.imageOfPage(at: 0).jpegData(compressionQuality: 0.9) else {
                return onEnd(.failure(ReceiptProblem.unreadableImage))
            }
            onEnd(.success(data))
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) { onEnd(nil) }

        func documentCameraViewController(
            _ controller: VNDocumentCameraViewController, didFailWithError error: any Error
        ) { onEnd(.failure(error)) }
    }
}

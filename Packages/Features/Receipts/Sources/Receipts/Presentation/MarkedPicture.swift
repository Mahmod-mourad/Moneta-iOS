import CoreGraphics
import DesignSystem
import SwiftUI

/// The picture with a frame around each guess that a field shows.
struct MarkedPicture: View {
    let jpeg: Data
    let regions: [CGRect]
    @State private var image: CGImage?
    @State private var isZoomed = false

    var body: some View {
        Group {
            if let image {
                Button { isZoomed = true } label: { picture(image) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("receipts.picture", bundle: .module))
                    .accessibilityHint(Text("receipts.picture.hint", bundle: .module))
                    .accessibilityIdentifier("receipts.picture")
            } else {
                LoadingView()
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 320)
        .task { image = await Self.decode(jpeg) }
        .fullScreenCover(isPresented: $isZoomed) { if let image { ZoomView(image: image) } }
    }

    private func picture(_ image: CGImage) -> some View {
        Image(decorative: image, scale: 1)
            .resizable()
            .scaledToFit()
            .overlay {
                GeometryReader { space in
                    ForEach(Array(regions.enumerated()), id: \.offset) { _, region in
                        RoundedRectangle(cornerRadius: DSRadius.sm)
                            .stroke(DSColor.accent, lineWidth: 3)
                            .frame(
                                width: region.width * space.size.width + 8,
                                height: region.height * space.size.height + 8
                            )
                            .position(x: region.midX * space.size.width, y: region.midY * space.size.height)
                    }
                }
                // Places in a picture are not turned around with the language.
                .environment(\.layoutDirection, .leftToRight)
            }
    }

    @concurrent
    private static func decode(_ jpeg: Data) async -> CGImage? { ImagePreparer.image(jpeg, pixels: ImagePreparer.fullSize) }
}

/// Full screen. Pinch or double tap to zoom.
struct ZoomView: View {
    let image: CGImage
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZoomingImage(image: image)
            .ignoresSafeArea()
            .background(DSColor.background)
            .overlay(alignment: .topTrailing) {
                Button { dismiss() } label: {
                    Label { Text("receipts.close", bundle: .module) } icon: { Image(systemName: "xmark") }
                        .labelStyle(.iconOnly)
                        .frame(width: DSTarget.minimum, height: DSTarget.minimum)
                        .background(DSColor.surface, in: Circle())
                        .overlay(Circle().stroke(DSColor.border))
                }
                .foregroundStyle(DSColor.textPrimary)
                .padding(DSSpacing.md)
                .accessibilityIdentifier("receipts.zoom.close")
            }
            // A cover lies above the app, as a sheet does, so it hides itself in the app switcher.
            .overlay { if scenePhase != .active { PrivacyCover() } }
    }
}

private struct ZoomingImage: UIViewRepresentable {
    let image: CGImage

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIScrollView {
        let scroll = UIScrollView()
        scroll.maximumZoomScale = 6
        scroll.delegate = context.coordinator
        let picture = context.coordinator.picture
        picture.image = UIImage(cgImage: image)
        picture.contentMode = .scaleAspectFit
        picture.frame = scroll.bounds
        picture.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        picture.isAccessibilityElement = true
        picture.accessibilityTraits = .image
        picture.accessibilityLabel = receiptText("receipts.picture", context.environment.locale)
        picture.accessibilityIdentifier = "receipts.zoom"
        scroll.addSubview(picture)
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.zoom(_:)))
        tap.numberOfTapsRequired = 2
        scroll.addGestureRecognizer(tap)
        return scroll
    }

    func updateUIView(_ scroll: UIScrollView, context: Context) {}

    @MainActor
    final class Coordinator: NSObject, UIScrollViewDelegate {
        let picture = UIImageView()

        func viewForZooming(in scroll: UIScrollView) -> UIView? { picture }

        @objc func zoom(_ tap: UITapGestureRecognizer) {
            guard let scroll = tap.view as? UIScrollView else { return }
            guard scroll.zoomScale == 1 else { return scroll.setZoomScale(1, animated: true) }
            let point = tap.location(in: picture)
            let size = CGSize(width: scroll.bounds.width / 3, height: scroll.bounds.height / 3)
            let place = CGRect(
                x: point.x - size.width / 2, y: point.y - size.height / 2, width: size.width, height: size.height
            )
            scroll.zoom(to: place, animated: !UIAccessibility.isReduceMotionEnabled)
        }
    }
}

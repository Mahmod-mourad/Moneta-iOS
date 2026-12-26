import AVFoundation
import DesignSystem
import SwiftUI

/// Full screen. Pinch, double tap, or use the buttons, which also work with Voice Control and Switch Control.
struct ZoomView: View {
    let image: CGImage
    var boxes: [CGRect] = []
    @State private var scale = 1.0
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZoomingImage(image: image, boxes: boxes, scale: $scale)
            .ignoresSafeArea()
            .background(DSColor.background)
            .overlay(alignment: .topTrailing) {
                button("receipts.close", "xmark") { dismiss() }
                    .accessibilityIdentifier("receipts.zoom.close")
                    .padding(DSSpacing.md)
            }
            .overlay(alignment: .bottomTrailing) {
                HStack(spacing: DSSpacing.md) {
                    button("receipts.zoom.out", "minus.magnifyingglass") { scale = max(1, scale / 2) }
                        .disabled(scale <= 1)
                    button("receipts.zoom.in", "plus.magnifyingglass") { scale = min(ZoomingImage.most, scale * 2) }
                        .disabled(scale >= ZoomingImage.most)
                }
                .padding(DSSpacing.md)
            }
            .accessibilityAction(.escape) { dismiss() }
    }

    private func button(_ name: LocalizedStringKey, _ symbol: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label { Text(name, bundle: .module) } icon: { Image(systemName: symbol) }
                .labelStyle(.iconOnly)
                .frame(width: DSTarget.minimum, height: DSTarget.minimum)
                .background(DSColor.surface, in: Circle())
                .overlay(Circle().stroke(DSColor.border))
        }
        .foregroundStyle(DSColor.textPrimary)
    }
}

private struct ZoomingImage: UIViewRepresentable {
    static let most = 8.0
    let image: CGImage
    let boxes: [CGRect]
    @Binding var scale: Double

    func makeCoordinator() -> Coordinator { Coordinator(scale: $scale) }

    func makeUIView(context: Context) -> UIScrollView {
        let scroll = UIScrollView()
        scroll.maximumZoomScale = Self.most
        scroll.delegate = context.coordinator
        let picture = context.coordinator.picture
        picture.image = UIImage(cgImage: image)
        picture.boxes = boxes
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

    /// Only the buttons change it from outside. A pinch reports its end, so this does not work against it.
    func updateUIView(_ scroll: UIScrollView, context: Context) {
        guard !scroll.isZooming, abs(scroll.zoomScale - scale) > 0.01 else { return }
        scroll.setZoomScale(scale, animated: !UIAccessibility.isReduceMotionEnabled)
    }

    @MainActor
    final class Coordinator: NSObject, UIScrollViewDelegate {
        let picture = FramedImageView()
        private let scale: Binding<Double>

        init(scale: Binding<Double>) { self.scale = scale }

        func viewForZooming(in scroll: UIScrollView) -> UIView? { picture }

        func scrollViewDidEndZooming(_ scroll: UIScrollView, with view: UIView?, atScale: CGFloat) {
            if abs(scale.wrappedValue - atScale) > 0.01 { scale.wrappedValue = atScale }
        }

        @objc func zoom(_ tap: UITapGestureRecognizer) {
            guard let scroll = tap.view as? UIScrollView else { return }
            let isAnimated = !UIAccessibility.isReduceMotionEnabled
            guard scroll.zoomScale == 1 else { return scroll.setZoomScale(1, animated: isAnimated) }
            let point = tap.location(in: picture)
            let size = CGSize(width: scroll.bounds.width / 3, height: scroll.bounds.height / 3)
            let place = CGRect(
                x: point.x - size.width / 2, y: point.y - size.height / 2, width: size.width, height: size.height
            )
            scroll.zoom(to: place, animated: isAnimated)
        }
    }
}

/// A picture with frames that grow with it.
private final class FramedImageView: UIImageView {
    var boxes: [CGRect] = []
    private let frames = CAShapeLayer()

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let image, !boxes.isEmpty else { return }
        let shown = AVMakeRect(aspectRatio: image.size, insideRect: bounds)
        let path = CGMutablePath()
        for box in boxes {
            path.addRect(CGRect(
                x: shown.minX + box.minX * shown.width, y: shown.minY + box.minY * shown.height,
                width: box.width * shown.width, height: box.height * shown.height
            ).insetBy(dx: -2, dy: -2))
        }
        frames.path = path
        frames.fillColor = nil
        frames.lineWidth = 1
        // The paper is white in dark mode too.
        let light = UITraitCollection(userInterfaceStyle: .light)
        frames.strokeColor = UIColor(DSColor.accent).resolvedColor(with: light).cgColor
        if frames.superlayer == nil { layer.addSublayer(frames) }
    }
}

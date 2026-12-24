import CoreGraphics
import DesignSystem
import SwiftUI

/// The picture with a frame around each guess that a field shows.
struct MarkedPicture: View {
    let jpeg: Data
    let marks: [Mark]
    @State private var image: CGImage?
    @State private var isMissing = false
    @State private var isZoomed = false
    @Environment(\.locale) private var locale

    var body: some View {
        Group {
            if let image {
                Button { isZoomed = true } label: { picture(image) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("receipts.picture", bundle: .module))
                    // The frames, for someone who does not see them.
                    .accessibilityValue(Text(verbatim: names))
                    .accessibilityHint(Text("receipts.picture.hint", bundle: .module))
                    .accessibilityIdentifier("receipts.picture")
            } else if isMissing {
                Text("receipts.picture.missing", bundle: .module).foregroundStyle(DSColor.textSecondary)
            } else {
                LoadingView()
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 320)
        .task {
            image = await Self.decode(jpeg)
            isMissing = image == nil
        }
        .dsCover(isPresented: $isZoomed) { if let image { ZoomView(image: image, boxes: marks.map(\.box)) } }
    }

    private var names: String { marks.map { receiptText($0.field, locale) }.joined(separator: ", ") }

    private func picture(_ image: CGImage) -> some View {
        Image(decorative: image, scale: 1)
            .resizable()
            .scaledToFit()
            .overlay {
                GeometryReader { space in
                    ForEach(Array(marks.enumerated()), id: \.offset) { _, mark in
                        RoundedRectangle(cornerRadius: DSRadius.sm)
                            .stroke(DSColor.accent, lineWidth: 2)
                            .frame(
                                width: mark.box.width * space.size.width + 6,
                                height: mark.box.height * space.size.height + 4
                            )
                            .position(x: mark.box.midX * space.size.width, y: mark.box.midY * space.size.height)
                    }
                }
                // Places in a picture are not turned around with the language, and paper stays white in dark mode.
                .environment(\.layoutDirection, .leftToRight)
                .environment(\.colorScheme, .light)
            }
    }

    @concurrent
    private static func decode(_ jpeg: Data) async -> CGImage? {
        ImagePreparer.image(jpeg, pixels: ImagePreparer.fullSize)
    }
}

@testable import DesignSystem
import SwiftUI
import Testing
import UIKit

/// Draws a view to an image and compares it with a reference PNG saved next to the tests.
///
/// It uses `ImageRenderer`, not a snapshot library (ADR 017). The pictures are only comparable on the
/// same simulator model and OS, so the check is pinned to iPhone 18 Pro on iOS 27.2 (see docs/testing.md).
///
/// - Run them with `-testLanguage en -testRegion US`. iOS makes lines of text taller when Arabic is among the
///   languages of the device, so without it the pictures depend on whose simulator it is.
/// - To record or update references: `TEST_RUNNER_RECORD_SNAPSHOTS=1 xcodebuild test ...`. A run that
///   records always reports an issue, so recording cannot be left on by accident.
/// - A mismatch writes the new picture to the temp folder, or to `SNAPSHOT_FOLDER` if that is set (CI does),
///   and names the path in the failure.
@MainActor
enum Snapshot {
    /// A channel counts as different only when it moves by more than this (out of 255), so
    /// anti-aliasing noise does not fail a test.
    private static let channelTolerance = 2
    /// The share of pixels that may differ. The renderer gives identical pictures run after run, so this
    /// is small: changing one digit of "4,820.35" moves 0.1% to 0.35% of a picture and must fail.
    private static let pixelTolerance = 0.0002
    private static let width: CGFloat = 360

    static func check(
        _ view: some View,
        named name: String,
        _ variant: DSPreviewVariant,
        height: CGFloat = 200,
        filePath: String = #filePath,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let label = "\(name)-\(variant)"
        guard Locale.preferredLanguages.allSatisfy({ $0.hasPrefix("en") }) else {
            let why = "The pictures are for a device in English. Add -testLanguage en -testRegion US to xcodebuild."
            Issue.record(Comment(rawValue: why), sourceLocation: sourceLocation)
            return
        }
        guard let actual = render(view, variant: variant, height: height) else {
            Issue.record("Could not render \(label)", sourceLocation: sourceLocation)
            return
        }
        guard !isFlat(actual) else {
            let why = "\(label) rendered as one flat color. Something was not drawn."
            Issue.record(Comment(rawValue: why), sourceLocation: sourceLocation)
            return
        }
        let folder = URL(fileURLWithPath: filePath).deletingLastPathComponent()
            .appendingPathComponent("__Snapshots__")
        let referenceURL = folder.appendingPathComponent("\(label).png")

        if ProcessInfo.processInfo.environment["RECORD_SNAPSHOTS"] == "1" {
            record(actual, to: referenceURL, label: label, sourceLocation: sourceLocation)
            return
        }
        guard let data = try? Data(contentsOf: referenceURL), let reference = UIImage(data: data) else {
            let why = "No reference for \(label). Record it (see SnapshotSupport.swift)."
            Issue.record(Comment(rawValue: why), sourceLocation: sourceLocation)
            return
        }
        compare(actual, with: reference, label: label, sourceLocation: sourceLocation)
    }

    private static func render(_ view: some View, variant: DSPreviewVariant, height: CGFloat) -> UIImage? {
        // `preferredColorScheme` only affects a real window, so the scheme is set on the environment.
        // `ImageRenderer` also cannot draw a `ScrollView`: callers give a height tall enough that
        // nothing needs to scroll, and `check` fails on a picture that is one flat color.
        let content = view
            .dsPreview(variant)
            .environment(\.colorScheme, variant == .arabicDark ? .dark : .light)
            .frame(width: width, height: height)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 2
        renderer.proposedSize = ProposedViewSize(width: width, height: height)
        return renderer.uiImage
    }

    private static func record(_ image: UIImage, to url: URL, label: String, sourceLocation: SourceLocation) {
        do {
            let folder = url.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            guard let data = image.pngData() else {
                Issue.record("Could not make a PNG of \(label)", sourceLocation: sourceLocation)
                return
            }
            try data.write(to: url)
            Issue.record("Recorded \(label). Turn recording off and run again.", sourceLocation: sourceLocation)
        } catch {
            Issue.record("Could not save \(label): \(error)", sourceLocation: sourceLocation)
        }
    }

    private static func compare(
        _ actual: UIImage,
        with reference: UIImage,
        label: String,
        sourceLocation: SourceLocation
    ) {
        guard let left = pixels(of: actual), let right = pixels(of: reference) else {
            Issue.record("Could not read the pixels of \(label)", sourceLocation: sourceLocation)
            return
        }
        guard left.size == right.size else {
            let why = "size \(left.size) is not \(right.size)"
            fail(actual, label: label, why: why, sourceLocation: sourceLocation)
            return
        }
        var different = 0
        for index in stride(from: 0, to: left.bytes.count, by: 4) {
            let moved = (0 ..< 4).contains { channel in
                abs(Int(left.bytes[index + channel]) - Int(right.bytes[index + channel])) > channelTolerance
            }
            if moved { different += 1 }
        }
        let share = Double(different) / Double(left.bytes.count / 4)
        if share > pixelTolerance {
            let why = "\(different) pixels differ (\(share * 100)%)"
            fail(actual, label: label, why: why, sourceLocation: sourceLocation)
        }
    }

    private static func fail(
        _ image: UIImage,
        label: String,
        why: String,
        sourceLocation: SourceLocation
    ) {
        let folder = ProcessInfo.processInfo.environment["SNAPSHOT_FOLDER"].map { URL(fileURLWithPath: $0) }
        let url = (folder ?? FileManager.default.temporaryDirectory).appendingPathComponent("snapshot-\(label).png")
        try? image.pngData()?.write(to: url)
        Issue.record("\(label): \(why). New picture: \(url.path)", sourceLocation: sourceLocation)
    }

    private static func isFlat(_ image: UIImage) -> Bool {
        guard let picture = pixels(of: image), picture.bytes.count >= 4 else { return true }
        let first = Array(picture.bytes[0 ..< 4])
        return stride(from: 4, to: picture.bytes.count, by: 4).allSatisfy { index in
            Array(picture.bytes[index ..< index + 4]) == first
        }
    }

    private static func pixels(of image: UIImage) -> (size: CGSize, bytes: [UInt8])? {
        guard let cgImage = image.cgImage else { return nil }
        let width = cgImage.width
        let height = cgImage.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB), let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width * 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return drawn ? (CGSize(width: width, height: height), bytes) : nil
    }
}

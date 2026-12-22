// Draws the Moneta app icon: a 1024 x 1024 PNG, no transparency (the App Store rejects an alpha
// channel), original artwork made only from shapes. Run: swift scripts/make-icon.swift <output.png>
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let size = 1024
let output = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.png"

let space = CGColorSpaceCreateDeviceRGB()
// noneSkipLast: three colour channels and no alpha, as the App Store requires.
guard let context = CGContext(
    data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
) else {
    fatalError("Could not make a drawing context")
}

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: space, components: [r / 255, g / 255, b / 255, a])!
}

// Background: deep blue to a lighter blue, top left to bottom right.
let gradient = CGGradient(
    colorsSpace: space, colors: [color(10, 42, 110), color(32, 108, 214)] as CFArray, locations: [0, 1]
)!
context.drawLinearGradient(
    gradient, start: CGPoint(x: 0, y: CGFloat(size)), end: CGPoint(x: CGFloat(size), y: 0), options: []
)

// Two arrows, one each way: money moving between accounts.
let white = color(255, 255, 255)
context.setStrokeColor(white)
context.setFillColor(white)
context.setLineWidth(76)
context.setLineCap(.round)
context.setLineJoin(.round)

func arrow(from start: CGPoint, to end: CGPoint) {
    context.move(to: start)
    context.addLine(to: end)
    context.strokePath()
    let direction: CGFloat = end.x > start.x ? 1 : -1
    context.move(to: CGPoint(x: end.x - direction * 120, y: end.y + 110))
    context.addLine(to: end)
    context.addLine(to: CGPoint(x: end.x - direction * 120, y: end.y - 110))
    context.strokePath()
}

arrow(from: CGPoint(x: 250, y: 650), to: CGPoint(x: 774, y: 650))
arrow(from: CGPoint(x: 774, y: 374), to: CGPoint(x: 250, y: 374))

// A small coin between them.
context.setFillColor(color(255, 205, 64))
context.fillEllipse(in: CGRect(x: 512 - 70, y: 512 - 70, width: 140, height: 140))

guard let image = context.makeImage(),
      let destination = CGImageDestinationCreateWithURL(
          URL(fileURLWithPath: output) as CFURL, UTType.png.identifier as CFString, 1, nil
      )
else { fatalError("Could not prepare the PNG") }
CGImageDestinationAddImage(destination, image, nil)
guard CGImageDestinationFinalize(destination) else { fatalError("Could not write the PNG") }
print("wrote \(output)")

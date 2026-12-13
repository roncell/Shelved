// Draws the 1024×1024 app icon: book spines on a shelf.
// Usage: swift Scripts/make-app-icon.swift Shelved/Assets.xcassets/AppIcon.appiconset/AppIcon.png
import AppKit

let size = 1024
let output = CommandLine.arguments.dropFirst().first ?? "AppIcon.png"

guard let context = CGContext(
    data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
    space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue   // App Store icons can't have transparency
) else { fatalError("No context") }

func color(_ hex: UInt32) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}

// Background: deep teal gradient.
let gradient = CGGradient(colorsSpace: nil, colors: [color(0x0E4D64), color(0x137C8B)] as CFArray, locations: [0, 1])!
context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: size), end: CGPoint(x: size, y: 0), options: [])

// Shelf.
let shelfY: CGFloat = 250
context.setFillColor(color(0xF4E9D8))
context.fill(CGRect(x: 150, y: shelfY - 36, width: 724, height: 36))

// Spines: x, width, height, color. The last one leans on its neighbor.
let spines: [(CGFloat, CGFloat, CGFloat, UInt32)] = [
    (190, 110, 470, 0xF2A541), (310, 90, 540, 0xF4E9D8), (410, 120, 420, 0xE4572E), (540, 100, 500, 0x76B041),
]
for (x, width, height, hex) in spines {
    let rect = CGRect(x: x, y: shelfY, width: width, height: height)
    context.setFillColor(color(hex))
    context.addPath(CGPath(roundedRect: rect, cornerWidth: 14, cornerHeight: 14, transform: nil))
    context.fillPath()
    // Two bands across each spine.
    context.setFillColor(color(0x0E4D64).copy(alpha: 0.25) ?? color(0x0E4D64))
    context.fill(CGRect(x: x, y: shelfY + height * 0.18, width: width, height: 18))
    context.fill(CGRect(x: x, y: shelfY + height * 0.78, width: width, height: 18))
}
context.saveGState()
context.translateBy(x: 660, y: shelfY)
context.rotate(by: -0.28)
context.setFillColor(color(0xF2A541))
context.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: 105, height: 450), cornerWidth: 14, cornerHeight: 14, transform: nil))
context.fillPath()
context.restoreGState()

guard let image = context.makeImage(),
      let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
else { fatalError("Couldn't encode PNG") }
try data.write(to: URL(fileURLWithPath: output))
print("Wrote \(output)")

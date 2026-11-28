// SPDX-License-Identifier: GPL-3.0-or-later
// Original vector brand artwork, rasterized at native icon sizes with AppKit.
import AppKit
import Foundation

let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = size * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0)!
        let graphics = NSGraphicsContext(bitmapImageRep: bitmap)!
        NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = graphics
        let context = graphics.cgContext
        context.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)
        let space = CGColorSpaceCreateDeviceRGB()
        let background = CGPath(roundedRect: CGRect(x: 52, y: 52, width: 920, height: 920), cornerWidth: 210, cornerHeight: 210, transform: nil)
        context.saveGState(); context.addPath(background); context.clip()
        let dark = CGGradient(colorsSpace: space, colors: [NSColor(red: 0.17, green: 0.16, blue: 0.26, alpha: 1).cgColor,
            NSColor(red: 0.06, green: 0.07, blue: 0.12, alpha: 1).cgColor] as CFArray, locations: [0, 1])!
        context.drawLinearGradient(dark, start: CGPoint(x: 200,y: 950), end: CGPoint(x: 850,y: 100), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        context.restoreGState()
        context.addPath(background); context.setStrokeColor(NSColor.white.withAlphaComponent(0.12).cgColor); context.setLineWidth(2); context.strokePath()
        let arch = CGMutablePath()
        arch.move(to: CGPoint(x: 260,y: 300))
        arch.addCurve(to: CGPoint(x: 512,y: 760), control1: CGPoint(x: 340,y: 520), control2: CGPoint(x: 425,y: 760))
        arch.addCurve(to: CGPoint(x: 764,y: 300), control1: CGPoint(x: 599,y: 760), control2: CGPoint(x: 684,y: 520))
        context.saveGState()
        context.addPath(arch); context.setLineWidth(88); context.setLineCap(.round); context.replacePathWithStrokedPath(); context.clip()
        let gradient = CGGradient(colorsSpace: space, colors: [NSColor(red: 0.92, green: 0.48, blue: 0.84, alpha: 1).cgColor,
            NSColor(red: 0.62, green: 0.49, blue: 1, alpha: 1).cgColor,
            NSColor(red: 0.26, green: 0.86, blue: 0.78, alpha: 1).cgColor] as CFArray, locations: [0,0.5,1])!
        context.drawLinearGradient(gradient, start: CGPoint(x: 260,y: 500), end: CGPoint(x: 765,y: 500), options: [.drawsBeforeStartLocation,.drawsAfterEndLocation])
        context.restoreGState()
        context.setFillColor(NSColor(red: 0.75,green: 0.66,blue: 1,alpha: 1).cgColor)
        context.addPath(CGPath(roundedRect: CGRect(x: 417,y: 370,width: 190,height: 60),cornerWidth: 30,cornerHeight: 30,transform: nil)); context.fillPath()
        NSGraphicsContext.restoreGraphicsState()
        let suffix = scale == 2 ? "@2x" : ""
        try bitmap.representation(using: .png, properties: [:])!.write(to: directory.appendingPathComponent("icon_\(size)x\(size)\(suffix).png"))
    }
}

#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: generate-icon.swift <output-icns-path>\n", stderr)
    exit(1)
}

let outputICNS = URL(fileURLWithPath: CommandLine.arguments[1])
let tmpDir = FileManager.default.temporaryDirectory
    .appendingPathComponent("SideStickiesIcon-\(UUID().uuidString)", isDirectory: true)
let iconsetDir = tmpDir.appendingPathComponent("AppIcon.iconset", isDirectory: true)
try FileManager.default.createDirectory(at: iconsetDir, withIntermediateDirectories: true)

func drawIcon(size: CGFloat) -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()
    guard let ctx = NSGraphicsContext.current?.cgContext else {
        image.unlockFocus()
        return image
    }
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    let s = size / 1024.0
    ctx.scaleBy(x: s, y: s)

    // macOS Big Sur / Sequoia / Tahoe standard squircle canvas (inset 100 on 1024)
    let tileRect = CGRect(x: 100, y: 100, width: 824, height: 824)
    let tileRadius: CGFloat = 186
    let tilePath = NSBezierPath(roundedRect: tileRect, xRadius: tileRadius, yRadius: tileRadius)

    // Soft outer drop shadow
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 36, color: NSColor.black.withAlphaComponent(0.32).cgColor)
    NSColor(srgbRed: 0.12, green: 0.15, blue: 0.25, alpha: 1.0).setFill()
    tilePath.fill()
    ctx.restoreGState()

    // Clip to squircle tile
    ctx.saveGState()
    tilePath.addClip()

    // Modern deep midnight-slate vertical gradient backdrop
    let bgGrad = NSGradient(colors: [
        NSColor(srgbRed: 0.16, green: 0.21, blue: 0.35, alpha: 1.0),
        NSColor(srgbRed: 0.10, green: 0.13, blue: 0.23, alpha: 1.0)
    ])!
    bgGrad.draw(in: tileRect, angle: -90)

    // Three signature colorful edge ribbons docked to the right side of the tile
    let ribbons: [(y: CGFloat, h: CGFloat, w: CGFloat, color: NSColor)] = [
        (640, 128, 76, NSColor(srgbRed: 0.95, green: 0.79, blue: 0.24, alpha: 1.0)), // warm yellow
        (500, 124, 62, NSColor(srgbRed: 0.49, green: 0.75, blue: 0.96, alpha: 1.0)), // sky blue
        (364, 124, 62, NSColor(srgbRed: 0.54, green: 0.85, blue: 0.64, alpha: 1.0)), // mint green
    ]
    for rb in ribbons {
        let rRect = CGRect(x: tileRect.maxX - rb.w, y: rb.y, width: rb.w + 20, height: rb.h)
        let rPath = NSBezierPath(roundedRect: rRect, xRadius: 28, yRadius: 28)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: -6, height: -6), blur: 16, color: NSColor.black.withAlphaComponent(0.28).cgColor)
        rb.color.setFill()
        rPath.fill()
        ctx.restoreGState()
    }

    // Main floating warm-yellow sticky note card with folded bottom-right corner
    let cardRect = CGRect(x: 196, y: 224, width: 576, height: 576)
    let cr: CGFloat = 88
    let fold: CGFloat = 136

    let cardPath = NSBezierPath()
    cardPath.move(to: NSPoint(x: cardRect.minX + cr, y: cardRect.maxY))
    cardPath.line(to: NSPoint(x: cardRect.maxX - cr, y: cardRect.maxY))
    cardPath.curve(
        to: NSPoint(x: cardRect.maxX, y: cardRect.maxY - cr),
        controlPoint1: NSPoint(x: cardRect.maxX, y: cardRect.maxY),
        controlPoint2: NSPoint(x: cardRect.maxX, y: cardRect.maxY)
    )
    cardPath.line(to: NSPoint(x: cardRect.maxX, y: cardRect.minY + fold))
    cardPath.line(to: NSPoint(x: cardRect.maxX - fold, y: cardRect.minY))
    cardPath.line(to: NSPoint(x: cardRect.minX + cr, y: cardRect.minY))
    cardPath.curve(
        to: NSPoint(x: cardRect.minX, y: cardRect.minY + cr),
        controlPoint1: NSPoint(x: cardRect.minX, y: cardRect.minY),
        controlPoint2: NSPoint(x: cardRect.minX, y: cardRect.minY)
    )
    cardPath.line(to: NSPoint(x: cardRect.minX, y: cardRect.maxY - cr))
    cardPath.curve(
        to: NSPoint(x: cardRect.minX + cr, y: cardRect.maxY),
        controlPoint1: NSPoint(x: cardRect.minX, y: cardRect.maxY),
        controlPoint2: NSPoint(x: cardRect.minX, y: cardRect.maxY)
    )
    cardPath.close()

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -20), blur: 40, color: NSColor.black.withAlphaComponent(0.38).cgColor)
    NSColor(srgbRed: 1.0, green: 0.91, blue: 0.52, alpha: 1.0).setFill()
    cardPath.fill()
    ctx.restoreGState()

    // Subtle top-to-bottom warm glow gradient on the card
    ctx.saveGState()
    cardPath.addClip()
    let cardGrad = NSGradient(colors: [
        NSColor(srgbRed: 1.0, green: 0.94, blue: 0.62, alpha: 1.0),
        NSColor(srgbRed: 0.99, green: 0.86, blue: 0.40, alpha: 1.0)
    ])!
    cardGrad.draw(in: cardRect, angle: -90)
    ctx.restoreGState()

    // Folded corner flap
    let flapPath = NSBezierPath()
    let fr: CGFloat = 34
    flapPath.move(to: NSPoint(x: cardRect.maxX - fold, y: cardRect.minY))
    flapPath.line(to: NSPoint(x: cardRect.maxX - fold, y: cardRect.minY + fold - fr))
    flapPath.curve(
        to: NSPoint(x: cardRect.maxX - fold + fr, y: cardRect.minY + fold),
        controlPoint1: NSPoint(x: cardRect.maxX - fold, y: cardRect.minY + fold),
        controlPoint2: NSPoint(x: cardRect.maxX - fold, y: cardRect.minY + fold)
    )
    flapPath.line(to: NSPoint(x: cardRect.maxX, y: cardRect.minY + fold))
    flapPath.close()
    NSColor(srgbRed: 0.90, green: 0.74, blue: 0.22, alpha: 1.0).setFill()
    flapPath.fill()

    // Clean checklist lines inside the note
    let ink = NSColor(srgbRed: 0.24, green: 0.20, blue: 0.11, alpha: 0.78)
    let softInk = NSColor(srgbRed: 0.24, green: 0.20, blue: 0.11, alpha: 0.42)

    // Row 1 (checked circle + bar)
    let check1 = NSBezierPath(ovalIn: CGRect(x: 274, y: 618, width: 44, height: 44))
    ink.setFill()
    check1.fill()
    let bar1 = NSBezierPath(roundedRect: CGRect(x: 344, y: 628, width: 310, height: 24), xRadius: 12, yRadius: 12)
    ink.setFill()
    bar1.fill()

    // Row 2 (unchecked ring + bar)
    let check2 = NSBezierPath(ovalIn: CGRect(x: 276, y: 516, width: 40, height: 40))
    check2.lineWidth = 10
    ink.setStroke()
    check2.stroke()
    let bar2 = NSBezierPath(roundedRect: CGRect(x: 344, y: 524, width: 256, height: 24), xRadius: 12, yRadius: 12)
    ink.setFill()
    bar2.fill()

    // Row 3 (soft accent bar)
    let check3 = NSBezierPath(ovalIn: CGRect(x: 276, y: 414, width: 40, height: 40))
    check3.lineWidth = 10
    softInk.setStroke()
    check3.stroke()
    let bar3 = NSBezierPath(roundedRect: CGRect(x: 344, y: 422, width: 196, height: 24), xRadius: 12, yRadius: 12)
    softInk.setFill()
    bar3.fill()

    // Subtle inner specular highlight border around squircle
    let innerBorder = NSBezierPath(roundedRect: tileRect.insetBy(dx: 3, dy: 3), xRadius: tileRadius - 3, yRadius: tileRadius - 3)
    innerBorder.lineWidth = 5
    NSColor.white.withAlphaComponent(0.14).setStroke()
    innerBorder.stroke()

    ctx.restoreGState()
    image.unlockFocus()
    return image
}

func savePNG(_ image: NSImage, pixels: Int, to url: URL) throws {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixels,
        pixelsHigh: pixels,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .calibratedRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: pixels, height: pixels)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    image.draw(in: NSRect(x: 0, y: 0, width: pixels, height: pixels))
    NSGraphicsContext.restoreGraphicsState()
    let data = rep.representation(using: .png, properties: [:])!
    try data.write(to: url)
}

let master = drawIcon(size: 1024)
let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]

for (name, px) in specs {
    try savePNG(master, pixels: px, to: iconsetDir.appendingPathComponent(name))
}

let proc = Process()
proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
proc.arguments = ["-c", "icns", iconsetDir.path, "-o", outputICNS.path]
try proc.run()
proc.waitUntilExit()
try? FileManager.default.removeItem(at: tmpDir)
guard proc.terminationStatus == 0 else {
    fputs("iconutil failed with status \(proc.terminationStatus)\n", stderr)
    exit(1)
}
print("Generated icon:", outputICNS.path)

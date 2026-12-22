// SPDX-License-Identifier: GPL-3.0-or-later
// Draws Resources/AppIcon.icns and Resources/AppIcon.png: circular torn-cotton peephole with curled sleeping Roly.
// Run from the project folder: swift scripts/make-icon.swift
import AppKit
import ImageIO

func hex(_ value: UInt32, alpha: CGFloat = 1) -> NSColor {
    NSColor(
        srgbRed: CGFloat((value >> 16) & 0xFF) / 255,
        green: CGFloat((value >> 8) & 0xFF) / 255,
        blue: CGFloat(value & 0xFF) / 255,
        alpha: alpha
    )
}

let artURL = URL(fileURLWithPath: "Sources/RolyArt/Cotton/cotton-app-icon.jpg")
guard let source = CGImageSourceCreateWithURL(artURL as CFURL, nil),
      let artwork = CGImageSourceCreateImageAtIndex(source, 0, nil)
else {
    fputs("Missing icon artwork at \(artURL.path)\n", stderr)
    exit(1)
}

func draw(_ pixels: Int) -> Data {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let context = NSGraphicsContext.current!.cgContext
    context.scaleBy(x: Double(pixels) / 1024, y: Double(pixels) / 1024)

    let tileRect = NSRect(x: 100, y: 100, width: 824, height: 824)
    let tile = NSBezierPath(roundedRect: tileRect, xRadius: 186, yRadius: 186)

    // Soft macOS Dock shadow under the cotton squircle tile.
    context.saveGState()
    context.setShadow(
        offset: CGSize(width: 0, height: -14), blur: 28,
        color: NSColor.black.withAlphaComponent(0.24).cgColor
    )
    hex(0xEFEADE).setFill()
    tile.fill()
    context.restoreGState()

    context.saveGState()
    tile.addClip()
    context.interpolationQuality = .high
    // Slight 2% bleed inset ensures the cropped studio artwork fills 100% of the continuous squircle cleanly.
    context.draw(artwork, in: tileRect.insetBy(dx: -12, dy: -12))
    context.restoreGState()

    // Subtle outer hairline so the warm cotton tile reads crisply on both light and dark surfaces.
    let border = NSBezierPath(roundedRect: tileRect.insetBy(dx: 2, dy: 2), xRadius: 184, yRadius: 184)
    border.lineWidth = 4
    hex(0x2A1E1A, alpha: 0.14).setStroke()
    border.stroke()

    return rep.representation(using: .png, properties: [:])!
}

let set = URL(fileURLWithPath: ".build/AppIcon.iconset")
try? FileManager.default.removeItem(at: set)
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: set) }
for size in [16, 32, 128, 256, 512] {
    try draw(size).write(to: set.appending(path: "icon_\(size)x\(size).png"))
    try draw(size * 2).write(to: set.appending(path: "icon_\(size)x\(size)@2x.png"))
}
try FileManager.default.createDirectory(atPath: "Resources", withIntermediateDirectories: true)
try draw(512).write(to: URL(fileURLWithPath: "Resources/AppIcon.png"))

let tool = Process()
tool.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
tool.arguments = ["-c", "icns", set.path, "-o", "Resources/AppIcon.icns"]
try tool.run()
tool.waitUntilExit()
guard tool.terminationStatus == 0 else { exit(tool.terminationStatus) }

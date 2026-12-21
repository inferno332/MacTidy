// SPDX-License-Identifier: GPL-3.0-or-later
// Draws Resources/AppIcon.icns and Resources/AppIcon.png: curled Roly on warm archival paper.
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

let spriteURL = URL(fileURLWithPath: "Sources/RolyArt/Pixel/roly-resting.png")
guard let source = CGImageSourceCreateWithURL(spriteURL as CFURL, nil),
      let sprite = CGImageSourceCreateImageAtIndex(source, 0, nil)
else {
    fputs("Missing sprite at \(spriteURL.path)\n", stderr)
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

    // Soft macOS dock shadow under the tile.
    context.saveGState()
    context.setShadow(
        offset: CGSize(width: 0, height: -14), blur: 28,
        color: NSColor.black.withAlphaComponent(0.24).cgColor
    )
    hex(0xEDE6D8).setFill()
    tile.fill()
    context.restoreGState()

    context.saveGState()
    tile.addClip()

    // Warm archival newsprint paper surface.
    NSGradient(colors: [hex(0xF5EFE2), hex(0xE7DFCE)])!.draw(in: tileRect, angle: -90)

    // Quiet Field-Notes pixel dot grid (omitted at tiny sizes so 16–32 px icons stay crisp).
    if pixels >= 64 {
        hex(0xCFC6B4, alpha: 0.72).setFill()
        for gx in stride(from: 144, through: 880, by: 48) {
            for gy in stride(from: 144, through: 880, by: 48) {
                NSBezierPath(rect: NSRect(x: gx - 3, y: gy - 3, width: 6, height: 6)).fill()
            }
        }
        let inset = NSBezierPath(roundedRect: tileRect.insetBy(dx: 28, dy: 28), xRadius: 162, yRadius: 162)
        inset.lineWidth = 4
        hex(0x2A1E1A, alpha: 0.13).setStroke()
        inset.stroke()
    }

    // Curled Roly pixel sprite centered at integer 8x scale (592×600 in 1024 space).
    context.interpolationQuality = pixels >= 128 ? .none : .high
    let spriteScale: CGFloat = 8
    let width = CGFloat(sprite.width) * spriteScale
    let height = CGFloat(sprite.height) * spriteScale
    context.draw(sprite, in: CGRect(x: 512 - width / 2, y: 506 - height / 2, width: width, height: height))

    context.restoreGState()

    // Subtle outer hairline so the cream tile reads cleanly on both light and dark surfaces.
    let border = NSBezierPath(roundedRect: tileRect.insetBy(dx: 2, dy: 2), xRadius: 184, yRadius: 184)
    border.lineWidth = 4
    hex(0x2A1E1A, alpha: 0.16).setStroke()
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

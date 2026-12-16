// SPDX-License-Identifier: GPL-3.0-or-later
// Draws Resources/AppIcon.icns: the three overview rings around a sparkle.
// Run from the project folder: swift scripts/make-icon.swift
import AppKit

func draw(_ pixels: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let context = NSGraphicsContext.current!.cgContext
    context.scaleBy(x: Double(pixels) / 1024, y: Double(pixels) / 1024)
    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
    NSGradient(colors: [NSColor(red: 0.16, green: 0.24, blue: 0.42, alpha: 1), NSColor(red: 0.06, green: 0.10, blue: 0.20, alpha: 1)])!
        .draw(in: tile, angle: -90)
    let rings: [(radius: CGFloat, share: CGFloat, color: NSColor)] = [
        (300, 0.72, NSColor(red: 0.25, green: 0.56, blue: 1, alpha: 1)), (226, 0.86, NSColor(red: 1, green: 0.62, blue: 0.26, alpha: 1)),
        (152, 0.60, NSColor(red: 0.35, green: 0.85, blue: 0.90, alpha: 1)),
    ]
    let center = NSPoint(x: 512, y: 512)
    for ring in rings {
        for (share, alpha) in [(1.0, 0.18), (ring.share, 1.0)] {
            let arc = NSBezierPath()
            arc.appendArc(withCenter: center, radius: ring.radius, startAngle: 90, endAngle: 90 - 359.9 * share, clockwise: true)
            arc.lineWidth = 50
            arc.lineCapStyle = .round
            ring.color.withAlphaComponent(alpha).setStroke()
            arc.stroke()
        }
    }
    let star = NSBezierPath()
    star.move(to: NSPoint(x: 512, y: 602))
    for (x, y) in [(602.0, 512.0), (512, 422), (422, 512), (512, 602)] {
        star.curve(to: NSPoint(x: x, y: y), controlPoint1: center, controlPoint2: center)
    }
    NSColor.white.setFill()
    star.fill()
    return rep.representation(using: .png, properties: [:])!
}

let set = FileManager.default.temporaryDirectory.appending(path: "AppIcon.iconset")
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    try draw(size).write(to: set.appending(path: "icon_\(size)x\(size).png"))
    try draw(size * 2).write(to: set.appending(path: "icon_\(size)x\(size)@2x.png"))
}
try FileManager.default.createDirectory(atPath: "Resources", withIntermediateDirectories: true)
let tool = Process()
tool.executableURL = URL(filePath: "/usr/bin/iconutil")
tool.arguments = ["-c", "icns", set.path, "-o", "Resources/AppIcon.icns"]
try tool.run()
tool.waitUntilExit()

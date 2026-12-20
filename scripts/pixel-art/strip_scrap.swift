// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import CoreGraphics
import Foundation

// Strips the light archival cream paper scrap (#F7F1E4, #EDE6D8, #CFC6B4) and Bayer drop shadow
// from each spot-*.png to produce clean floating 16-bit sidebar icons (icon-*.png).
struct Px: Equatable { let r: UInt8; let g: UInt8; let b: UInt8; let a: UInt8 }

func load(_ path: String) -> (w: Int, h: Int, data: [UInt8]) {
    let ns = NSImage(contentsOfFile: path)!
    let cg = ns.cgImage(forProposedRect: nil, context: nil, hints: nil)!
    let w = cg.width, h = cg.height
    var data = [UInt8](repeating: 0, count: w * h * 4)
    let ctx = CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                        space: CGColorSpaceCreateDeviceRGB(),
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)!
    ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
    return (w, h, data)
}

func save(w: Int, h: Int, data: inout [UInt8], to path: String) {
    let ctx = CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                        space: CGColorSpaceCreateDeviceRGB(),
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)!
    let cg = ctx.makeImage()!
    let rep = NSBitmapImageRep(cgImage: cg)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

// Colors that belong to the torn scrap / Bayer scrap shadow (only stripped when reachable from outside!).
func isScrapOrShadow(_ px: Px) -> Bool {
    if px.a == 0 { return true }
    let r = Int(px.r), g = Int(px.g), b = Int(px.b)
    // Cream-light #F7F1E4, cream #EDE6D8, paper-shadow #CFC6B4, grey-light #B4B6B8, grey-dark #7D8087
    let scrapHexes: [(Int, Int, Int)] = [
        (0xF7, 0xF1, 0xE4),
        (0xED, 0xE6, 0xD8),
        (0xCF, 0xC6, 0xB4),
        (0xB4, 0xB6, 0xB8),
        (0x7D, 0x80, 0x87),
    ]
    for (sr, sg, sb) in scrapHexes {
        if abs(r - sr) <= 6 && abs(g - sg) <= 6 && abs(b - sb) <= 6 { return true }
    }
    return false
}

let dir = "Sources/TidyArt/Pixel"
let names = ["dustBall", "box", "drawer", "ledger", "windUpKey", "alarmClock", "parcel", "oilCan", "toolbox"]

for name in names {
    let (w, h, data) = load("\(dir)/spot-\(name).png")
    var grid = [Px](repeating: Px(r: 0, g: 0, b: 0, a: 0), count: w * h)
    for i in 0..<(w * h) {
        grid[i] = Px(r: data[i * 4], g: data[i * 4 + 1], b: data[i * 4 + 2], a: data[i * 4 + 3])
    }

    // For box & drawer, the cream tape/papers touch the cream scrap, so stop flood-fill early:
    // keep any cream pixel that has a dark outline pixel within 1px on opposite sides or is inside the box tape.
    let preserveInnerCream = (name == "box" || name == "drawer")
    // For windUpKey, alarmClock, oilCan: also punch out enclosed cream loops (handle / key bows).
    let punchLoops = (name == "windUpKey" || name == "alarmClock" || name == "oilCan")
    let stopAtGrey = (name == "dustBall" || name == "drawer" || name == "toolbox")

    func isPureCream(_ px: Px) -> Bool {
        let r = Int(px.r), g = Int(px.g), b = Int(px.b)
        return (abs(r - 0xF7) <= 6 && abs(g - 0xF1) <= 6 && abs(b - 0xE4) <= 6) ||
               (abs(r - 0xED) <= 6 && abs(g - 0xE6) <= 6 && abs(b - 0xD8) <= 6)
    }

    func isPaperBorderColor(_ px: Px) -> Bool {
        if px.a == 0 { return true }
        let r = Int(px.r), g = Int(px.g), b = Int(px.b)
        for (sr, sg, sb) in [(0xF7, 0xF1, 0xE4), (0xED, 0xE6, 0xD8), (0xCF, 0xC6, 0xB4)] {
            if abs(r - sr) <= 6 && abs(g - sg) <= 6 && abs(b - sb) <= 6 { return true }
        }
        return false
    }

    func shouldStrip(_ px: Px) -> Bool {
        if px.a == 0 { return true }
        if stopAtGrey || preserveInnerCream { return isPaperBorderColor(px) }
        return isScrapOrShadow(px)
    }

    // For box & drawer: precompute which pixels are strictly "ink/wood/steel/tile" barrier
    func isBarrier(_ px: Px) -> Bool {
        if px.a == 0 { return false }
        return !isPaperBorderColor(px)
    }

    var visited = [Bool](repeating: false, count: w * h)
    var q: [(Int, Int)] = []
    func push(_ x: Int, _ y: Int) {
        let idx = y * w + x
        if visited[idx] { return }
        let px = grid[idx]
        let isOuterMargin = (x < 10 || x >= w - 10 || y < 10 || y >= h - 10)
        // If preserveInnerCream, do not flood through a 1-px gap flanked by object pixels (keeps tape/papers intact!)
        if preserveInnerCream && !isOuterMargin && isPureCream(px) {
            let lBar = x > 1 && (isBarrier(grid[y * w + (x - 1)]) || isBarrier(grid[y * w + (x - 2)]))
            let rBar = x + 2 < w && (isBarrier(grid[y * w + (x + 1)]) || isBarrier(grid[y * w + (x + 2)]))
            let tBar = y > 1 && (isBarrier(grid[(y - 1) * w + x]) || isBarrier(grid[(y - 2) * w + x]))
            let bBar = y + 2 < h && (isBarrier(grid[(y + 1) * w + x]) || isBarrier(grid[(y + 2) * w + x]))
            if (lBar && rBar) || (tBar && bBar) { return }
        }
        if shouldStrip(px) || ((stopAtGrey || preserveInnerCream) && isOuterMargin && isScrapOrShadow(px)) {
            visited[idx] = true
            q.append((x, y))
        }
    }
    for x in 0..<w { push(x, 0); push(x, h - 1) }
    for y in 0..<h { push(0, y); push(w - 1, y) }

    var head = 0
    while head < q.count {
        let (x, y) = q[head]; head += 1
        grid[y * w + x] = Px(r: 0, g: 0, b: 0, a: 0)
        if x > 0 { push(x - 1, y) }
        if x + 1 < w { push(x + 1, y) }
        if y > 0 { push(x, y - 1) }
        if y + 1 < h { push(x, y + 1) }
    }

    // Punch out enclosed cream/paper-shadow loops for windUpKey bows, oilCan handle, alarmClock top handle.
    if punchLoops {
        var lseen = [Bool](repeating: false, count: w * h)
        for y in 0..<h {
            for x in 0..<w {
                let i = y * w + x
                if lseen[i] || !isPaperBorderColor(grid[i]) || grid[i].a == 0 { continue }
                var comp: [(Int, Int)] = []
                var cq: [(Int, Int)] = [(x, y)]
                lseen[i] = true
                var ch = 0
                while ch < cq.count {
                    let (cx, cy) = cq[ch]; ch += 1
                    comp.append((cx, cy))
                    for (dx, dy) in [(-1, 0), (1, 0), (0, -1), (0, 1)] {
                        let nx = cx + dx, ny = cy + dy
                        if nx >= 0 && nx < w && ny >= 0 && ny < h {
                            let ni = ny * w + nx
                            if !lseen[ni] && grid[ni].a > 0 && isPaperBorderColor(grid[ni]) {
                                lseen[ni] = true
                                cq.append((nx, ny))
                            }
                        }
                    }
                }
                // Keep clock face (big component > 200px); punch out small handle/bow holes (<= 200px)
                if comp.count <= 200 {
                    for (lx, ly) in comp {
                        grid[ly * w + lx] = Px(r: 0, g: 0, b: 0, a: 0)
                    }
                }
            }
        }
    }

    // Remove isolated tiny 1-2px shadow dust left floating on the outer edge (keep main object component).
    var seen = [Bool](repeating: false, count: w * h)
    var bestComp: [(Int, Int)] = []
    for y in 0..<h {
        for x in 0..<w {
            let i = y * w + x
            if grid[i].a == 0 || seen[i] { continue }
            var comp: [(Int, Int)] = []
            var cq: [(Int, Int)] = [(x, y)]
            seen[i] = true
            var ch = 0
            while ch < cq.count {
                let (cx, cy) = cq[ch]; ch += 1
                comp.append((cx, cy))
                for (dx, dy) in [(-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, -1), (-1, 1), (1, 1)] {
                    let nx = cx + dx, ny = cy + dy
                    if nx >= 0 && nx < w && ny >= 0 && ny < h {
                        let ni = ny * w + nx
                        if !seen[ni] && grid[ni].a > 0 {
                            seen[ni] = true
                            cq.append((nx, ny))
                        }
                    }
                }
            }
            if comp.count > bestComp.count { bestComp = comp }
        }
    }

    var kept = [Px](repeating: Px(r: 0, g: 0, b: 0, a: 0), count: w * h)
    var minX = w, minY = h, maxX = 0, maxY = 0
    for (x, y) in bestComp {
        kept[y * w + x] = grid[y * w + x]
        if x < minX { minX = x }
        if y < minY { minY = y }
        if x > maxX { maxX = x }
        if y > maxY { maxY = y }
    }

    // Crop tight with 1px transparent padding + subtle 1px dark slate outline (#59627E) for dark-sidebar readability
    let cw = (maxX - minX + 1) + 2
    let ch = (maxY - minY + 1) + 2
    var out = [Px](repeating: Px(r: 0, g: 0, b: 0, a: 0), count: cw * ch)
    for y in minY...maxY {
        for x in minX...maxX {
            out[(y - minY + 1) * cw + (x - minX + 1)] = kept[y * w + x]
        }
    }

    var bytes = [UInt8](repeating: 0, count: cw * ch * 4)
    for i in 0..<(cw * ch) {
        bytes[i * 4] = out[i].r
        bytes[i * 4 + 1] = out[i].g
        bytes[i * 4 + 2] = out[i].b
        bytes[i * 4 + 3] = out[i].a
    }
    save(w: cw, h: ch, data: &bytes, to: "\(dir)/icon-\(name).png")
    print("ICON icon-\(name).png | \(cw)x\(ch)")
}

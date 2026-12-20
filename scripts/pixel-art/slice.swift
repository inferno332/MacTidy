// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import CoreGraphics
import Foundation

struct Px: Equatable, Hashable {
    let r: UInt8
    let g: UInt8
    let b: UInt8
    let a: UInt8
    static let clear = Px(r: 0, g: 0, b: 0, a: 0)
    static let bg = Px(r: 0xED, g: 0xE6, b: 0xD8, a: 255)
    static let ink = Px(r: 0x2A, g: 0x1E, b: 0x1A, a: 255)
}

func loadRGBA(_ path: String) -> (w: Int, h: Int, data: [UInt8]) {
    guard let ns = NSImage(contentsOfFile: path),
          let cg = ns.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
        fputs("Error: cannot load \(path)\n", stderr)
        exit(1)
    }
    let w = cg.width, h = cg.height
    var data = [UInt8](repeating: 0, count: w * h * 4)
    let cs = CGColorSpaceCreateDeviceRGB()
    let ctx = CGContext(
        data: &data, width: w, height: h,
        bitsPerComponent: 8, bytesPerRow: w * 4, space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
    )!
    ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
    return (w, h, data)
}

func savePNG(w: Int, h: Int, data: inout [UInt8], to path: String) {
    let cs = CGColorSpaceCreateDeviceRGB()
    let ctx = CGContext(
        data: &data, width: w, height: h,
        bitsPerComponent: 8, bytesPerRow: w * 4, space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
    )!
    guard let cg = ctx.makeImage() else {
        fputs("Error: makeImage failed for \(path)\n", stderr); exit(1)
    }
    let rep = NSBitmapImageRep(cgImage: cg)
    guard let png = rep.representation(using: .png, properties: [:]) else {
        fputs("Error: PNG encode failed for \(path)\n", stderr); exit(1)
    }
    let url = URL(fileURLWithPath: path)
    try! FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try! png.write(to: url)
}

func parseHex(_ s: String) -> Px {
    let clean = s.hasPrefix("#") ? String(s.dropFirst()) : s
    guard let val = UInt32(clean, radix: 16) else {
        fputs("Error: invalid hex \(s)\n", stderr); exit(1)
    }
    return Px(r: UInt8((val >> 16) & 0xFF), g: UInt8((val >> 8) & 0xFF), b: UInt8(val & 0xFF), a: 255)
}

func runMeasureTear(_ paths: [String]) {
    for path in paths {
        let (w, h, data) = loadRGBA(path)
        var rs: [Int] = [], gs: [Int] = [], bs: [Int] = []
        let sx = min(10, w), sy = min(10, h)
        for y in 0..<sy {
            for x in 0..<sx {
                let p = (y * w + x) * 4
                rs.append(Int(data[p]))
                gs.append(Int(data[p + 1]))
                bs.append(Int(data[p + 2]))
            }
        }
        rs.sort(); gs.sort(); bs.sort()
        let pr = rs[rs.count / 2], pg = gs[gs.count / 2], pb = bs[bs.count / 2]

        let yStart = Int(Double(h) * 0.42)
        let yEnd = Int(Double(h) * 0.93)
        var minX = w
        for y in yStart..<yEnd {
            for x in 0..<w {
                let p = (y * w + x) * 4
                if abs(Int(data[p]) - pr) > 24 || abs(Int(data[p + 1]) - pg) > 24 || abs(Int(data[p + 2]) - pb) > 24 {
                    if x < minX { minX = x }
                    break
                }
            }
        }
        let tearX = Double(minX) / Double(w)
        let hex = String(format: "#%02X%02X%02X", pr, pg, pb)
        let name = URL(fileURLWithPath: path).lastPathComponent
        print(String(format: "TEAR %@ | size=%dx%d | paper=%@ | minX=%d | tearX=%.4f", name, w, h, hex, minX, tearX))
    }
}

func findSegments(_ hasContent: [Bool], minGap: Int) -> [(Int, Int)] {
    var raw: [(Int, Int)] = []
    var i = 0
    while i < hasContent.count {
        if hasContent[i] {
            let start = i
            var end = i
            var gap = 0
            while i < hasContent.count {
                if hasContent[i] {
                    end = i
                    gap = 0
                } else {
                    gap += 1
                    if gap >= minGap { break }
                }
                i += 1
            }
            raw.append((start, end))
        } else {
            i += 1
        }
    }
    return raw
}

func mergeToCount(_ segments: [(Int, Int)], target: Int) -> [(Int, Int)] {
    var segs = segments
    while segs.count > target && segs.count >= 2 {
        var bestIdx = 0
        var bestGap = Int.max
        for i in 0..<(segs.count - 1) {
            let g = segs[i + 1].0 - segs[i].1
            if g < bestGap {
                bestGap = g
                bestIdx = i
            }
        }
        segs[bestIdx] = (segs[bestIdx].0, segs[bestIdx + 1].1)
        segs.remove(at: bestIdx + 1)
    }
    return segs
}

let args = CommandLine.arguments
if args.count >= 3 && args[1] == "measure-tear" {
    runMeasureTear(Array(args.dropFirst(2)))
    exit(0)
}

// Parse slice arguments: slice <native.png> <outDir> <rowsSpec> <names> [--despeckle] [--dark-outline HEX]
guard args.count >= 5 else {
    fputs("Usage:\n  swift slice.swift <native.png> <outDir> <rowsSpec> <name1,name2,...> [--despeckle] [--dark-outline HEX]\n  swift slice.swift measure-tear <office1.png> [...]\n", stderr)
    exit(1)
}

var pos: [String] = []
var doDespeckle = false
var darkOutlineColor: Px? = nil
var ai = 1
while ai < args.count {
    let a = args[ai]
    if a == "--despeckle" {
        doDespeckle = true
        ai += 1
    } else if a == "--dark-outline" {
        guard ai + 1 < args.count else { fputs("Missing hex after --dark-outline\n", stderr); exit(1) }
        darkOutlineColor = parseHex(args[ai + 1])
        ai += 2
    } else {
        pos.append(a)
        ai += 1
    }
}

guard pos.count >= 4 else {
    fputs("Error: need <native.png> <outDir> <rowsSpec> <names>\n", stderr); exit(1)
}

let inputPath = pos[0]
let outDir = pos[1]
let rowsSpec = pos[2].split(separator: ",").compactMap { Int($0) }
let names = pos[3].split(separator: ",").map { String($0) }

let expectedTotal = rowsSpec.reduce(0, +)
guard expectedTotal == names.count else {
    fputs("Error: rowsSpec sums to \(expectedTotal) but got \(names.count) names\n", stderr); exit(1)
}

let (w, h, data) = loadRGBA(inputPath)

func pixelAt(_ x: Int, _ y: Int) -> Px {
    let p = (y * w + x) * 4
    return Px(r: data[p], g: data[p + 1], b: data[p + 2], a: data[p + 3])
}

// 1. Horizontal projection -> row bands (gap >= 3 empty rows)
var rowHas = [Bool](repeating: false, count: h)
for y in 0..<h {
    for x in 0..<w {
        if pixelAt(x, y) != Px.bg { rowHas[y] = true; break }
    }
}
let rowBands = mergeToCount(findSegments(rowHas, minGap: 3), target: rowsSpec.count)
guard rowBands.count == rowsSpec.count else {
    fputs("Error: found \(rowBands.count) row bands, expected \(rowsSpec.count)\n", stderr); exit(1)
}

var nameIdx = 0
for (rIdx, band) in rowBands.enumerated() {
    let expectedCols = rowsSpec[rIdx]
    var colHas = [Bool](repeating: false, count: w)
    for x in 0..<w {
        for y in band.0...band.1 {
            if pixelAt(x, y) != Px.bg { colHas[x] = true; break }
        }
    }
    let colSegs = mergeToCount(findSegments(colHas, minGap: 4), target: expectedCols)
    guard colSegs.count == expectedCols else {
        fputs("Error: row \(rIdx) found \(colSegs.count) col segments, expected \(expectedCols)\n", stderr); exit(1)
    }

    for seg in colSegs {
        let name = names[nameIdx]; nameIdx += 1
        // Tighten bbox within (seg.0...seg.1, band.0...band.1)
        var minX = seg.1, maxX = seg.0, minY = band.1, maxY = band.0
        for y in band.0...band.1 {
            for x in seg.0...seg.1 {
                if pixelAt(x, y) != Px.bg {
                    if x < minX { minX = x }
                    if x > maxX { maxX = x }
                    if y < minY { minY = y }
                    if y > maxY { maxY = y }
                }
            }
        }
        // 1 px transparent padding around bbox; keep ALL pixels first, then flood-fill outer #EDE6D8 bg
        let cw = (maxX - minX + 1) + 2
        let ch = (maxY - minY + 1) + 2
        var grid = [Px](repeating: .clear, count: cw * ch)
        for y in minY...maxY {
            for x in minX...maxX {
                grid[(y - minY + 1) * cw + (x - minX + 1)] = pixelAt(x, y)
            }
        }

        // Flood-fill #EDE6D8 (and border .clear) from all outer edges so interior cream face/belly/eyes stay OPAQUE!
        var visited = [Bool](repeating: false, count: cw * ch)
        var queue: [(Int, Int)] = []
        queue.reserveCapacity(cw * 2 + ch * 2)
        func enqueueIfBG(_ x: Int, _ y: Int) {
            let idx = y * cw + x
            if visited[idx] { return }
            let px = grid[idx]
            if px == .clear || px == .bg {
                visited[idx] = true
                queue.append((x, y))
            }
        }
        for x in 0..<cw { enqueueIfBG(x, 0); enqueueIfBG(x, ch - 1) }
        for y in 0..<ch { enqueueIfBG(0, y); enqueueIfBG(cw - 1, y) }

        var head = 0
        while head < queue.count {
            let (qx, qy) = queue[head]; head += 1
            grid[qy * cw + qx] = .clear
            if qx > 0 { enqueueIfBG(qx - 1, qy) }
            if qx + 1 < cw { enqueueIfBG(qx + 1, qy) }
            if qy > 0 { enqueueIfBG(qx, qy - 1) }
            if qy + 1 < ch { enqueueIfBG(qx, qy + 1) }
        }

        // Optional 1-pass despeckle (never changes ink #2A1E1A, only opaque non-ink pixels)
        if doDespeckle {
            let src = grid
            for y in 0..<ch {
                for x in 0..<cw {
                    let idx = y * cw + x
                    let cur = src[idx]
                    if cur.a == 0 || cur == Px.ink { continue }
                    var counts: [Px: Int] = [:]
                    let dirs = [(-1, 0), (1, 0), (0, -1), (0, 1)]
                    for (dx, dy) in dirs {
                        let nx = x + dx, ny = y + dy
                        if nx >= 0 && nx < cw && ny >= 0 && ny < ch {
                            let np = src[ny * cw + nx]
                            if np.a > 0 { counts[np] = (counts[np] ?? 0) + 1 }
                        }
                    }
                    if let (best, cnt) = counts.max(by: { $0.value < $1.value }), cnt >= 3, best != cur {
                        grid[idx] = best
                    }
                }
            }
        }

        var outBytes = [UInt8](repeating: 0, count: cw * ch * 4)
        for i in 0..<(cw * ch) {
            outBytes[i * 4] = grid[i].r
            outBytes[i * 4 + 1] = grid[i].g
            outBytes[i * 4 + 2] = grid[i].b
            outBytes[i * 4 + 3] = grid[i].a
        }
        let outPath = "\(outDir)/\(name).png"
        savePNG(w: cw, h: ch, data: &outBytes, to: outPath)
        print("SLICE \(name).png | \(cw)x\(ch)")

        // Optional dark outline variant
        if let ol = darkOutlineColor {
            var dGrid = grid
            for y in 0..<ch {
                for x in 0..<cw {
                    let idx = y * cw + x
                    if grid[idx].a != 0 { continue }
                    let touches =
                        (x > 0 && grid[idx - 1].a > 0) ||
                        (x + 1 < cw && grid[idx + 1].a > 0) ||
                        (y > 0 && grid[idx - cw].a > 0) ||
                        (y + 1 < ch && grid[idx + cw].a > 0)
                    if touches { dGrid[idx] = ol }
                }
            }
            var dBytes = [UInt8](repeating: 0, count: cw * ch * 4)
            for i in 0..<(cw * ch) {
                dBytes[i * 4] = dGrid[i].r
                dBytes[i * 4 + 1] = dGrid[i].g
                dBytes[i * 4 + 2] = dGrid[i].b
                dBytes[i * 4 + 3] = dGrid[i].a
            }
            let dPath = "\(outDir)/\(name)-dark.png"
            savePNG(w: cw, h: ch, data: &dBytes, to: dPath)
            print("SLICE \(name)-dark.png | \(cw)x\(ch)")
        }
    }
}

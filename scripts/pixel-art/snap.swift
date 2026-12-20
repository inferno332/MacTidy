// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import CoreGraphics
import Foundation

struct RGB {
    let r: Int
    let g: Int
    let b: Int
    let name: String

    init(_ hex: UInt32, _ name: String) {
        self.r = Int((hex >> 16) & 0xFF)
        self.g = Int((hex >> 8) & 0xFF)
        self.b = Int(hex & 0xFF)
        self.name = name
    }
}

// Locked MacTidy Direction 2.6 Palette (21 base colors)
let lockedPalette: [RGB] = [
    RGB(0x2A1E1A, "ink"),          // 0
    RGB(0xEDE6D8, "cream"),        // 1 (background)
    RGB(0xF7F1E4, "cream-light"),  // 2
    RGB(0xCFC6B4, "paper-shadow"), // 3
    RGB(0x2E447E, "cobalt-deep"),  // 4
    RGB(0x3F5DA8, "cobalt-dark"),  // 5
    RGB(0x6F8DCC, "cobalt-mid"),   // 6
    RGB(0xA9BCE4, "cobalt-light"), // 7
    RGB(0xD0654E, "nose"),         // 8
    RGB(0xD8A43E, "mustard"),      // 9
    RGB(0xA9503A, "rust"),         // 10
    RGB(0x26304F, "navy-feet"),    // 11
    RGB(0x7C4A2A, "wood-dark"),    // 12
    RGB(0xA86A3C, "wood-mid"),     // 13
    RGB(0xC99260, "wood-light"),   // 14
    RGB(0x7D8087, "grey-dark"),    // 15
    RGB(0xB4B6B8, "grey-light"),   // 16
    RGB(0x5E6670, "steel"),        // 17
    RGB(0x94C4AE, "mint"),         // 18
    RGB(0xC9A24A, "brass"),        // 19
    RGB(0x5F7F5A, "green-ledger"), // 20
]

let INK_IDX = 0
let BG_IDX = 1
let NAVY_IDX = 11

func nearestColorIndex(r: Int, g: Int, b: Int) -> Int {
    var bestIdx = 0
    var bestDist = Int.max
    for i in 0..<lockedPalette.count {
        let c = lockedPalette[i]
        let dr = r - c.r
        let dg = g - c.g
        let db = b - c.b
        let d = 2 * dr * dr + 4 * dg * dg + 3 * db * db
        if d < bestDist {
            bestDist = d
            bestIdx = i
        }
    }
    return bestIdx
}

@inline(__always) func quant8(_ v: UInt8) -> UInt8 {
    let q = (Int(v) & ~7) + 4
    return UInt8(min(255, q))
}

@inline(__always) func luma(_ key: UInt32) -> Int {
    let r = Int((key >> 16) & 0xFF)
    let g = Int((key >> 8) & 0xFF)
    let b = Int(key & 0xFF)
    return (299 * r + 587 * g + 114 * b) / 1000
}

func savePNG(_ image: CGImage, to path: String) {
    let rep = NSBitmapImageRep(cgImage: image)
    guard let data = rep.representation(using: .png, properties: [:]) else {
        fputs("Error: could not encode PNG for \(path)\n", stderr)
        exit(1)
    }
    do {
        let url = URL(fileURLWithPath: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
    } catch {
        fputs("Error: failed writing \(path): \(error)\n", stderr)
        exit(1)
    }
}

let args = CommandLine.arguments
let useOutline = args.contains("--outline")
let freeMode = args.contains("--free")
let positional = args.filter { $0 != "--outline" && $0 != "--free" }

guard positional.count >= 4,
      let factor = Int(positional[3]), factor >= 1 else {
    fputs("Usage: swift snap.swift <input> <output.png> <N> [native_out.png] [--outline] [--free]\n", stderr)
    exit(1)
}

let inputPath = positional[1]
let outputPath = positional[2]
let nativePath: String? = positional.count >= 5 ? positional[4] : nil

guard let nsImage = NSImage(contentsOfFile: inputPath),
      let cgImage = nsImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    fputs("Error: could not load image at \(inputPath)\n", stderr)
    exit(1)
}

let srcW = cgImage.width
let srcH = cgImage.height
let colorSpace = CGColorSpaceCreateDeviceRGB()
let srcBytesPerRow = srcW * 4
var srcData = [UInt8](repeating: 0, count: srcH * srcBytesPerRow)

guard let srcCtx = CGContext(
    data: &srcData,
    width: srcW,
    height: srcH,
    bitsPerComponent: 8,
    bytesPerRow: srcBytesPerRow,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
) else {
    fputs("Error: could not create source CGContext\n", stderr)
    exit(1)
}
srcCtx.draw(cgImage, in: CGRect(x: 0, y: 0, width: srcW, height: srcH))

let blockArea = factor * factor
let inkThreshold = (blockArea * 25 + 99) / 100

var gridW = 0
var gridH = 0
var bestOX = 0
var bestOY = 0
var bestDisagree = Int.max
var nativeData: [UInt8] = []
var uniqueCount = 0

if freeMode {
    // Free-color mode for full scenes: step-8 quantization, phase search, mode vote, luma<60 ink priority
    var qSrc = [UInt32](repeating: 0, count: srcW * srcH)
    for y in 0..<srcH {
        let rowBase = y * srcBytesPerRow
        let idxBase = y * srcW
        for x in 0..<srcW {
            let p = rowBase + x * 4
            let r = quant8(srcData[p])
            let g = quant8(srcData[p + 1])
            let b = quant8(srcData[p + 2])
            qSrc[idxBase + x] = (UInt32(r) << 16) | (UInt32(g) << 8) | UInt32(b)
        }
    }

    // Search center 600x400 window for speed when image is larger
    let winW = min(srcW, 600)
    let winH = min(srcH, 400)
    let rx0 = (srcW - winW) / 2
    let ry0 = (srcH - winH) / 2

    var blockCounts: [UInt32: Int] = [:]
    blockCounts.reserveCapacity(blockArea)

    for oy in 0..<factor {
        let gh = (winH - oy) / factor
        for ox in 0..<factor {
            let gw = (winW - ox) / factor
            var disagree = 0
            for gy in 0..<gh {
                let y0 = ry0 + oy + gy * factor
                for gx in 0..<gw {
                    let x0 = rx0 + ox + gx * factor
                    blockCounts.removeAll(keepingCapacity: true)
                    var maxCount = 0
                    for dy in 0..<factor {
                        let row = (y0 + dy) * srcW + x0
                        for dx in 0..<factor {
                            let k = qSrc[row + dx]
                            let nv = (blockCounts[k] ?? 0) + 1
                            blockCounts[k] = nv
                            if nv > maxCount { maxCount = nv }
                        }
                    }
                    disagree += (blockArea - maxCount)
                }
            }
            if disagree < bestDisagree {
                bestDisagree = disagree
                bestOX = ox
                bestOY = oy
            }
        }
    }

    gridW = (srcW - bestOX) / factor
    gridH = (srcH - bestOY) / factor
    nativeData = [UInt8](repeating: 255, count: gridW * gridH * 4)
    var used = Set<UInt32>()

    for gy in 0..<gridH {
        let y0 = bestOY + gy * factor
        for gx in 0..<gridW {
            let x0 = bestOX + gx * factor
            blockCounts.removeAll(keepingCapacity: true)
            var darkCount = 0
            var darkestKey: UInt32 = 0xFFFFFF
            var darkestLuma = Int.max
            for dy in 0..<factor {
                let row = (y0 + dy) * srcW + x0
                for dx in 0..<factor {
                    let k = qSrc[row + dx]
                    blockCounts[k] = (blockCounts[k] ?? 0) + 1
                    let lm = luma(k)
                    if lm < 60 { darkCount += 1 }
                    if lm < darkestLuma {
                        darkestLuma = lm
                        darkestKey = k
                    }
                }
            }
            let chosen: UInt32
            if darkCount >= inkThreshold {
                chosen = darkestKey
            } else {
                var bestKey: UInt32 = 0
                var bestCnt = -1
                for (k, c) in blockCounts {
                    if c > bestCnt || (c == bestCnt && k < bestKey) {
                        bestCnt = c
                        bestKey = k
                    }
                }
                chosen = bestKey
            }
            let p = (gy * gridW + gx) * 4
            nativeData[p] = UInt8((chosen >> 16) & 0xFF)
            nativeData[p + 1] = UInt8((chosen >> 8) & 0xFF)
            nativeData[p + 2] = UInt8(chosen & 0xFF)
            nativeData[p + 3] = 255
            used.insert(chosen)
        }
    }
    uniqueCount = used.count
} else {
    // Locked 21-color sprite mode
    var snappedSrc = [UInt8](repeating: 0, count: srcW * srcH)
    for y in 0..<srcH {
        let rowBase = y * srcBytesPerRow
        let idxBase = y * srcW
        for x in 0..<srcW {
            let p = rowBase + x * 4
            if srcData[p + 3] == 0 {
                snappedSrc[idxBase + x] = UInt8(BG_IDX)
            } else {
                snappedSrc[idxBase + x] = UInt8(nearestColorIndex(r: Int(srcData[p]), g: Int(srcData[p + 1]), b: Int(srcData[p + 2])))
            }
        }
    }

    let pCount = lockedPalette.count
    var counts = [Int](repeating: 0, count: pCount)

    for oy in 0..<factor {
        let gh = (srcH - oy) / factor
        for ox in 0..<factor {
            let gw = (srcW - ox) / factor
            var disagree = 0
            for gy in 0..<gh {
                let y0 = oy + gy * factor
                for gx in 0..<gw {
                    let x0 = ox + gx * factor
                    for i in 0..<pCount { counts[i] = 0 }
                    var maxCount = 0
                    for dy in 0..<factor {
                        let row = (y0 + dy) * srcW + x0
                        for dx in 0..<factor {
                            let ci = Int(snappedSrc[row + dx])
                            let nv = counts[ci] + 1
                            counts[ci] = nv
                            if nv > maxCount { maxCount = nv }
                        }
                    }
                    disagree += (blockArea - maxCount)
                }
            }
            if disagree < bestDisagree {
                bestDisagree = disagree
                bestOX = ox
                bestOY = oy
            }
        }
    }

    gridW = (srcW - bestOX) / factor
    gridH = (srcH - bestOY) / factor
    var grid = [UInt8](repeating: UInt8(BG_IDX), count: gridW * gridH)
    let navyThreshold = (blockArea * 30 + 99) / 100

    for gy in 0..<gridH {
        let y0 = bestOY + gy * factor
        for gx in 0..<gridW {
            let x0 = bestOX + gx * factor
            for i in 0..<pCount { counts[i] = 0 }
            for dy in 0..<factor {
                let row = (y0 + dy) * srcW + x0
                for dx in 0..<factor {
                    counts[Int(snappedSrc[row + dx])] += 1
                }
            }
            let chosen: Int
            if counts[INK_IDX] >= inkThreshold {
                chosen = INK_IDX
            } else if counts[NAVY_IDX] >= navyThreshold {
                chosen = NAVY_IDX
            } else {
                var modeIdx = 0
                var modeVal = -1
                for i in 0..<pCount {
                    if counts[i] > modeVal {
                        modeVal = counts[i]
                        modeIdx = i
                    }
                }
                chosen = modeIdx
            }
            grid[gy * gridW + gx] = UInt8(chosen)
        }
    }

    if useOutline {
        let base = grid
        for gy in 0..<gridH {
            for gx in 0..<gridW {
                let idx = gy * gridW + gx
                if Int(base[idx]) == BG_IDX { continue }
                let touchesBG =
                    (gx > 0 && Int(base[idx - 1]) == BG_IDX) ||
                    (gx + 1 < gridW && Int(base[idx + 1]) == BG_IDX) ||
                    (gy > 0 && Int(base[idx - gridW]) == BG_IDX) ||
                    (gy + 1 < gridH && Int(base[idx + gridW]) == BG_IDX)
                if touchesBG { grid[idx] = UInt8(INK_IDX) }
            }
        }
    }

    nativeData = [UInt8](repeating: 255, count: gridW * gridH * 4)
    var used = Set<Int>()
    for i in 0..<(gridW * gridH) {
        let ci = Int(grid[i])
        let c = lockedPalette[ci]
        let p = i * 4
        nativeData[p] = UInt8(c.r)
        nativeData[p + 1] = UInt8(c.g)
        nativeData[p + 2] = UInt8(c.b)
        nativeData[p + 3] = 255
        used.insert(ci)
    }
    uniqueCount = used.count
}

guard let nativeCtx = CGContext(
    data: &nativeData,
    width: gridW,
    height: gridH,
    bitsPerComponent: 8,
    bytesPerRow: gridW * 4,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
), let nativeCG = nativeCtx.makeImage() else {
    fputs("Error: could not create native CGImage\n", stderr)
    exit(1)
}

if let nativePath {
    savePNG(nativeCG, to: nativePath)
}

let outW = gridW * factor
let outH = gridH * factor
guard let outCtx = CGContext(
    data: nil,
    width: outW,
    height: outH,
    bitsPerComponent: 8,
    bytesPerRow: outW * 4,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
) else {
    fputs("Error: could not create output CGContext\n", stderr)
    exit(1)
}
outCtx.interpolationQuality = .none
outCtx.setAllowsAntialiasing(false)
outCtx.draw(nativeCG, in: CGRect(x: 0, y: 0, width: outW, height: outH))

guard let outCG = outCtx.makeImage() else {
    fputs("Error: could not make output CGImage\n", stderr)
    exit(1)
}
savePNG(outCG, to: outputPath)

let modeLabel = freeMode ? "free" : "palette(\(lockedPalette.count))"
print("OK \(URL(fileURLWithPath: outputPath).lastPathComponent) | mode=\(modeLabel) N=\(factor) outline=\(useOutline) | offset=(\(bestOX),\(bestOY)) | grid=\(gridW)x\(gridH) | out=\(outW)x\(outH) | unique_colors=\(uniqueCount)")

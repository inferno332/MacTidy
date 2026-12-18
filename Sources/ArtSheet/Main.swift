// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyArt

/// Renders the illustration library to one PNG for review: `swift run ArtSheet <file.png> [dark]`.
@main
enum ArtSheet {
    @MainActor static func main() {
        let arguments = CommandLine.arguments
        let url = URL(fileURLWithPath: arguments.count > 1 ? arguments[1] : "art-sheet.png")
        let dark = arguments.contains("dark")
        let renderer = ImageRenderer(content: Sheet().environment(\.colorScheme, dark ? .dark : .light))
        renderer.scale = 2
        var made: CGImage?
        renderer.render { size, draw in
            guard let context = CGContext(data: nil, width: Int(size.width * 2), height: Int(size.height * 2), bitsPerComponent: 8, bytesPerRow: 0,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            context.scaleBy(x: 2, y: 2)
            draw(context)
            made = context.makeImage()
        }
        guard let image = made else { print("could not render"); return }
        try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: url)
        print(url.path)
    }
}

private struct Sheet: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            Text(verbatim: "Roly").font(.system(size: 40, weight: .heavy, design: .rounded))
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(250), spacing: 20), count: 4), spacing: 20) {
                ForEach(RolyPose.allCases, id: \.self) { pose in
                    VStack {
                        RolyView(pose, animates: false).frame(height: 180)
                        Text(verbatim: pose.rawValue).font(.system(size: 14, weight: .semibold, design: .monospaced))
                    }
                }
            }
            HStack(spacing: 24) {
                ForEach(RolyPose.allCases, id: \.self) { pose in
                    RolyView(pose, animates: false).frame(width: 64, height: 48)
                }
            }
            Text(verbatim: "Objects").font(.system(size: 40, weight: .heavy, design: .rounded))
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(190), spacing: 20), count: 5), spacing: 20) {
                ForEach(ArtObject.allCases, id: \.self) { object in
                    VStack {
                        ArtObjectView(object).frame(width: 150, height: 150)
                        Text(verbatim: object.rawValue).font(.system(size: 14, weight: .semibold, design: .monospaced))
                    }
                }
            }
        }
        .padding(40)
        .frame(width: 1120)
        .background(scheme == .dark ? Color(red: 0.11, green: 0.105, blue: 0.12) : Color(red: 0.985, green: 0.97, blue: 0.94))
        .foregroundStyle(scheme == .dark ? .white : .black)
    }
}

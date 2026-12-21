// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyArt

/// Renders the illustration library to one PNG for review: `swift run ArtSheet <file.png> [dark] [offices]`.
@main
enum ArtSheet {
    @MainActor static func main() {
        let arguments = CommandLine.arguments
        let url = URL(fileURLWithPath: arguments.count > 1 ? arguments[1] : "art-sheet.png")
        let dark = arguments.contains("dark")
        let renderer = ImageRenderer(
            content: Sheet(onlyOffices: arguments.contains("offices"))
                .environment(\.colorScheme, dark ? .dark : .light)
                .environment(\.dioramaLiveStage, false)
        )
        renderer.scale = 2
        renderer.proposedSize = ProposedViewSize(width: nil, height: nil)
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
    /// One office for each mood: CPU, memory, disk, health, strain.
    private let offices: [(Double, Double, Double, OfficeScene.Health, OfficeScene.Strain)] = [
        (12, 48, 52, .fine, .none), (0, 0, 0, .unknown, .none), (34, 72, 70, .advice, .none), (20, 50, 60, .serious, .none),
        (96, 60, 60, .advice, .heat), (40, 93, 60, .advice, .memory), (30, 55, 97, .serious, .disk),
    ]
    let onlyOffices: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if onlyOffices {
            VStack(spacing: 16) {
                ForEach(Array(offices.enumerated()), id: \.offset) { _, office in
                    OfficeScene(cpu: office.0, memory: office.1, disk: office.2, labels: [("CPU", "\(Int(office.0))%"), ("Memory", "11.5 GB"), ("Disk", "168 GB free")],
                                health: office.3, strain: office.4, reserve: 300)
                        .frame(width: 840, height: 220).clipShape(.rect(cornerRadius: 12))
                }
            }
            .padding(20)
            .padding(.top, 60)
            .background(scheme == .dark ? Color(red: 0.08, green: 0.09, blue: 0.15) : Color(red: 0.985, green: 0.97, blue: 0.94))
        } else {
            all
        }
    }

    private var all: some View {
        VStack(alignment: .leading, spacing: 28) {
            Text(verbatim: "Scenes").font(.system(size: 40, weight: .heavy, design: .rounded))
            Group {
                ForEach(Array(offices.enumerated()), id: \.offset) { _, office in
                    OfficeScene(cpu: office.0, memory: office.1, disk: office.2, labels: [("CPU", "\(Int(office.0))%"), ("Memory", "11.5 GB"), ("Disk", "168 GB free")],
                                health: office.3, strain: office.4, reserve: 300)
                }
                WorkshopScene(piles: [.init(id: "a", title: "Caches", detail: "4.2 GB", weight: 1, selected: 1), .init(id: "b", title: "Logs", detail: "310 MB", weight: 0.07), .init(id: "c", title: "AI sessions", detail: "2.1 GB", weight: 0.5, selected: 0.5), .init(id: "d", title: "Removed apps", detail: "66 kB", weight: 0.01)], phase: .found, reserve: 300)
                HStack(spacing: 12) {
                    WorkshopScene(piles: [], phase: .idle)
                    WorkshopScene(piles: [], phase: .done)
                }
                StationScene(packages: [.init(id: "1", title: "Xcode", detail: "12.4 GB", weight: 1), .init(id: "2", title: "Microsoft Edge", detail: "1.6 GB", weight: 0.13), .init(id: "3", title: "Slack", detail: "540 MB", weight: 0.04), .init(id: "4", title: "OBS", detail: "820 MB", weight: 0.07, selected: 1)], isMoving: false, reserve: 300)
                WarehouseScene(containers: [.init(id: "1", title: "Library", detail: "84 GB", weight: 1, extra: 1), .init(id: "2", title: "Developer", detail: "41 GB", weight: 0.49, extra: 1), .init(id: "3", title: "Movies", detail: "12 GB", weight: 0.14, extra: 1), .init(id: "4", title: "backup.zip", detail: "6.1 GB", weight: 0.07), .init(id: "5", title: "Music", detail: "2 GB", weight: 0.02, extra: 1)], isScanning: false, reserve: 300)
                ControlRoomScene(machines: [.init(id: "1", title: "Claude", detail: "58% · 5.6 GB", weight: 0.58, extra: 1), .init(id: "2", title: "WindowServer", detail: "36% · 922 MB", weight: 0.36, extra: 0.16), .init(id: "3", title: "Zalo", detail: "9% · 898 MB", weight: 0.09, extra: 0.15), .init(id: "4", title: "Stats", detail: "14% · 71 MB", weight: 0.14, extra: 0.01)], reserve: 300)
                UpdatesDockScene(items: [.init(id: "1", title: "Xcode", detail: "16.2", weight: 0.9), .init(id: "2", title: "Slack", detail: "4.42", weight: 0.5)], isChecking: false, isUpdating: false, hasChecked: true)
                StartupClockworkScene(totalCount: 12, enabledCount: 8, newCount: 1, brokenCount: 1, activeFilter: "all")
                MaintenanceBenchScene(runningTaskTitle: nil, completedCount: 2, findsCount: 0)
                ToolsBenchScene(isAwakeOn: true, driveCount: 2, isTestingSpeed: false, isOnline: true)
                HistoryArchiveScene(batches: [.init(id: "1", title: "Caches", detail: "2.4 GB", weight: 0.8), .init(id: "2", title: "Xcode", detail: "1.1 GB", weight: 0.4)], isRestoring: false)
                HStack(spacing: 12) {
                    CornerScene(.parcel, pose: .idle)
                    CornerScene(.ledger, pose: .resting)
                }
            }
            .frame(height: 220)
            .clipShape(.rect(cornerRadius: 12))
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

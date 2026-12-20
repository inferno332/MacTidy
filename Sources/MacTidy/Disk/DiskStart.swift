// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct DiskStart: View {
    let model: DiskModel
    @State private var volumes = MountedVolume.others()
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        PageStart(page: .disk, title: String(localized: "See what is filling your disk"),
                  message: String(localized: "Bigger tiles take more space. macOS may ask for permission to read some folders during the scan.")) {
            Button("Scan Home Folder") { model.start(at: .homeDirectory) }.startAction()
            Menu {
                Button("Whole Disk") { model.start(at: URL(filePath: "/")) }
                ForEach(volumes) { volume in
                    Button(volume.name) { model.start(at: volume.url) }
                }
                if !model.recent.paths.isEmpty {
                    Divider()
                    ForEach(model.recent.paths, id: \.self) { path in
                        Button((path as NSString).abbreviatingWithTildeInPath) { model.start(at: URL(filePath: path)) }
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Text("More Places")
                    Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold))
                }
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(Surface.ink(scheme))
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .controlSize(.regular)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(Surface.card(scheme))
            .overlay { Rectangle().strokeBorder(Surface.strongEdge(scheme).opacity(0.72), lineWidth: 1) }
            .tint(Surface.ink(scheme))
            .fixedSize()
            Button("Choose Folder…", action: model.chooseFolder)
                .ledgerButton(compact: false)
        }
    }
}

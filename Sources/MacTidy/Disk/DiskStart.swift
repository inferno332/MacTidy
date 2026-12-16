// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct DiskStart: View {
    let model: DiskModel
    @State private var volumes = MountedVolume.others()

    var body: some View {
        PageStart(page: .disk, title: String(localized: "See what is filling your disk"),
                  message: String(localized: "Bigger tiles take more space. macOS may ask for permission to read some folders during the scan.")) {
            Button("Scan Home Folder") { model.start(at: .homeDirectory) }.startAction()
            Menu("More Places") {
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
            }
            .fixedSize()
            Button("Choose Folder…", action: model.chooseFolder)
        }
    }
}

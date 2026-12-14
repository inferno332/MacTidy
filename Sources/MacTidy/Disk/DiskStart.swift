// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

struct DiskStart: View {
    let model: DiskModel

    var body: some View {
        PageStart(page: .disk, title: String(localized: "See what is filling your disk"),
                  message: String(localized: "Bigger tiles take more space. macOS may ask for permission to read some folders during the scan.")) {
            Button("Scan Home Folder") { model.start(at: .homeDirectory) }.buttonStyle(.borderedProminent)
            Button("Choose Folder…", action: model.chooseFolder)
        }
    }
}

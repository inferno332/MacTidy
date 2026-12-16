// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// Whether macOS limits what MacTidy can see. Call `refresh` when the app becomes active again.
@MainActor @Observable
final class AccessModel {
    private(set) var status: FullDiskAccess.Status
    private let access: FullDiskAccess

    init(access: FullDiskAccess = FullDiskAccess()) {
        self.access = access
        status = access.status()
    }

    func refresh() { status = access.status() }
}

/// One line with a button. Only shown when macOS says no, not when it is unclear.
struct AccessNotice: View {
    @Environment(AccessModel.self) private var access
    let message: String

    var body: some View {
        if access.status == .denied {
            HStack {
                ErrorBanner(message: message)
                Link("Allow Full Disk Access…", destination: FullDiskAccess.settingsURL)
            }
        }
    }
}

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

    /// Set when the user chose not to be asked at launch any more.
    static let declinedKey = "fullDiskAccessDeclined"

    /// Ask at launch only when macOS clearly says no and the user did not opt out.
    var shouldAsk: Bool { status == .denied && !UserDefaults.standard.bool(forKey: Self.declinedKey) }
}

/// One line with a button. Only shown when macOS says no, not when it is unclear.
struct AccessNotice: View {
    @Environment(AccessModel.self) private var access
    @Environment(\.colorScheme) private var scheme
    let message: String

    var body: some View {
        if access.status == .denied {
            HStack(spacing: 12) {
                ErrorBanner(message: message, showsFrame: false)
                Link("Allow Full Disk Access…", destination: FullDiskAccess.settingsURL)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Surface.ink(scheme))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .overlay { Rectangle().strokeBorder(Surface.strongEdge(scheme), lineWidth: 1) }
                    .padding(.trailing, 12)
            }
            .paperSheet()
        }
    }
}

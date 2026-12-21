// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyCore

/// Checks and repairs that `mo optimize` also does, each with its own full-bleed row.
struct UpkeepSection: View {
    @State private var spotlight: Bool?
    @State private var touchID = SystemUpkeep.touchIDForSudo()
    @State private var downloads: Int?
    @State private var isClearing = false
    @State private var isAskingClear = false
    @State private var clearError: String?
    @State private var compaction: [SystemUpkeep.Compaction]?
    @State private var isCompacting = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            LedgerSectionHeader(title: String(localized: "Checks"), horizontalPadding: 24)
                .padding(.top, 8)
            row("magnifyingglass", title: "Spotlight", note: spotlightNote) {
                if spotlight == false {
                    CopyCommandButton(command: "sudo mdutil -i on /")
                } else if spotlight == true {
                    statusStamp(String(localized: "On"))
                }
            }
            row("touchid", title: "Touch ID for administrator passwords", note: touchIDNote) {
                if !touchID {
                    CopyCommandButton(command: "mo touchid enable")
                } else {
                    statusStamp(String(localized: "On"))
                }
            }
            row("arrow.down.circle", title: "Download history", note: downloadNote, error: clearError) {
                if isClearing { ProgressView().controlSize(.small) }
                Button("Clear…") { isAskingClear = true }.ledgerButton()
                    .disabled(isClearing || (downloads ?? 0) == 0)
            }
            row("cylinder.split.1x2", title: "Compact Mail, Messages and Safari data", note: compactionNote) {
                if isCompacting { ProgressView().controlSize(.small) }
                Button("Run") { Task { await compact() } }.ledgerButton()
                    .disabled(isCompacting)
                    .accessibilityLabel("Run Compact Mail, Messages and Safari data")
            }
        }
        .task { await refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await refresh() }
        }
        .confirmationDialog("Clear the download history?", isPresented: $isAskingClear) {
            Button("Clear") { Task { await clearDownloads() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("macOS forgets where downloaded files came from. The files stay, and macOS still checks them before they open. A copy of the old history goes to the Trash.")
        }
    }

    private var spotlightNote: String {
        switch spotlight {
        case true?: String(localized: "Indexing is on.")
        case false?: String(localized: "Indexing is off, so searches miss files. To turn it on, copy the command and run it in Terminal. It needs your administrator password.")
        case nil: String(localized: "Checking…")
        }
    }

    private var touchIDNote: String {
        touchID ? String(localized: "On. Terminal and Roly can ask for your fingerprint instead of your password.")
            : String(localized: "Off. To use your fingerprint instead of your password, copy the command and run it in Terminal. It changes a system file and needs your password once.")
    }

    private var downloadNote: String {
        guard let downloads else { return String(localized: "macOS keeps a list of files you downloaded and where they came from.") }
        return String(localized: "macOS remembers where \(downloads) downloaded files came from.")
    }

    private var compactionNote: String {
        guard let compaction else { return String(localized: "Frees unused space inside these apps' databases. Close the apps first.") }
        let open = Set(compaction.compactMap { if case let .appOpen(name) = $0 { name } else { nil } }).sorted()
        let done = compaction.filter { $0 == .compacted }.count
        let failed = compaction.filter { $0 == .failed }.count
        var parts = [done == 0 ? String(localized: "Nothing needed compacting.") : String(localized: "Compacted \(done) databases.")]
        if !open.isEmpty { parts.append(String(localized: "Skipped while open: \(open.formatted(.list(type: .and))).")) }
        if failed > 0 { parts.append(String(localized: "\(failed) could not be compacted right now.")) }
        return parts.joined(separator: " ")
    }

    private func row(_ symbol: String, title: LocalizedStringKey, note: String, error: String? = nil,
                     @ViewBuilder actions: () -> some View) -> some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)

        return HStack(spacing: 12) {
            RowSymbol(name: symbol, color: .softTeal)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(ink)
                Text(note)
                    .font(.system(size: 12))
                    .foregroundStyle(muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 620, alignment: .leading)
                if let error { ErrorBanner(message: error) }
            }
            Spacer(minLength: 12)
            actions()
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1).padding(.horizontal, 24) }
    }

    private func statusStamp(_ text: String) -> some View {
        let ok = Surface.ok(scheme)
        let badgeShape = RoundedRectangle(cornerRadius: Radius.badge, style: .continuous)
        return Text(text.uppercased())
            .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
            .tracking(0.5)
            .foregroundStyle(ok)
            .padding(.horizontal, 6.5)
            .padding(.vertical, 2.5)
            .background(Surface.tintWash(ok, scheme), in: badgeShape)
            .overlay { badgeShape.strokeBorder(ok.opacity(0.65), lineWidth: 1) }
    }

    private func refresh() async {
        touchID = SystemUpkeep.touchIDForSudo()
        spotlight = await SystemUpkeep.spotlightIsIndexing()
        downloads = await SystemUpkeep.downloadCount()
    }

    private func clearDownloads() async {
        isClearing = true
        defer { isClearing = false }
        do {
            try await SystemUpkeep.clearDownloadHistory()
            clearError = nil
        } catch {
            clearError = String(localized: "Could not clear the history right now.")
        }
        downloads = await SystemUpkeep.downloadCount()
    }

    private func compact() async {
        isCompacting = true
        defer { isCompacting = false }
        let open = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        var results: [SystemUpkeep.Compaction] = []
        for database in SystemUpkeep.databases() {
            results.append(await SystemUpkeep.compact(database, openApps: open))
        }
        compaction = results
    }
}

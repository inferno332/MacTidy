// SPDX-License-Identifier: GPL-3.0-or-later
@preconcurrency import Sparkle
import SwiftUI

/// Updates MacTidy itself with Sparkle, from the appcast named in Info.plist.
@MainActor @Observable
final class Updater {
    static let shared = Updater()

    private(set) var canCheck = false
    /// False when the app runs without a feed, such as from `swift run`.
    let isAvailable: Bool
    @ObservationIgnored private let controller: SPUStandardUpdaterController
    @ObservationIgnored private var observation: NSKeyValueObservation?

    private init() {
        controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: nil, userDriverDelegate: nil)
        isAvailable = Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") != nil
        guard isAvailable else { return }
        controller.startUpdater()
        observation = controller.updater.observe(\.canCheckForUpdates, options: [.initial, .new]) { [weak self] updater, _ in
            let can = updater.canCheckForUpdates
            Task { @MainActor in self?.canCheck = can }
        }
    }

    func checkForUpdates() { controller.checkForUpdates(nil) }

    var checksAutomatically: Bool {
        get { controller.updater.automaticallyChecksForUpdates }
        set { controller.updater.automaticallyChecksForUpdates = newValue }
    }

    var downloadsAutomatically: Bool {
        get { controller.updater.automaticallyDownloadsUpdates }
        set { controller.updater.automaticallyDownloadsUpdates = newValue }
    }
}

/// The settings for updates. Sparkle keeps the values; this only shows them.
struct UpdateSettings: View {
    private let updater = Updater.shared
    @State private var checks = Updater.shared.checksAutomatically
    @State private var downloads = Updater.shared.downloadsAutomatically

    var body: some View {
        Section {
            Toggle("Check for updates automatically", isOn: $checks).controlSize(.mini)
                .onChange(of: checks) { updater.checksAutomatically = checks }
            Toggle("Download and install updates automatically", isOn: $downloads).controlSize(.mini)
                .disabled(!checks)
                .onChange(of: downloads) { updater.downloadsAutomatically = downloads }
            LabeledContent("Version \(Self.version)") {
                Button("Check Now", action: updater.checkForUpdates).disabled(!updater.canCheck)
            }
        } header: {
            Text("Updates")
        } footer: {
            Text("MacTidy checks GitHub once a day. Updates are signed, and MacTidy installs only an update with a valid signature.")
        }
        .disabled(!updater.isAvailable)
    }

    private static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–" }
}

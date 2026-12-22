// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt

/// The bottom bar of every page that removes files. Nothing moves until the
/// user confirms the count and size shown here.
struct TrashBar: View {
    let count: Int
    let size: Int64
    let isWorking: Bool
    let question: String
    /// Added to the confirmation.
    var warning: String?
    /// Free space now. Adds what it grows to once the Trash is empty.
    var freeSpace: Int64?
    /// Open apps that are asked to quit before their files move.
    var quitting: [String] = []
    /// Lets the user look at, and drop, what is selected before moving it.
    var review: (() -> Void)?
    let action: () async -> Void
    @State private var isConfirming = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let warn = Surface.warn(scheme)
        let warnFg = Surface.warnText(scheme)

        let ctaShape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)

        HStack(spacing: 12) {
            if count > 0 {
                Image(systemName: "trash.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(warn)
            }
            Text(count == 0 ? "Nothing selected" : "\(count) items selected, \(bytes(size))")
                .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(count == 0 ? Surface.muted(scheme) : ink)
            Spacer()
            if isWorking { ProgressView().controlSize(.small) }
            if let review { Button("Review…", action: review).ledgerButton().disabled(count == 0) }
            Button { isConfirming = true } label: {
                Label("Move to Trash…", systemImage: "trash")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(count == 0 ? Surface.muted(scheme) : warnFg)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background {
                        ZStack {
                            if count > 0 && !isWorking {
                                ctaShape.fill(Color.black.opacity(scheme == .dark ? 0.45 : 0.18)).offset(y: 1)
                            }
                            ctaShape.fill(count == 0 ? Surface.card(scheme) : warn)
                        }
                    }
                    .overlay {
                        if count == 0 {
                            ctaShape.strokeBorder(Surface.edge(scheme), lineWidth: 1)
                        }
                    }
            }
            .buttonStyle(.pressable)
            .help("Review, then move the selected items to the Trash (⌘⌫)")
            .disabled(count == 0 || isWorking)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 11)
        .background(Color.black.opacity(scheme == .dark ? 0.16 : 0.032))
        .overlay(alignment: .top) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1) }
        .focusedSceneValue(\.trash, PageCommand(title: String(localized: "Move to Trash…"), isEnabled: count > 0 && !isWorking) {
            isConfirming = true
        })
        .confirmationDialog(question, isPresented: $isConfirming) {
            Button(confirmTitle, role: .destructive) { Task { await action() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(message)
        }
    }

    private var confirmTitle: LocalizedStringKey {
        quitting.isEmpty ? "Move \(count) Items to Trash" : "Quit and Move \(count) Items to Trash"
    }

    private var message: String {
        var lines = [String(localized: "\(bytes(size)) in total. You can restore them in History until you empty the Trash.")]
        if let freeSpace { lines.append(String(localized: "About \(bytes(freeSpace + size)) will be free after you empty the Trash.")) }
        if let warning { lines.insert(warning, at: 0) }
        if !quitting.isEmpty {
            lines.insert(String(localized: "Open apps are asked to quit first, and may ask you to save changes: \(quitting.formatted(.list(type: .and)))."), at: 0)
        }
        return lines.joined(separator: "\n")
    }
}

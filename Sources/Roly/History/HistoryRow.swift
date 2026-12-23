// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyCore

struct HistoryRow: View {
    let batch: HistoryBatch
    let isRestoring: Bool
    let isEmptied: Bool
    /// The drive that holds the files is not connected.
    let isOffline: Bool
    /// The pointer is on this row or on its parcel in the scene.
    let isHighlighted: Bool
    @Binding var isExpanded: Bool
    /// Nil restores everything in the batch.
    let restore: (TrashedItem?) -> Void
    let onHover: (Bool) -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)

        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Button { withMotion(Motion.settle) { isExpanded.toggle() } } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(muted)
                            .rotationEffect(.degrees(isExpanded ? 90 : 0))
                            .frame(width: 12)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(batch.title)
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(ink)
                            // The heading above names the day.
                            Text("\(batch.date, format: .dateTime.hour().minute()) · \(fileCountText) · \(bytes(batch.size))")
                                .font(.system(size: 11, design: .monospaced))
                                .monospacedDigit()
                                .foregroundStyle(muted)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if isRestoring { ProgressView().controlSize(.small) }
                if isEmptied {
                    Text("No longer in the Trash")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(muted)
                } else if isOffline {
                    Text("Connect the drive to restore")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(muted)
                } else {
                    Button("Restore", systemImage: "arrow.uturn.backward") { restore(nil) }
                        .ledgerButton()
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 11)
            .background(isHighlighted ? ink.opacity(0.035) : Color.clear)
            .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1).padding(.horizontal, 24) }
            .onHover(perform: onHover)

            if isExpanded {
                ForEach(batch.items) { item in
                    HStack(spacing: 12) {
                        Text((item.original.path as NSString).abbreviatingWithTildeInPath)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(ink)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .help(item.original.path)
                        Spacer(minLength: 10)
                        Text(bytes(item.size))
                            .font(.system(size: 11, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(muted)
                        Group {
                            Button("Show in Trash", systemImage: "folder") {
                                NSWorkspace.shared.activateFileViewerSelecting([item.trashed])
                            }
                            .disabled(!item.isInTrash)
                            .help("Show in Trash")
                            Button("Copy Path", systemImage: "doc.on.doc") {
                                Clipboard.copy(item.original.path)
                            }
                            .help("Copy Path")
                        }
                        .labelStyle(.iconOnly)
                        .ledgerGhostButton(compact: true)
                        if !isEmptied, !isOffline, batch.items.count > 1 {
                            Button("Restore") { restore(item) }
                                .ledgerButton()
                                .disabled(!item.isInTrash)
                                .accessibilityLabel("Restore \(item.original.lastPathComponent)")
                        }
                    }
                    .padding(.leading, 46)
                    .padding(.trailing, 24)
                    .padding(.vertical, 8)
                    .background(Surface.card(scheme).opacity(0.45))
                    .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1).padding(.leading, 46).padding(.trailing, 24) }
                    .transition(.unfold)
                }
            }
        }
    }

    private var fileCountText: String {
        batch.items.count == 1 ? String(localized: "1 file") : String(localized: "\(batch.items.count) files")
    }
}

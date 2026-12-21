// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyCore

struct LeftoverSection: View {
    let title: String
    let note: String?
    let items: [Leftover]
    @Binding var selection: Set<Leftover.ID>
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        // Data that may be hard to replace always needs its own tick.
        let usual = Set(items.filter { $0.caution == nil }.map(\.id))
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let rule = Surface.edge(scheme)
        let strongRule = Surface.strongEdge(scheme)

        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    Text(title.uppercased())
                        .font(.system(size: 10.5, weight: .heavy, design: .monospaced))
                        .tracking(0.8)
                        .foregroundStyle(ink)
                    Text("\(items.count)")
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(muted)
                    Spacer()
                    Button("Select All") { selection.formUnion(usual) }
                        .ledgerGhostButton(compact: true)
                        .disabled(usual.isSubset(of: selection))
                        .help("Items with a warning are left for you to select one by one")
                    Button("Select None") { selection.subtract(items.map(\.id)) }
                        .ledgerGhostButton(compact: true)
                        .disabled(selection.isDisjoint(with: items.map(\.id)))
                }
                .padding(.horizontal, 24)
                .padding(.top, 14)
                .padding(.bottom, 8)
                .overlay(alignment: .bottom) { Rectangle().fill(strongRule).frame(height: 1.5) }

                if let note {
                    Text(note)
                        .font(.system(size: 12))
                        .foregroundStyle(muted)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }
                }

                ForEach(items) { LeftoverRow(item: $0, selection: $selection) }
            }
        }
    }
}

struct LeftoverRow: View {
    let item: Leftover
    @Binding var selection: Set<Leftover.ID>
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let rule = Surface.edge(scheme)

        HStack(alignment: .top, spacing: 12) {
            LedgerCheckbox(isChecked: $selection[contains: item.id], label: item.summary)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                Text((item.path as NSString).abbreviatingWithTildeInPath)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(ink)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(item.summary)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(muted)
                if let caution = item.caution {
                    Label(caution.reason, systemImage: "exclamationmark.triangle")
                        .font(.system(size: 11))
                        .foregroundStyle(Surface.warn(scheme))
                        .padding(.top, 2)
                }
            }
            Spacer(minLength: 10)
            Text(bytes(item.size))
                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(muted)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 10)
        .background(isHovered ? ink.opacity(0.035) : Color.clear)
        .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
        .onTapGesture {
            if selection.contains(item.id) { selection.remove(item.id) } else { selection.insert(item.id) }
        }
        .help(item.path)
        .contextMenu {
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([URL(filePath: item.path)]) }
        }
    }
}

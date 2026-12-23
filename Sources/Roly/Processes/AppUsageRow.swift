// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyCore

/// One app or process. A group with helpers has a chevron that shows them.
struct AppUsageRow: View, Equatable {
    static let memoryWidth: CGFloat = 80, cpuWidth: CGFloat = 130, powerWidth: CGFloat = 70, pidWidth: CGFloat = 60, infoWidth: CGFloat = 24, menuWidth: CGFloat = 24
    let group: ProcessGroup
    let startup: [StartupItem]
    let isExpandedValue: Bool
    let isPinnedValue: Bool
    var compactColumns = false
    /// Nil for a process shown inside its group: it has nothing to expand.
    var isExpanded: Binding<Bool>?
    var isMember = false
    /// The map beside the list, where the app has a piece of the same colour.
    var focus: MapFocus?
    /// Nil for a single process, which cannot be pinned.
    var pin: ProcessMenu.Pin?
    /// True means force.
    let stop: (Bool) -> Void
    @State private var isHovered = false
    @State private var showsReason = false
    @Environment(\.colorScheme) private var scheme

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.group == rhs.group
            && lhs.isMember == rhs.isMember
            && lhs.compactColumns == rhs.compactColumns
            && lhs.isExpandedValue == rhs.isExpandedValue
            && lhs.isPinnedValue == rhs.isPinnedValue
            && lhs.startup.count == rhs.startup.count
    }

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 10) {
                chevron
                AppIcon(url: group.appURL, fallback: "gearshape", size: 18)
                Text(group.name).lineLimit(1)
                if pin?.isPinned == true { Image(systemName: "pin.fill").font(.caption2).foregroundStyle(.secondary).accessibilityLabel("Pinned") }
                if group.count > 1 { Text("\(group.count)").font(.caption).foregroundStyle(.secondary).help("\(group.count) processes").accessibilityLabel("\(group.count) processes") }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(shortMemory(group.memory))
                .frame(width: Self.memoryWidth, alignment: .trailing)
            HStack(spacing: 8) {
                Spacer(minLength: 0)
                // Close to its number, so it does not read as memory.
                if !compactColumns {
                    FillBar(value: group.cpu / 100, color: isBusy ? .orange : .softBlue, height: 4).frame(width: 48)
                }
                Text(verbatim: "\(group.cpu.formatted(.number.precision(.fractionLength(1))))%")
                    .fontWeight(isBusy ? .semibold : .regular).frame(width: 52, alignment: .trailing)
            }
            .frame(width: compactColumns ? 64 : Self.cpuWidth)
            if !compactColumns {
                Text(verbatim: group.power.map { $0 < 0.005 ? "0 W" : "\($0.formatted(.number.precision(.fractionLength(2)))) W" } ?? "–")
                    .foregroundStyle((group.power ?? 0) < 0.005 ? .tertiary : .primary)
                    .frame(width: Self.powerWidth, alignment: .trailing)
                Text("\(group.main.pid, format: .number.grouping(.never))").foregroundStyle(.secondary)
                    .frame(width: Self.pidWidth, alignment: .trailing)
            }
            if !compactColumns {
                Button("Why Is This Running?", systemImage: "info.circle") { showsReason = true }
                    .labelStyle(.iconOnly)
                    .ledgerGhostButton(compact: true)
                    .frame(width: Self.infoWidth, height: 22)
                    .opacity(isHovered || showsReason ? 1.0 : 0.45)
                    .help("Why Is This Running?")
                    .popover(isPresented: $showsReason, arrowEdge: .leading) { ProcessReason(group: group, startup: startup).paperPopover() }
            }
            Menu { menu } label: { Image(systemName: "ellipsis").frame(width: Self.menuWidth, height: 22).contentShape(.rect) }
                .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
                .frame(width: Self.menuWidth)
                .accessibilityLabel("Actions for \(group.name)")
                .popover(isPresented: compactColumns ? $showsReason : .constant(false), arrowEdge: .leading) { ProcessReason(group: group, startup: startup).paperPopover() }
        }
        .monospacedDigit()
        .padding(.leading, isMember ? 38 : 14).padding(.trailing, 14).frame(height: 30)
        .overlay(alignment: .leading) {
            if let color = focus?.colors[group.id], !isMember {
                RoundedRectangle(cornerRadius: 1.5, style: .continuous).fill(color).frame(width: 4, height: 16).padding(.leading, 6).accessibilityHidden(true)
            }
        }
        .background(isHovered || isLit ? Surface.ink(scheme).opacity(isLit ? 0.09 : 0.045) : Color.clear, in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
        .contentShape(.rect)
        .onHover { inside in
            isHovered = inside
            guard let focus, !isMember else { return }
            if inside { focus.highlighted = group.id } else if focus.highlighted == group.id { focus.highlighted = nil }
        }
        .contextMenu { menu }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var chevron: some View {
        if let isExpanded, group.count > 1 {
            Button { withMotion(Motion.settle) { isExpanded.wrappedValue.toggle() } } label: {
                Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                    .rotationEffect(.degrees(isExpanded.wrappedValue ? 90 : 0)).frame(width: 14).contentShape(.rect)
            }
            .buttonStyle(.plain).foregroundStyle(.secondary)
            .accessibilityLabel(isExpanded.wrappedValue ? "Hide processes" : "Show processes")
        } else {
            Color.clear.frame(width: 14, height: 1)
        }
    }

    private var isLit: Bool { !isMember && focus?.highlighted == group.id }
    private var isBusy: Bool { group.cpu >= 100 }

    private var menu: some View {
        ProcessMenu(group: group, pin: pin, showReason: { showsReason = true }, stop: stop)
    }
}

// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

/// Apps by how much they use, helpers included.
struct AppUsageList: View {
    enum Order { case memory, cpu }
    let model: ProcessesModel
    let search: String
    let startup: [StartupItem]
    /// Identifiers, one per line.
    @AppStorage("pinnedApps") private var pinned = ""
    @State private var order = Order.memory
    @State private var request: StopRequest?

    var body: some View {
        let groups = visible
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text("Apps and processes (\(groups.count))").frame(maxWidth: .infinity, alignment: .leading)
                header(String(localized: "Memory"), .memory).frame(width: AppUsageRow.memoryWidth, alignment: .trailing)
                header("CPU", .cpu).frame(width: AppUsageRow.cpuWidth, alignment: .trailing)
                Text("PID").frame(width: AppUsageRow.pidWidth, alignment: .trailing)
                Color.clear.frame(width: AppUsageRow.menuWidth, height: 1)
            }
            .font(.callout.weight(.semibold)).foregroundStyle(.secondary)
            .padding(.horizontal, 14).frame(height: 34)
            Divider()
            if let error = model.error { ErrorBanner(message: error).padding(14) }
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(groups) { group in
                        AppUsageRow(group: group, isPinned: pins.contains(group.id), startup: startup, pin: { togglePin(group.id) }) { request = .init(name: group.name, process: group.main, force: $0) }
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .cardBackground()
        .stopConfirmation($request, model: model)
    }

    private func header(_ title: String, _ value: Order) -> some View {
        Button { order = value } label: {
            HStack(spacing: 3) {
                Text(title)
                if order == value { Image(systemName: "chevron.down").font(.caption2) }
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(order == value ? .primary : .secondary)
        .help("Sort by \(title)")
        .accessibilityAddTraits(order == value ? .isSelected : [])
    }

    private var visible: [ProcessGroup] {
        let pins = pins
        let found = search.isEmpty ? model.groups : model.groups.filter { $0.name.localizedStandardContains(search) }
        return found.sorted { first, second in
            let isFirstPinned = pins.contains(first.id)
            if isFirstPinned != pins.contains(second.id) { return isFirstPinned }
            return order == .memory ? first.memory > second.memory : first.cpu > second.cpu
        }
    }

    private var pins: Set<String> { Set(pinned.split(separator: "\n").map(String.init)) }
    private func togglePin(_ id: String) { pinned = pins.symmetricDifference([id]).sorted().joined(separator: "\n") }
}

private struct AppUsageRow: View {
    static let memoryWidth: CGFloat = 80, cpuWidth: CGFloat = 130, pidWidth: CGFloat = 60, menuWidth: CGFloat = 24
    let group: ProcessGroup
    let isPinned: Bool
    let startup: [StartupItem]
    let pin: () -> Void
    /// True means force.
    let stop: (Bool) -> Void
    @State private var isHovered = false
    @State private var showsReason = false

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 10) {
                AppIcon(url: group.appURL, fallback: "gearshape", size: 22)
                Text(group.name).fontWeight(.medium).lineLimit(1)
                if isPinned { Image(systemName: "pin.fill").font(.caption2).foregroundStyle(.secondary).accessibilityLabel("Pinned") }
                if group.count > 1 { Text("\(group.count)").font(.caption).foregroundStyle(.secondary).help("\(group.count) processes").accessibilityLabel("\(group.count) processes") }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(shortMemory(group.memory))
                .frame(width: Self.memoryWidth, alignment: .trailing)
            HStack(spacing: 8) {
                Spacer(minLength: 0)
                // Close to its number, so it does not read as memory.
                FillBar(value: group.cpu / 100, color: isBusy ? .red : .blue, height: 5).frame(width: 48)
                Text(group.cpu.formatted(.number.precision(.fractionLength(1))))
                    .fontWeight(isBusy ? .semibold : .regular).frame(width: 44, alignment: .trailing)
            }
            .frame(width: Self.cpuWidth)
            Text("\(group.main.pid, format: .number.grouping(.never))").foregroundStyle(.secondary)
                .frame(width: Self.pidWidth, alignment: .trailing)
            Menu { actions } label: { Image(systemName: "ellipsis").frame(width: Self.menuWidth, height: 28).contentShape(.rect) }
                .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
                .frame(width: Self.menuWidth)
                .accessibilityLabel("Actions for \(group.name)")
                .popover(isPresented: $showsReason, arrowEdge: .leading) { ProcessReason(group: group, startup: startup) }
        }
        .monospacedDigit()
        .padding(.horizontal, 14).frame(height: 34)
        .background(.primary.opacity(isHovered ? 0.06 : 0))
        .contentShape(.rect)
        .onHover { isHovered = $0 }
        .contextMenu { actions }
        .accessibilityElement(children: .contain)
    }

    private var isBusy: Bool { group.cpu >= 100 }

    @ViewBuilder private var actions: some View {
        Button(isPinned ? "Unpin" : "Pin", systemImage: isPinned ? "pin.slash" : "pin", action: pin)
        Button("Why Is This Running?", systemImage: "questionmark.circle") { showsReason = true }
        Button("Show in Finder", systemImage: "folder") {
            NSWorkspace.shared.activateFileViewerSelecting([group.appURL ?? URL(filePath: group.main.path)])
        }
        .disabled(!group.main.path.hasPrefix("/"))
        Button("Copy Name", systemImage: "doc.on.doc") { copy(group.name) }
        Button("Copy PID", systemImage: "number") { copy("\(group.main.pid)") }
        Divider()
        Button("Quit…", systemImage: "rectangle.portrait.and.arrow.right") { stop(false) }.disabled(!group.main.canStop)
        Button("Force Quit…", systemImage: "xmark.octagon") { stop(true) }.disabled(!group.main.canStop)
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}

// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyCore

/// Apps by how much they use, helpers included.
struct AppUsageList: View {
    enum Order { case memory, cpu }
    let model: ProcessesModel
    let search: String
    let startup: [StartupItem]
    /// False lists every process on its own row.
    var isGrouped = true
    /// Shows only the heaviest apps, after the pinned ones, with a button that opens the whole list.
    var top: Top?
    struct Top { let count: Int; let showAll: () -> Void }
    /// Identifiers, one per line.
    @AppStorage("pinnedApps") private var pinned = ""
    @AppStorage("processSortKey") private var sortKey = ProcessSort.Key.memory
    @AppStorage("processSortAscending") private var sortAscending = false
    /// Group ids, so a group stays open when the list refreshes.
    @State private var expanded: Set<String> = []
    @State private var request: StopRequest?
    /// Read only while the search starts with ":".
    @State private var ports: [Int32: [ProcessDetails.Port]] = [:]

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let currentPins = pins
        let groups = visible(pins: currentPins)
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let rule = Surface.edge(scheme)
        let strongRule = Surface.strongEdge(scheme)

        VStack(spacing: 0) {
            if top != nil {
                // Editorial broadsheet header bar for Overview's `HEAVIEST APPS` section.
                HStack(alignment: .firstTextBaseline) {
                    Text("HEAVIEST APPS")
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                        .tracking(0.8)
                        .foregroundStyle(ink)
                    Spacer()
                    if let top {
                        Button {
                            top.showAll()
                        } label: {
                            Text("Open all →")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(ink)
                                .underline()
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 16)
                .padding(.bottom, 10)
                .padding(.horizontal, 24)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(strongRule).frame(height: 1.5).padding(.horizontal, 24)
                }
            }

            HStack(spacing: 12) {
                Group {
                    if top == nil {
                        header(String(localized: "Apps and processes (\(groups.count))"), .name, help: String(localized: "Sort by name"))
                    } else {
                        Text("PROCESS")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .tracking(0.5)
                            .foregroundStyle(muted)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                header(top == nil ? String(localized: "Memory") : String(localized: "MEMORY"), .memory).frame(width: AppUsageRow.memoryWidth, alignment: .trailing)
                header("CPU", .cpu, help: String(localized: "Sort by CPU. 100% is one fully busy core."))
                    .frame(width: AppUsageRow.cpuWidth, alignment: .trailing)
                header(top == nil ? String(localized: "Power") : String(localized: "POWER"), .power, help: String(localized: "Sort by power. macOS gives no number for processes of other users."))
                    .frame(width: AppUsageRow.powerWidth, alignment: .trailing)
                Group { if top == nil { header("PID", .pid) } else { Text(verbatim: "PID") } }
                    .frame(width: AppUsageRow.pidWidth, alignment: .trailing)
                Color.clear.frame(width: AppUsageRow.menuWidth, height: 1)
            }
            .font(top == nil ? .callout : .system(size: 10, weight: .bold, design: .monospaced))
            .foregroundStyle(muted)
            .padding(.horizontal, top == nil ? 14 : 24)
            .frame(height: 28)
            .overlay(alignment: .bottom) {
                Rectangle().fill(rule).frame(height: 1).padding(.horizontal, top == nil ? 0 : 24)
            }
            if let error = model.error { ErrorBanner(message: error).padding(14) }
            StopResultBanner(model: model, request: $request)
            ScrollView {
                LazyVStack(spacing: 0) {
                    IdleHelpersSection(model: model)
                    ForEach(groups) { group in
                        row(group, isPinned: currentPins.contains(group.id), isExpanded: isGrouped ? binding(for: group) : nil)
                        if isGrouped, isOpen(group) {
                            ForEach(members(of: group)) { row($0, isPinned: false, isMember: true) }
                        }
                    }
                }
                .padding(.vertical, 4)
                .padding(.horizontal, top == nil ? 0 : 10)
            }
            .overlay { if groups.isEmpty, !query.isEmpty { ContentUnavailableView.search(text: search) } }
        }
        .stopConfirmation($request, model: model)
        .task(id: query.isPortSearch) { ports = query.isPortSearch ? await ListeningPorts.read() : [:] }
    }

    private func row(_ group: ProcessGroup, isPinned: Bool, isExpanded: Binding<Bool>? = nil, isMember: Bool = false) -> some View {
        AppUsageRow(group: group, startup: startup, isExpandedValue: isExpanded?.wrappedValue ?? false, isPinnedValue: isPinned,
                    isExpanded: isExpanded, isMember: isMember,
                    pin: isGrouped && !isMember ? .init(isPinned: isPinned) { togglePin(group.id) } : nil) {
            request = .init(name: group.name, process: group.main, force: $0)
        }
        .equatable()
    }

    private func isOpen(_ group: ProcessGroup) -> Bool { expanded.contains(group.id) || query.opens(group) }

    /// A group opened by the search shows only the helpers that were found.
    private func members(of group: ProcessGroup) -> [ProcessGroup] {
        query.opens(group) ? group.memberRows.filter { query.matches($0.main) } : group.memberRows
    }

    private func binding(for group: ProcessGroup) -> Binding<Bool> {
        Binding { isOpen(group) } set: { if $0 { expanded.insert(group.id) } else { expanded.remove(group.id) } }
    }

    private func header(_ title: String, _ key: ProcessSort.Key, help: String? = nil) -> some View {
        Button {
            var next = sort
            next.select(key)
            (sortKey, sortAscending) = (next.key, top == nil && next.ascending)
        } label: {
            HStack(spacing: 3) {
                Text(title)
                if sort.key == key { Image(systemName: sort.ascending ? "chevron.up" : "chevron.down").font(.caption2) }
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(sort.key == key ? .primary : .secondary)
        .help(help ?? String(localized: "Sort by \(title)"))
        .accessibilityAddTraits(sort.key == key ? .isSelected : [])
    }

    /// The heaviest apps make sense only by use, whatever order the whole list has.
    private var sort: ProcessSort {
        guard top != nil else { return .init(key: sortKey, ascending: sortAscending) }
        return .init(key: [.memory, .cpu, .power].contains(sortKey) ? sortKey : .memory, ascending: false)
    }

    private func visible(pins: Set<String>) -> [ProcessGroup] {
        let found = (isGrouped ? model.groups : model.groups.flatMap(\.memberRows)).filter(query.matches)
        let sorted: [ProcessGroup]
        if pins.isEmpty {
            sorted = found.sorted(by: sort.areInOrder)
        } else {
            sorted = found.sorted { first, second in
                let isFirstPinned = pins.contains(first.id)
                if isFirstPinned != pins.contains(second.id) { return isFirstPinned }
                return sort.areInOrder(first, second)
            }
        }
        guard let top else { return sorted }
        let pinnedCount = pins.isEmpty ? 0 : sorted.count { pins.contains($0.id) }
        return Array(sorted.prefix(pinnedCount + top.count))
    }

    private var query: ProcessSearch { .init(search, ports: ports) }
    private var pins: Set<String> { Set(pinned.split(separator: "\n").map(String.init)) }
    private func togglePin(_ id: String) { pinned = pins.symmetricDifference([id]).sorted().joined(separator: "\n") }
}

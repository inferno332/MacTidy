// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

/// Compact full-bleed 4-column `TOP CONSUMERS` ruled strip showing the four busiest apps by CPU
/// and memory directly above the full process table.
struct ControlRoom: View {
    let model: ProcessesModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let busiest = Array(model.groups.sorted { $0.cpu > $1.cpu }.prefix(4))
        let rule = Surface.edge(scheme)
        let strongRule = Surface.strongEdge(scheme)

        HStack(spacing: 0) {
            ForEach(Array(busiest.enumerated()), id: \.element.id) { index, group in
                if index > 0 {
                    Rectangle().fill(rule).frame(width: 1)
                }
                TopConsumerCell(rank: index + 1, group: group)
            }
        }
        .frame(height: 82)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .bottom) {
            Rectangle().fill(strongRule).frame(height: 1.5)
        }
    }
}

private struct TopConsumerCell: View {
    let rank: Int
    let group: ProcessGroup
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let rule = Surface.edge(scheme)
        let warn = Surface.warn(scheme)
        let isHot = group.cpu >= 60
        let fillFraction = max(0.04, min(1.0, group.cpu / 100.0))

        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Text(verbatim: "#\(rank)")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(isHot ? warn : muted)
                AppIcon(url: group.appURL, fallback: "gearshape", size: 15)
                Text(group.name)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(ink)
                    .lineLimit(1)
                Spacer(minLength: 4)
            }

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(Int(group.cpu.rounded()))%")
                    .font(.system(size: 17, weight: .heavy, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(isHot ? warn : ink)
                Text(bytes(group.memory))
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(muted)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Rectangle().fill(rule)
                    Rectangle()
                        .fill(isHot ? warn : ink)
                        .frame(width: geo.size.width * fillFraction)
                }
            }
            .frame(height: 5)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

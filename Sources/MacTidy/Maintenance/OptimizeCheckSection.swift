// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// Asks Mole what an optimization would change. MacTidy only ever does the dry run.
struct OptimizeCheckSection: View {
    let model: MaintenanceModel

    var body: some View {
        Section {
            HStack(spacing: 12) {
                IconTile(symbol: "checklist", color: .pink, size: 36)
                VStack(alignment: .leading) {
                    Text("Check what needs doing").font(.headline)
                    Text(summary).font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                if model.isChecking { ProgressView().controlSize(.small) }
                Button("Check") { Task { await model.runCheck() } }.disabled(model.isChecking)
            }
            .padding(.vertical, 8)
            if let error = model.checkError { ErrorBanner(message: error) }
            if let check = model.check {
                group(check, .worthDoing, open: true)
                group(check, .notAvailable, open: false)
                group(check, .fine, open: false)
            }
        } footer: {
            Text("This is what Mole would do, in its own words. Nothing was changed. To fix something, use the tasks below.").font(.callout).foregroundStyle(.secondary)
        }
    }

    private var summary: String {
        guard let check = model.check else { return String(localized: "Look over about twenty system checks. Nothing is changed.") }
        return String(localized: "Checked \(check.date.formatted(.relative(presentation: .named))). \(check.sections(.worthDoing).count) worth doing.")
    }

    @ViewBuilder private func group(_ check: OptimizeCheck, _ verdict: OptimizeCheck.Verdict, open: Bool) -> some View {
        let sections = check.sections(verdict)
        if !sections.isEmpty { CheckGroup(verdict: verdict, sections: sections, isExpanded: open) }
    }
}

private struct CheckGroup: View {
    let verdict: OptimizeCheck.Verdict
    let sections: [OptimizeCheck.Section]
    @State var isExpanded: Bool

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            ForEach(sections) { section in
                VStack(alignment: .leading) {
                    Text(section.title)
                    ForEach(section.lines, id: \.self) { Text($0).font(.callout).foregroundStyle(.secondary) }
                }
            }
        } label: {
            Label("\(verdict.title) (\(sections.count))", systemImage: verdict.symbol).foregroundStyle(verdict.color)
        }
    }
}

private extension OptimizeCheck.Verdict {
    var title: String {
        switch self {
        case .fine: String(localized: "Fine")
        case .worthDoing: String(localized: "Worth doing")
        case .notAvailable: String(localized: "Not available")
        }
    }
    var symbol: String {
        switch self {
        case .fine: "checkmark.circle"
        case .worthDoing: "exclamationmark.circle"
        case .notAvailable: "minus.circle"
        }
    }
    var color: Color {
        switch self {
        case .worthDoing: .orange
        case .fine, .notAvailable: .secondary
        }
    }
}

// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// The top of a page: what it found, and the main action.
struct PageHeader<Actions: View, Content: View>: View {
    let title: String
    let message: String
    @ViewBuilder let actions: Actions
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).figure(title).lineLimit(1)
                    Text(message).foregroundStyle(.secondary).lineLimit(2)
                }
                Spacer()
                actions
            }
            content
        }
    }
}

extension PageHeader where Content == EmptyView {
    init(title: String, message: String, @ViewBuilder actions: () -> Actions) {
        self.init(title: title, message: message, actions: actions) { EmptyView() }
    }
}

/// What a page shows before it has data.
struct PageStart<Actions: View>: View {
    let page: Page
    let title: String
    let message: String
    @ViewBuilder let actions: Actions

    var body: some View {
        ContentUnavailableView {
            Label { Text(title) } icon: { Image(systemName: page.symbol).foregroundStyle(page.color) }
        } description: {
            Text(message).frame(maxWidth: 420)
        } actions: {
            // At its own width: the system view would cut long button titles.
            HStack(spacing: 8) { actions }.controlSize(.large).fixedSize()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension View {
    /// The main button of a start page: highlighted, and Return presses it.
    func startAction() -> some View { buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction) }
}

/// What a page shows while it works.
struct PageProgress: View {
    let message: String
    var cancel: (() -> Void)?

    var body: some View {
        VStack(spacing: 16) {
            FlipGrid()
            Text(message).foregroundStyle(.secondary)
            if let cancel { Button("Stop", action: cancel).keyboardShortcut(.cancelAction) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Work going on, shown as a row of tiles that turn over one after another from
/// false to true, then back: the page's colour spreading and clearing. It runs
/// only while on screen. With Reduce Motion it is the system spinner.
struct FlipGrid: View {
    var columns = 12
    var rows = 2
    @State private var step = 0
    @Environment(\.pageTint) private var tint
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if reduceMotion {
            ProgressView()
        } else {
            Grid(horizontalSpacing: 4, verticalSpacing: 4) {
                ForEach(0..<rows, id: \.self) { row in
                    GridRow {
                        ForEach(0..<columns, id: \.self) { column in
                            // Column by column, so the colour sweeps across.
                            let isOn = Self.isOn(column * rows + row, step: step, count: columns * rows)
                            FlipTile(angle: isOn ? 180 : 0, tint: tint)
                                .animation(Motion.flip, value: isOn)
                        }
                    }
                }
            }
            .task {
                while !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(90))
                    step += 1
                }
            }
            .accessibilityHidden(true)
        }
    }

    /// Tile `index` is on for `count` steps, starting at its own step, then off for `count` steps.
    static func isOn(_ index: Int, step: Int, count: Int) -> Bool {
        let cycle = count * 2
        return ((step - index) % cycle + cycle) % cycle < count
    }
}

/// One tile, outlined face down and filled face up. It picks its face from the
/// angle as it turns, so the colour appears exactly when the tile is edge on.
private struct FlipTile: View, @MainActor Animatable {
    var angle: Double
    let tint: Color

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    var body: some View {
        let faceUp = angle > 90
        let shape = RoundedRectangle(cornerRadius: 2.5, style: .continuous)
        shape.fill(faceUp ? tint : .clear)
            .overlay { shape.strokeBorder(faceUp ? tint : Color.secondary.opacity(0.45), lineWidth: 1) }
            .frame(width: 10, height: 10)
            .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
    }
}

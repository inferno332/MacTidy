// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt

/// Flat sharp-cornered secondary button matching the Editorial Broadsheet chrome.
struct LedgerOutlineButtonStyle: ButtonStyle {
    var compact: Bool = false
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let ink = Surface.ink(scheme)
        let rule = Surface.strongEdge(scheme)
        configuration.label
            .font(.system(size: compact ? 11.5 : 12.5, weight: .semibold))
            .foregroundStyle(ink.opacity(isEnabled ? 1.0 : 0.45))
            .padding(.horizontal, compact ? 10 : 14)
            .frame(height: compact ? 26 : 34)
            .background {
                if configuration.isPressed {
                    ink.opacity(0.14)
                } else if isHovered && isEnabled {
                    ink.opacity(0.07)
                } else {
                    Surface.card(scheme)
                }
            }
            .overlay {
                Rectangle()
                    .strokeBorder(rule.opacity(isEnabled ? 0.72 : 0.25), lineWidth: 1)
            }
            .contentShape(Rectangle())
            .onHover { isHovered = $0 }
    }
}

/// Solid inverted ink/paper sharp 0 pt primary CTA button with hover/press feedback.
struct LedgerPrimaryButtonStyle: ButtonStyle {
    var compact: Bool = false
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let ink = Surface.ink(scheme)
        let paper = Surface.page(scheme)
        let opacity: Double = !isEnabled ? 0.38 : configuration.isPressed ? 0.76 : isHovered ? 0.88 : 1.0
        configuration.label
            .font(.system(size: compact ? 11.5 : 13, weight: .bold))
            .foregroundStyle(paper)
            .padding(.horizontal, compact ? 12 : 18)
            .frame(height: compact ? 26 : 34)
            .background(ink.opacity(opacity))
            .contentShape(Rectangle())
            .onHover { isHovered = $0 }
    }
}

/// Subtle flat 0 pt button with no heavy border at rest (subtle hover wash + ink text)
/// for secondary row actions like Open App Store / Open App and strip icon buttons.
struct LedgerGhostButtonStyle: ButtonStyle {
    var compact: Bool = true
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        configuration.label
            .font(.system(size: compact ? 11.5 : 12.5, weight: .medium))
            .foregroundStyle((isHovered && isEnabled ? ink : muted).opacity(isEnabled ? 1.0 : 0.4))
            .padding(.horizontal, compact ? 8 : 11)
            .padding(.vertical, compact ? 5 : 7)
            .background {
                if configuration.isPressed && isEnabled {
                    ink.opacity(0.12)
                } else if isHovered && isEnabled {
                    ink.opacity(0.06)
                } else {
                    Color.clear
                }
            }
            .contentShape(Rectangle())
            .onHover { isHovered = $0 }
    }
}

/// Edge-to-edge 38 pt utility strip sitting directly below WorkshopTopNav with a 1 pt bottom ink rule.
/// Replaces stacked native macOS toolbars across functional pages.
struct LedgerPageStrip<Leading: View, Trailing: View>: View {
    @ViewBuilder let leading: Leading
    @ViewBuilder let trailing: Trailing
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 10) {
            leading
            Spacer(minLength: 10)
            trailing
        }
        .padding(.horizontal, 20)
        .frame(height: 38)
        .frame(maxWidth: .infinity)
        .background(Surface.page(scheme))
        .overlay(alignment: .bottom) {
            Rectangle().fill(Surface.edge(scheme)).frame(height: 1)
        }
    }
}

extension LedgerPageStrip where Leading == LedgerPageStripTitle {
    init(icon: ArtObject, title: String, subtitle: String? = nil, @ViewBuilder trailing: () -> Trailing) {
        self.init(leading: { LedgerPageStripTitle(icon: icon, title: title, subtitle: subtitle) }, trailing: trailing)
    }
}

extension LedgerPageStrip where Leading == LedgerPageStripTitle, Trailing == EmptyView {
    init(icon: ArtObject, title: String, subtitle: String? = nil) {
        self.init(leading: { LedgerPageStripTitle(icon: icon, title: title, subtitle: subtitle) }, trailing: { EmptyView() })
    }
}

struct LedgerPageStripTitle: View {
    let icon: ArtObject
    let title: String
    var subtitle: String? = nil
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 8) {
            PixelBadgeView(icon: icon)
                .frame(width: 17, height: 17)
            Text(title)
                .font(.system(size: 13.5, weight: .bold))
                .foregroundStyle(Surface.ink(scheme))
                .lineLimit(1)
            if let subtitle, !subtitle.isEmpty {
                Text(verbatim: "·")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Surface.muted(scheme))
                Text(subtitle)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(Surface.muted(scheme))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
        .layoutPriority(1)
    }
}

/// Crisp flat 0 pt inline search field matching Editorial Broadsheet rules.
/// Responds to ⌘F via `SearchField.focusNotification`.
struct LedgerSearchField: View {
    @Binding var text: String
    let prompt: String
    var width: CGFloat? = 216
    @FocusState private var isFocused: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let border = isFocused ? Surface.strongEdge(scheme) : Surface.strongEdge(scheme).opacity(0.45)

        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(isFocused ? ink : muted)
            TextField(prompt, text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .foregroundStyle(ink)
                .focused($isFocused)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(muted)
                        .frame(width: 16, height: 16)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear")
            }
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: width == nil ? .infinity : nil)
        .frame(width: width, height: 26)
        .background(Surface.card(scheme))
        .overlay { Rectangle().strokeBorder(border, lineWidth: 1) }
        .onReceive(NotificationCenter.default.publisher(for: SearchField.focusNotification)) { _ in
            isFocused = true
        }
    }
}

/// Crisp flat 0 pt horizontal segmented control (1 pt outer rule, 1 pt vertical dividers, inverted active cell).
struct LedgerSegmentedControl<T: Hashable>: View {
    struct Option: Identifiable {
        let value: T
        let label: String
        var symbol: String? = nil
        var id: T { value }
    }

    @Binding var selection: T
    let options: [Option]
    var compact: Bool = true
    @Environment(\.colorScheme) private var scheme

    init(selection: Binding<T>, options: [Option], compact: Bool = true) {
        self._selection = selection
        self.options = options
        self.compact = compact
    }

    init(selection: Binding<T>, options: [(T, String)], compact: Bool = true) {
        self._selection = selection
        self.options = options.map { Option(value: $0.0, label: $0.1) }
        self.compact = compact
    }

    var body: some View {
        let rule = Surface.edge(scheme)
        let border = Surface.strongEdge(scheme).opacity(0.68)

        HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.element.id) { index, option in
                if index > 0 {
                    Rectangle().fill(rule).frame(width: 1)
                }
                SegmentCell(option: option, isSelected: selection == option.value, compact: compact) {
                    selection = option.value
                }
            }
        }
        .frame(height: compact ? 26 : 30)
        .background(Surface.card(scheme))
        .overlay { Rectangle().strokeBorder(border, lineWidth: 1) }
        .fixedSize()
    }

    private struct SegmentCell: View {
        let option: Option
        let isSelected: Bool
        let compact: Bool
        let action: () -> Void
        @State private var isHovered = false
        @Environment(\.colorScheme) private var scheme

        var body: some View {
            let ink = Surface.ink(scheme)
            let paper = Surface.page(scheme)
            let muted = Surface.muted(scheme)

            Button(action: action) {
                HStack(spacing: 4) {
                    if let symbol = option.symbol {
                        Image(systemName: symbol)
                            .font(.system(size: compact ? 10.5 : 11.5, weight: .semibold))
                    }
                    if !option.label.isEmpty {
                        Text(option.label)
                            .font(.system(size: compact ? 11.5 : 12, weight: isSelected ? .bold : .medium))
                            .lineLimit(1)
                    }
                }
                .foregroundStyle(isSelected ? paper : (isHovered ? ink : muted))
                .padding(.horizontal, compact ? 9 : 11)
                .frame(maxHeight: .infinity)
                .background {
                    if isSelected {
                        ink
                    } else if isHovered {
                        ink.opacity(0.06)
                    } else {
                        Color.clear
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(FocusablePlainButtonStyle())
            .onHover { isHovered = $0 }
            .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
    }
}

/// Preserves macOS keyboard focus rings while keeping a completely flat custom label.
struct FocusablePlainButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
    }
}

/// Crisp flat 0 pt rectangular on/off toggle (34×18 pt, calm sage active fill, square thumb).
struct LedgerToggle: View {
    let label: String
    @Binding var isOn: Bool
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let active = Surface.ok(scheme)
        let activeThumb = Surface.warnText(scheme)
        let muted = Surface.muted(scheme)
        let border = isOn ? active : Surface.strongEdge(scheme).opacity(isHovered ? 0.9 : 0.65)

        Button {
            isOn.toggle()
        } label: {
            HStack(spacing: 0) {
                if isOn { Spacer(minLength: 0) }
                Rectangle()
                    .fill(isOn ? activeThumb : muted)
                    .frame(width: 12, height: 12)
                if !isOn { Spacer(minLength: 0) }
            }
            .padding(3)
            .frame(width: 34, height: 18)
            .background(isOn ? active : Surface.card(scheme))
            .overlay { Rectangle().strokeBorder(border, lineWidth: 1) }
            .opacity(isEnabled ? 1.0 : 0.42)
            .contentShape(Rectangle())
        }
        .buttonStyle(FocusablePlainButtonStyle())
        .onHover { isHovered = $0 }
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? Text("On") : Text("Off"))
        .accessibilityAddTraits(.isButton)
    }
}

/// Crisp flat 0 pt borderless menu styled with a 1 pt ink rule and downward chevron.
/// Padding and chevron live strictly inside the `Menu` label so the entire control opens the menu.
struct LedgerMenuButton<Content: View>: View {
    let title: String
    var systemImage: String? = nil
    var compact: Bool = true
    @ViewBuilder let content: Content
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let ink = Surface.ink(scheme)
        let rule = Surface.strongEdge(scheme)

        Menu {
            content
        } label: {
            HStack(spacing: 6) {
                if let systemImage {
                    Label(title, systemImage: systemImage)
                        .font(.system(size: compact ? 11.5 : 12.5, weight: .semibold))
                        .lineLimit(1)
                } else {
                    Text(title)
                        .font(.system(size: compact ? 11.5 : 12.5, weight: .semibold))
                        .lineLimit(1)
                }
                Image(systemName: "chevron.down")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundStyle(ink.opacity(isEnabled ? 0.78 : 0.35))
            }
            .foregroundStyle(ink)
            .padding(.leading, compact ? 10 : 14)
            .padding(.trailing, compact ? 9 : 11)
            .frame(height: compact ? 26 : 34)
            .background(isHovered && isEnabled ? ink.opacity(0.07) : Surface.card(scheme))
            .overlay {
                Rectangle().strokeBorder(rule.opacity(isEnabled ? 0.72 : 0.25), lineWidth: 1)
            }
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(FocusablePlainButtonStyle())
        .menuIndicator(.hidden)
        .fixedSize()
        .opacity(isEnabled ? 1.0 : 0.45)
        .onHover { isHovered = $0 }
    }
}

/// Compact editorial refresh button for inline `LedgerPageStrip` bars.
struct LedgerRefreshButton: View {
    let title: String
    var isEnabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "arrow.clockwise")
                .font(.system(size: 11.5, weight: .semibold))
                .frame(width: 14, height: 14)
        }
        .ledgerGhostButton(compact: true)
        .frame(height: 26)
        .disabled(!isEnabled)
        .help("\(title) (⌘R)")
        .accessibilityLabel(title)
    }
}

/// Crisp flat 0 pt square checkbox used in full-bleed selectable rows.
struct LedgerCheckbox: View {
    @Binding var isChecked: Bool
    var label: String = ""
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let ink = Surface.ink(scheme)
        let paper = Surface.page(scheme)
        let border = isChecked ? ink : Surface.strongEdge(scheme).opacity(isHovered && isEnabled ? 0.95 : 0.68)

        Button {
            isChecked.toggle()
        } label: {
            ZStack {
                Rectangle()
                    .fill(isChecked ? ink : (isHovered && isEnabled ? ink.opacity(0.08) : Surface.card(scheme)))
                Rectangle()
                    .strokeBorder(border, lineWidth: 1)
                if isChecked {
                    Image(systemName: "checkmark")
                        .font(.system(size: 9.5, weight: .black))
                        .foregroundStyle(paper)
                }
            }
            .frame(width: 16, height: 16)
            .opacity(isEnabled ? 1.0 : 0.4)
            .contentShape(Rectangle())
        }
        .buttonStyle(FocusablePlainButtonStyle())
        .onHover { isHovered = $0 }
        .accessibilityLabel(label.isEmpty ? Text("Select") : Text(label))
        .accessibilityValue(isChecked ? Text("Checked") : Text("Unchecked"))
        .accessibilityAddTraits(.isButton)
    }
}

/// Editorial uppercase monospace section header with a crisp 1.5 pt bottom ink rule.
struct LedgerSectionHeader: View {
    let title: String
    var detail: String? = nil
    var horizontalPadding: CGFloat = 0
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title.uppercased())
                .font(.system(size: 10.5, weight: .heavy, design: .monospaced))
                .tracking(0.8)
                .foregroundStyle(Surface.ink(scheme))
            Spacer(minLength: 8)
            if let detail {
                Text(detail)
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(Surface.muted(scheme))
            }
        }
        .padding(.horizontal, horizontalPadding)
        .padding(.top, 14)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Surface.strongEdge(scheme)).frame(height: 1.5)
        }
    }
}

/// Constrains wide functional list pages into a calm, balanced editorial reading column.
struct LedgerColumn<Content: View>: View {
    var maxWidth: CGFloat = 960
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .frame(maxWidth: maxWidth, alignment: .leading)
            .padding(.horizontal, 28)
            .padding(.vertical, 22)
            .frame(maxWidth: .infinity, alignment: .center)
        }
    }
}

extension View {
    /// Applies the flat Editorial Broadsheet outline style to buttons.
    func ledgerButton(compact: Bool = true) -> some View {
        buttonStyle(LedgerOutlineButtonStyle(compact: compact))
    }

    /// Applies the solid inverted ink/paper primary CTA style to buttons.
    func ledgerPrimaryButton(compact: Bool = false) -> some View {
        buttonStyle(LedgerPrimaryButtonStyle(compact: compact))
    }

    /// Applies the subtle borderless-at-rest ghost style to secondary buttons.
    func ledgerGhostButton(compact: Bool = true) -> some View {
        buttonStyle(LedgerGhostButtonStyle(compact: compact))
    }
}

// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

/// Tactile warm-paper secondary button with soft rounded corners and a subtle bottom press rim.
struct LedgerOutlineButtonStyle: ButtonStyle {
    var compact: Bool = false
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let ink = Surface.ink(scheme)
        let rule = Surface.strongEdge(scheme)
        let shape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
        let pressed = configuration.isPressed && isEnabled

        configuration.label
            .font(.system(size: compact ? 11.5 : 12.5, weight: .semibold))
            .foregroundStyle(ink.opacity(isEnabled ? 1.0 : 0.45))
            .padding(.horizontal, compact ? 10 : 14)
            .frame(height: compact ? 26 : 34)
            .background {
                ZStack {
                    if !pressed && isEnabled {
                        shape.fill(Surface.rim(scheme)).offset(y: 1)
                    }
                    shape.fill(
                        pressed ? ink.opacity(0.12)
                        : (isHovered && isEnabled ? ink.opacity(0.06) : Surface.card(scheme))
                    )
                }
            }
            .overlay {
                shape.strokeBorder(rule.opacity(isEnabled ? (isHovered ? 0.65 : 0.45) : 0.22), lineWidth: 1)
            }
            .offset(y: pressed ? 0.5 : 0)
            .contentShape(shape)
            .onHover { isHovered = $0 }
    }
}

/// Solid inverted ink/paper rounded primary CTA button with tactile bottom rim and press sink.
struct LedgerPrimaryButtonStyle: ButtonStyle {
    var compact: Bool = false
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let ink = Surface.ink(scheme)
        let paper = Surface.page(scheme)
        let shape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
        let pressed = configuration.isPressed && isEnabled
        let opacity: Double = !isEnabled ? 0.38 : pressed ? 0.80 : isHovered ? 0.90 : 1.0

        configuration.label
            .font(.system(size: compact ? 11.5 : 13, weight: .bold))
            .foregroundStyle(paper)
            .padding(.horizontal, compact ? 12 : 18)
            .frame(height: compact ? 26 : 34)
            .background {
                ZStack {
                    if !pressed && isEnabled {
                        shape.fill(Color.black.opacity(scheme == .dark ? 0.45 : 0.20)).offset(y: 1)
                    }
                    shape.fill(ink.opacity(opacity))
                }
            }
            .offset(y: pressed ? 0.5 : 0)
            .contentShape(shape)
            .onHover { isHovered = $0 }
    }
}

/// Subtle rounded button with no heavy border at rest (warm hover wash + ink text)
/// for secondary row actions like Open App Store / Open App and strip icon buttons.
struct LedgerGhostButtonStyle: ButtonStyle {
    var compact: Bool = true
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let shape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)

        configuration.label
            .font(.system(size: compact ? 11.5 : 12.5, weight: .medium))
            .foregroundStyle((isHovered && isEnabled ? ink : muted).opacity(isEnabled ? 1.0 : 0.4))
            .padding(.horizontal, compact ? 8 : 11)
            .padding(.vertical, compact ? 5 : 7)
            .background {
                shape.fill(
                    configuration.isPressed && isEnabled ? ink.opacity(0.12)
                    : (isHovered && isEnabled ? ink.opacity(0.065) : Color.clear)
                )
            }
            .contentShape(shape)
            .onHover { isHovered = $0 }
    }
}

/// Edge-to-edge 44 pt utility strip sitting directly below WorkshopTopNav with calm open spacing.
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
        .padding(.horizontal, 24)
        .frame(height: 44)
        .frame(maxWidth: .infinity)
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
    @Environment(\.pageTint) private var pageTint

    var body: some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(pageTint)
                .frame(width: 3, height: 14)
            if let subtitle, !subtitle.isEmpty {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        titleText
                        Text(verbatim: "·")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(Surface.muted(scheme))
                        Text(subtitle)
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(Surface.muted(scheme))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    titleText
                }
            } else {
                titleText
            }
        }
        .layoutPriority(1)
    }

    private var titleText: some View {
        Text(title)
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(Surface.ink(scheme))
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
    }
}

/// Crisp rounded inline search field with subtle page-accent focus border.
/// Responds to ⌘F via `SearchField.focusNotification`.
struct LedgerSearchField: View {
    @Binding var text: String
    let prompt: String
    var width: CGFloat? = 216
    @FocusState private var isFocused: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.pageTint) private var pageTint

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let shape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
        let border = isFocused ? pageTint : Surface.strongEdge(scheme).opacity(0.38)

        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(isFocused ? pageTint : muted)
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
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(muted)
                        .frame(width: 22, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, -4)
                .accessibilityLabel("Clear")
            }
        }
        .padding(.horizontal, 9)
        .frame(maxWidth: width == nil ? .infinity : nil)
        .frame(width: width, height: 26)
        .background(Surface.card(scheme), in: shape)
        .overlay { shape.strokeBorder(border, lineWidth: isFocused ? 1.5 : 1) }
        .onReceive(NotificationCenter.default.publisher(for: SearchField.focusNotification)) { _ in
            isFocused = true
        }
    }
}

/// A label that turns bold when selected but always keeps the width of the bold text,
/// so choosing it never moves the controls beside it.
struct SteadyLabel: View {
    let text: String
    let size: CGFloat
    let isSelected: Bool

    var body: some View {
        ZStack {
            Text(text).font(.system(size: size, weight: .bold)).hidden()
            Text(text).font(.system(size: size, weight: isSelected ? .bold : .medium))
        }
        .lineLimit(1)
    }
}

/// Tactile rounded segmented control: recessed 5 pt track with a crisp 3.5 pt raised active pill.
struct LedgerSegmentedControl<T: Hashable>: View {
    struct Option: Identifiable {
        let value: T
        let label: String
        var symbol: String? = nil
        var badge: String? = nil
        var id: T { value }
    }

    @Binding var selection: T
    let options: [Option]
    var compact: Bool = true
    @Namespace private var segments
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
        let outerShape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
        let border = Surface.strongEdge(scheme).opacity(0.38)

        HStack(spacing: 2) {
            ForEach(options) { option in
                SegmentCell(option: option, isSelected: selection == option.value, compact: compact) {
                    selection = option.value
                }
                .matchedGeometryEffect(id: option.value, in: segments)
            }
        }
        // One pill behind all the segments, so it slides to the chosen one.
        .background {
            if options.contains(where: { $0.value == selection }) {
                RoundedRectangle(cornerRadius: Radius.badge, style: .continuous)
                    .fill(Surface.ink(scheme))
                    .matchedGeometryEffect(id: selection, in: segments, isSource: false)
            }
        }
        .movement(Motion.press, value: selection)
        .padding(2)
        .frame(height: compact ? 26 : 30)
        .background(Surface.tabRail(scheme).opacity(scheme == .dark ? 0.9 : 0.72), in: outerShape)
        .overlay { outerShape.strokeBorder(border, lineWidth: 1) }
        .fixedSize()
        // Keeps a label set on the control off the segments, which have their own names.
        .accessibilityElement(children: .contain)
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
            let pillShape = RoundedRectangle(cornerRadius: Radius.badge, style: .continuous)

            Button(action: action) {
                HStack(spacing: 4) {
                    if let symbol = option.symbol {
                        Image(systemName: symbol)
                            .font(.system(size: compact ? 10.5 : 11.5, weight: .semibold))
                    }
                    if !option.label.isEmpty {
                        SteadyLabel(text: option.label, size: compact ? 11.5 : 12, isSelected: isSelected)
                    }
                    if let badge = option.badge, !badge.isEmpty {
                        Text(badge)
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(isSelected ? paper : muted)
                            .padding(.horizontal, 4.5)
                            .padding(.vertical, 1)
                            .background(
                                isSelected ? paper.opacity(0.18) : ink.opacity(0.08),
                                in: RoundedRectangle(cornerRadius: 3, style: .continuous)
                            )
                    }
                }
                .foregroundStyle(isSelected ? paper : (isHovered ? ink : muted))
                .padding(.horizontal, compact ? 9 : 11)
                .frame(maxHeight: .infinity)
                .background {
                    if isHovered && !isSelected {
                        pillShape.fill(ink.opacity(0.07))
                    }
                }
                .contentShape(pillShape)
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

/// Tactile rounded on/off toggle (36×20 pt, calm sage active fill, sliding 3.5 pt thumb).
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
        // Off, the track is a groove in the paper, so it still reads as a switch.
        let groove = Surface.ink(scheme).opacity(isHovered ? 0.13 : 0.09)
        let border = isOn ? active : Surface.strongEdge(scheme)
        let trackShape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
        let thumbShape = RoundedRectangle(cornerRadius: Radius.badge, style: .continuous)

        Button {
            withMotion(Motion.press) {
                isOn.toggle()
            }
        } label: {
            HStack(spacing: 0) {
                if isOn { Spacer(minLength: 0) }
                thumbShape
                    .fill(isOn ? activeThumb : muted)
                    .frame(width: 14, height: 14)
                if !isOn { Spacer(minLength: 0) }
            }
            .padding(3)
            .frame(width: 36, height: 20)
            .background(isOn ? active : groove, in: trackShape)
            .overlay { trackShape.strokeBorder(border, lineWidth: 1) }
            .opacity(isEnabled ? 1.0 : 0.42)
            .contentShape(trackShape)
        }
        .buttonStyle(FocusablePlainButtonStyle())
        .onHover { isHovered = $0 }
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? Text("On") : Text("Off"))
        .accessibilityAddTraits(.isButton)
    }
}

/// Crisp rounded borderless menu styled with a warm paper fill, 1 pt border, and downward chevron.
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
        let shape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)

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
                    .accessibilityHidden(true)
            }
            .foregroundStyle(ink)
            .padding(.leading, compact ? 10 : 14)
            .padding(.trailing, compact ? 9 : 11)
            .frame(height: compact ? 26 : 34)
            .background {
                ZStack {
                    if isEnabled {
                        shape.fill(Surface.rim(scheme)).offset(y: 1)
                    }
                    shape.fill(isHovered && isEnabled ? ink.opacity(0.065) : Surface.card(scheme))
                }
            }
            .overlay {
                shape.strokeBorder(rule.opacity(isEnabled ? (isHovered ? 0.65 : 0.45) : 0.22), lineWidth: 1)
            }
            .contentShape(shape)
        }
        .accessibilityLabel(title)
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

/// Tactile rounded square checkbox (3.5 pt) tinted with the active page accent when checked.
/// Supports both binary bindings and tri-state (`GroupSelection`: `.none`, `.some`, `.all`).
struct LedgerCheckbox: View {
    private let state: GroupSelection
    private let label: String
    private let action: () -> Void
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.pageTint) private var pageTint

    init(isChecked: Binding<Bool>, label: String = "") {
        self.state = isChecked.wrappedValue ? .all : .none
        self.label = label
        self.action = { isChecked.wrappedValue.toggle() }
    }

    init(state: GroupSelection, label: String = "", action: @escaping () -> Void) {
        self.state = state
        self.label = label
        self.action = action
    }

    var body: some View {
        let ink = Surface.ink(scheme)
        let isFilled = state != .none
        let activeFill = pageTint
        let checkColor = scheme == .dark ? Surface.page(scheme) : Color(red: 0.98, green: 0.96, blue: 0.92)
        let border = isFilled ? activeFill : Surface.strongEdge(scheme).opacity(isHovered && isEnabled ? 0.85 : 0.48)
        let shape = RoundedRectangle(cornerRadius: Radius.badge, style: .continuous)

        Button {
            withMotion(Motion.press) {
                action()
            }
        } label: {
            ZStack {
                shape.fill(isFilled ? activeFill : (isHovered && isEnabled ? ink.opacity(0.08) : Surface.card(scheme)))
                shape.strokeBorder(border, lineWidth: 1)
                if state == .all {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .black))
                        .foregroundStyle(checkColor)
                } else if state == .some {
                    Image(systemName: "minus")
                        .font(.system(size: 10, weight: .black))
                        .foregroundStyle(checkColor)
                }
            }
            .frame(width: 16, height: 16)
            .opacity(isEnabled ? 1.0 : 0.4)
            .contentShape(shape)
        }
        .buttonStyle(FocusablePlainButtonStyle())
        .onHover { isHovered = $0 }
        .accessibilityLabel(label.isEmpty ? Text("Select") : Text(label))
        .accessibilityValue(state == .all ? Text("Checked") : Text("Unchecked"))
        .accessibilityAddTraits(.isButton)
    }
}

/// Calm section header with a leading page-accent bar and subtle borderless count pill.
struct LedgerSectionHeader: View {
    let title: String
    var detail: String? = nil
    var horizontalPadding: CGFloat = 0
    @Environment(\.colorScheme) private var scheme
    @Environment(\.pageTint) private var pageTint

    var body: some View {
        let badgeShape = RoundedRectangle(cornerRadius: Radius.badge, style: .continuous)

        HStack(alignment: .center, spacing: 8) {
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(pageTint)
                .frame(width: 3, height: 12)
            Text(title)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Surface.muted(scheme))
            Spacer(minLength: 8)
            if let detail {
                Text(detail)
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(Surface.muted(scheme))
                    .padding(.horizontal, 6.5)
                    .padding(.vertical, 2)
                    .background(Surface.card(scheme), in: badgeShape)
            }
        }
        .padding(.horizontal, horizontalPadding)
        .padding(.top, 16)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Inline switcher shared across the 2 grouped Apps sub-pages (`Installed` and `Updates`),
/// paired with a calm monospaced status subtitle at identical leading coordinates for zero layout jump.
struct AppsSubPicker: View {
    @Binding var page: Page
    let updatesCount: Int
    var subtitle: String? = nil
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let picker = LedgerSegmentedControl(
            selection: $page,
            options: [
                .init(value: Page.apps, label: String(localized: "Installed")),
                .init(
                    value: Page.updates,
                    label: Page.updates.title,
                    badge: updatesCount > 0 ? "\(updatesCount)" : nil
                ),
            ]
        )

        if let subtitle, !subtitle.isEmpty {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    picker
                    Text(subtitle)
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(Surface.muted(scheme))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
                picker
            }
        } else {
            picker
        }
    }
}

/// Inline switcher shared across the 3 grouped System sub-pages (`Startup Items`, `Maintenance`, `Tools`).
struct SystemSubPicker: View {
    @Binding var page: Page

    var body: some View {
        LedgerSegmentedControl(
            selection: $page,
            options: [
                (Page.startup, Page.startup.title),
                (Page.maintenance, Page.maintenance.title),
                (Page.tools, Page.tools.title),
            ]
        )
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

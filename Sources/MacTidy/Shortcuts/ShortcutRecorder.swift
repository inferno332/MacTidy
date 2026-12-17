// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

/// A field that takes the next key combination typed into it. Esc cancels.
struct ShortcutRecorder: NSViewRepresentable {
    /// What the shortcut does, for VoiceOver.
    let title: String
    let shortcut: KeyShortcut?
    let onRecord: (KeyShortcut) -> Void

    func makeNSView(context: Context) -> RecorderView {
        let view = RecorderView()
        view.setAccessibilityElement(true)
        view.setAccessibilityRole(.button)
        return view
    }

    func updateNSView(_ view: RecorderView, context: Context) {
        view.setAccessibilityLabel(title)
        view.shortcut = shortcut
        view.onRecord = onRecord
    }

    final class RecorderView: NSView {
        var shortcut: KeyShortcut? { didSet { needsDisplay = true } }
        var onRecord: (KeyShortcut) -> Void = { _ in }
        private var isRecording = false { didSet { needsDisplay = true } }

        override var acceptsFirstResponder: Bool { true }
        override var intrinsicContentSize: NSSize { NSSize(width: 130, height: 22) }
        override func mouseDown(with event: NSEvent) { startRecording() }
        override func accessibilityPerformPress() -> Bool { startRecording(); return true }
        override func accessibilityValue() -> Any? { text }

        private func startRecording() {
            window?.makeFirstResponder(self)
            isRecording = true
        }

        private var text: String {
            isRecording ? String(localized: "Type shortcut") : shortcut?.display ?? String(localized: "Record Shortcut")
        }

        override func resignFirstResponder() -> Bool { isRecording = false; return super.resignFirstResponder() }

        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            guard isRecording else { return false }
            keyDown(with: event)
            return true
        }

        override func keyDown(with event: NSEvent) {
            guard isRecording else { return super.keyDown(with: event) }
            if event.keyCode == 53 { isRecording = false; return }
            let flags = event.modifierFlags
            var modifiers: UInt32 = 0
            if flags.contains(.command) { modifiers |= KeyShortcut.command }
            if flags.contains(.shift) { modifiers |= KeyShortcut.shift }
            if flags.contains(.option) { modifiers |= KeyShortcut.option }
            if flags.contains(.control) { modifiers |= KeyShortcut.control }
            isRecording = false
            onRecord(KeyShortcut(keyCode: UInt32(event.keyCode), modifiers: modifiers, key: event.charactersIgnoringModifiers ?? "?"))
        }

        override func draw(_ dirtyRect: NSRect) {
            let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 5, yRadius: 5)
            (isRecording ? NSColor.controlAccentColor.withAlphaComponent(0.15) : .quaternaryLabelColor).setFill()
            path.fill()
            let attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
                .foregroundColor: shortcut == nil && !isRecording ? NSColor.secondaryLabelColor : NSColor.labelColor,
            ]
            let size = text.size(withAttributes: attributes)
            text.draw(at: NSPoint(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2), withAttributes: attributes)
        }
    }
}

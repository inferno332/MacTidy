// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI

/// A file's Finder icon, or a symbol when there is no file to show.
struct AppIcon: View {
    let url: URL?
    let fallback: String
    var size: CGFloat = 32

    var body: some View {
        Group {
            if let url {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable()
            } else {
                Image(systemName: fallback).font(.system(size: size * 0.7)).foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

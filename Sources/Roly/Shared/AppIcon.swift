// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI

/// Bounded, thread-safe rasterized icon cache. Icons are fetched from `NSWorkspace` and rasterized
/// into concrete 64×64 `@2x` `CGImage`s strictly off the main thread so SwiftUI never triggers
/// synchronous `IconServices` XPC (`NSISIconImageRepGetCGImage`) during layout or scrolling.
final class AppIconStore: @unchecked Sendable {
    static let shared = AppIconStore()
    private let cache: NSCache<NSString, CGImage> = {
        let store = NSCache<NSString, CGImage>()
        store.countLimit = 320
        return store
    }()
    private let lock = NSLock()
    private var inflight: [String: Task<CGImage?, Never>] = [:]

    /// Fast lock-free synchronous lookup; returns `nil` on cold miss without blocking the main thread.
    func cached(forPath path: String) -> CGImage? {
        cache.object(forKey: path as NSString)
    }

    /// Loads and rasterizes the Finder icon off the main thread, deduplicating concurrent requests.
    func load(forPath path: String) async -> CGImage? {
        if let hit = cache.object(forKey: path as NSString) { return hit }
        let task: Task<CGImage?, Never> = lock.withLock {
            if let existing = inflight[path] { return existing }
            let created = Task.detached(priority: .userInitiated) { [cache] () -> CGImage? in
                let nsImage = NSWorkspace.shared.icon(forFile: path)
                var rect = NSRect(x: 0, y: 0, width: 64, height: 64)
                guard let cg = nsImage.cgImage(forProposedRect: &rect, context: nil, hints: nil) else {
                    return nil
                }
                cache.setObject(cg, forKey: path as NSString)
                return cg
            }
            inflight[path] = created
            return created
        }
        let result = await task.value
        lock.withLock { _ = inflight.removeValue(forKey: path) }
        return result
    }

    /// Pre-warms concrete icons in bounded background concurrency so scrolling feels instant.
    func prewarm(_ paths: [String]) {
        var unique: [String] = []
        var seen: Set<String> = []
        for path in paths where seen.insert(path).inserted {
            if cache.object(forKey: path as NSString) == nil { unique.append(path) }
        }
        guard !unique.isEmpty else { return }
        Task.detached(priority: .utility) {
            await withTaskGroup(of: Void.self) { group in
                let limit = 6
                var next = 0
                for _ in 0..<min(limit, unique.count) {
                    let path = unique[next]; next += 1
                    group.addTask { _ = await self.load(forPath: path) }
                }
                while await group.next() != nil, next < unique.count {
                    let path = unique[next]; next += 1
                    group.addTask { _ = await self.load(forPath: path) }
                }
            }
        }
    }
}

/// A file's Finder icon loaded and rasterized off the main thread, or a symbol fallback.
struct AppIcon: View {
    let url: URL?
    let fallback: String
    var size: CGFloat = 32
    @State private var loaded: (path: String, image: CGImage)?

    var body: some View {
        let path = url?.path
        let image = path.flatMap { p in
            (loaded?.path == p ? loaded?.image : nil) ?? AppIconStore.shared.cached(forPath: p)
        }
        Group {
            if let image {
                Image(decorative: image, scale: 2).resizable()
            } else {
                Image(systemName: fallback).font(.system(size: size * 0.7)).foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
        .task(id: path) {
            guard let path else { return }
            if let hit = AppIconStore.shared.cached(forPath: path) {
                if loaded?.path != path { loaded = (path, hit) }
                return
            }
            if let cg = await AppIconStore.shared.load(forPath: path), !Task.isCancelled {
                loaded = (path, cg)
            }
        }
    }
}

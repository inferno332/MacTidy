// SPDX-License-Identifier: GPL-3.0-or-later
import CoreServices
import Foundation

/// Calls back on the main queue when something changes inside the folders. Uses FSEvents, so nothing is polled.
public final class FolderWatcher {
    private final class Callback { let run: () -> Void; init(_ run: @escaping () -> Void) { self.run = run } }
    private let stream: FSEventStreamRef

    public init?(_ folders: [URL], latency: TimeInterval = 2, onChange: @escaping () -> Void) {
        // The stream owns the callback and releases it once it is gone.
        var context = FSEventStreamContext(
            version: 0, info: Unmanaged.passRetained(Callback(onChange)).toOpaque(), retain: nil,
            release: { if let info = $0 { Unmanaged<Callback>.fromOpaque(info).release() } }, copyDescription: nil)
        guard let stream = FSEventStreamCreate(
            nil, { _, info, _, _, _, _ in if let info { Unmanaged<Callback>.fromOpaque(info).takeUnretainedValue().run() } },
            &context, folders.map(\.path) as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow), latency,
            FSEventStreamCreateFlags(kFSEventStreamCreateFlagNone)) else { return nil }
        self.stream = stream
        FSEventStreamSetDispatchQueue(stream, .main)
        FSEventStreamStart(stream)
    }

    deinit {
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
    }
}

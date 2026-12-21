// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Finds a process that has kept more than one core busy for five minutes.
/// It compares the processor time used between looks, so looks may be seconds
/// or an hour apart and it needs no timer of its own.
public struct SustainedCPU: Sendable {
    static let limit: Duration = .seconds(300)
    /// Shorter steps would let one quiet second end the count.
    static let step: Duration = .seconds(30)

    private struct Track {
        let started: UInt64
        var busy: UInt64
        var seen: ContinuousClock.Instant
        /// When the load went over one core. Nil while it is below.
        var since: ContinuousClock.Instant?
    }
    private var tracks: [Int32: Track] = [:]

    public init() {}

    /// The name of the process that has been busy longest, or nil when none has for long enough.
    /// Processes of other users are left out: macOS does not tell their processor time.
    public mutating func add(_ processes: [RunningProcess], now: ContinuousClock.Instant = .now) -> String? {
        let before = tracks
        tracks = [:]
        var longest: (name: String, since: ContinuousClock.Instant)?
        for process in processes {
            guard let busy = process.cpuTime, let started = process.started else { continue }
            let track = Self.advance(before[process.pid], busy: busy, started: started, now: now)
            tracks[process.pid] = track
            guard let since = track.since, since.duration(to: now) >= Self.limit else { continue }
            if longest.map({ since < $0.since }) ?? true { longest = (process.name, since) }
        }
        return longest?.name
    }

    private static func advance(_ old: Track?, busy: UInt64, started: UInt64, now: ContinuousClock.Instant) -> Track {
        guard var track = old, track.started == started, busy >= track.busy else {
            return Track(started: started, busy: busy, seen: now)
        }
        let gap = track.seen.duration(to: now)
        guard gap >= step else { return track }
        let isBusy = Double(busy - track.busy) / 1e9 > gap / .seconds(1)
        track.since = isBusy ? track.since ?? track.seen : nil
        track.busy = busy
        track.seen = now
        return track
    }
}

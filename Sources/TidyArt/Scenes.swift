// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// One thing a scene shows from real data: a pile, a package, a container, a machine.
public struct SceneItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let detail: String
    /// Its size against the largest shown, 0...1. Drawn sizes follow it, never a made-up number.
    public let weight: Double
    /// 0 not selected, 0.5 partly, 1 selected.
    public let selected: Double
    /// A second real reading where a scene needs one (memory for a machine; 1 for a folder).
    public let extra: Double

    public init(id: String, title: String, detail: String, weight: Double, selected: Double = 0, extra: Double = 0) {
        self.id = id; self.title = title; self.detail = detail
        self.weight = min(max(weight, 0), 1); self.selected = selected; self.extra = extra
    }
}

extension [SceneItem] {
    /// The largest items that fit in `span` at `slot` apiece, kept in their given order.
    func fitting(_ span: CGFloat, slot: CGFloat) -> [SceneItem] {
        let room = Swift.max(Int(span / slot), 1)
        guard count > room else { return self }
        let kept = Set(sorted { $0.weight > $1.weight }.prefix(room).map(\.id))
        return filter { kept.contains($0.id) }
    }
}

/// Shared frame for the public scenes: the stage, real readings that animate, and taps on items.
struct SceneFrame: View {
    let readings: Readings
    let live: Bool
    var hit: ((CGPoint, CGFloat) -> String?)?
    var tap: ((String) -> Void)?
    let draw: (Pen, CGFloat, Readings, Double) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            StageView(readings: readings, live: live && !reduceMotion, draw: draw)
                .animation(reduceMotion ? nil : .smooth(duration: 0.7), value: readings)
                .contentShape(Rectangle())
                .onTapGesture(coordinateSpace: .local) { point in
                    let scale = proxy.size.height / Stage.height
                    if let tap, let id = hit?(CGPoint(x: point.x / scale, y: point.y / scale), proxy.size.width / scale) { tap(id) }
                }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Overview: the maintenance office

/// The Overview's office: Roly at the desk watching three instruments that read the Mac.
/// The dial is CPU, the jar is memory, the stack of crates is the disk. Values are 0...100.
public struct OfficeScene: View {
    public enum Health: Sendable { case fine, advice, serious, unknown }
    let cpu: Double, memory: Double, disk: Double
    let labels: [(String, String)]
    let health: Health
    let pose: RolyPose
    let reserve: CGFloat

    /// `labels` are the three instruments' real readings as text: CPU, memory, disk.
    public init(cpu: Double, memory: Double, disk: Double, labels: [(String, String)], health: Health, pose: RolyPose, reserve: CGFloat) {
        self.cpu = cpu; self.memory = memory; self.disk = disk; self.labels = labels
        self.health = health; self.pose = pose; self.reserve = reserve
    }

    public var body: some View {
        let labels = labels, health = health, pose = pose, reserve = reserve
        SceneFrame(readings: Readings([cpu, memory, disk]), live: pose.loops) { p, width, r, t in
            let x0 = max(reserve, width * 0.36), span = max(width - x0 - 16, 300)
            let lampColor = health == .serious ? Ink.tomato : health == .advice ? Ink.marigold : Ink.mint
            Stage.lamp(p, x: x0 + span * 0.12, color: lampColor)
            Stage.shelf(p, x: x0 + span * 0.18, y: 86, width: span * 0.17)

            // The dial: CPU. The needle sweeps from -120° at 0% to 120° at 100%.
            let dial = pt(x0 + span * 0.47, 82)
            p.shape(.oval(dial, 76, 74), Ink.cobalt)
            p.shape(.oval(dial, 58, 56), Ink.card)
            for k in 0...6 {
                let a = (-120 + Double(k) * 40) * .pi / 180
                p.detail(.line([pt(dial.x + sin(a) * 21, dial.y - cos(a) * 21), pt(dial.x + sin(a) * 26, dial.y - cos(a) * 26)]))
            }
            let angle = (-120 + min(r[0], 100) * 2.4) * .pi / 180
            p.line(.line([dial, pt(dial.x + sin(angle) * 22, dial.y - cos(angle) * 22)]), width: Ink.line * 1.1)
            p.shape(.oval(dial, 8, 8), Ink.ink)
            // The vent under it spins with the real processor load.
            let vent = pt(dial.x, 152)
            p.shape(.oval(vent, 40, 38), Ink.steel)
            let spin = min(r[0], 100) / 100 * 2 * .pi
            for blade in 0..<3 {
                let a = spin + Double(blade) * 2 * .pi / 3
                p.shape(.curve(vent, [(pt(vent.x + cos(a) * 6, vent.y + sin(a) * 6), pt(vent.x + cos(a + 0.5) * 16, vent.y + sin(a + 0.5) * 16), pt(vent.x + cos(a + 0.2) * 16, vent.y + sin(a + 0.2) * 16)), (pt(vent.x + cos(a - 0.3) * 10, vent.y + sin(a - 0.3) * 10), vent, vent)]), Ink.card)
            }
            p.shape(.oval(vent, 6, 6), Ink.ink)
            if labels.count > 0 { Stage.label(p, labels[0].0, labels[0].1, at: pt(dial.x, 24), tilt: 2) }

            // The jar: memory in use is how full it is.
            let jx = x0 + span * 0.69, jarTop: CGFloat = 70
            let jar = Path.curve(pt(jx - 26, jarTop + 10), [
                (pt(jx - 30, jarTop + 50), pt(jx - 30, Stage.ground - 30), pt(jx - 24, Stage.ground)),
                (pt(jx - 8, Stage.ground + 1.5), pt(jx + 8, Stage.ground + 1.5), pt(jx + 25, Stage.ground)),
                (pt(jx + 31, Stage.ground - 30), pt(jx + 31, jarTop + 50), pt(jx + 26, jarTop + 10)),
                (pt(jx + 10, jarTop + 6), pt(jx - 10, jarTop + 6), pt(jx - 26, jarTop + 10)),
            ])
            p.shape(jar, Ink.card)
            let level = Stage.ground - (Stage.ground - jarTop - 12) * min(r[1], 100) / 100
            p.shade(Path(CGRect(x: jx - 40, y: level, width: 80, height: 140)), inside: jar, Ink.cobaltLight)
            p.inside(jar) { inner in
                inner.detail(.curve(pt(jx - 30, level), [(pt(jx - 10, level - 3), pt(jx + 10, level + 3), pt(jx + 32, level))], close: false))
                inner.detail(.line([pt(jx - 18, jarTop + 24), pt(jx - 19, jarTop + 58)]), width: Ink.detail * 0.8)
            }
            p.shape(.soft([pt(jx - 28, jarTop - 2), pt(jx + 28, jarTop - 3), pt(jx + 28, jarTop + 10), pt(jx - 28, jarTop + 10)], radius: 3), Ink.marigold)
            if labels.count > 1 { Stage.label(p, labels[1].0, labels[1].1, at: pt(jx, 44), tilt: -2) }

            // The crates: one for each sixth of the disk in use; a partly filled one on top.
            let cx = x0 + span * 0.9, used = min(r[2], 100) / 100 * 6
            var y = Stage.ground
            for k in 0..<6 where Double(k) < used {
                let fraction = min(used - Double(k), 1)
                let h = 21 * CGFloat(max(fraction, 0.3)), w: CGFloat = k.isMultiple(of: 2) ? 58 : 54
                _ = Stage.crate(p, x: cx + (k.isMultiple(of: 2) ? 0 : 3), width: w, height: h, ground: y)
                y -= h + 1
            }
            if r[2] > 85 {
                // Nearly full: a Dustling has moved in behind the crates.
                Stage.dustling(p, x: cx + 38, size: 9, look: -1, seed: 1)
            }
            if labels.count > 2 { Stage.label(p, labels[2].0, labels[2].1, at: pt(cx, min(y - 22, 120)), tilt: 1.5) }

            // A low workbench with a mug, and Roly beside it, watching the instruments.
            let bench = x0 + span * 0.27
            p.shape(.soft([pt(bench - 26, 162), pt(bench + 24, 161), pt(bench + 23, Stage.ground), pt(bench - 25, Stage.ground)], radius: 3), Ink.kraftDeep)
            p.shape(.soft([pt(bench - 32, 150), pt(bench + 30, 149), pt(bench + 30, 160), pt(bench - 32, 161)], radius: 3), Ink.kraft)
            Stage.roly(p, pose, t: pose.loops ? t : nil, x: x0 + span * 0.09, scale: 0.95)
            let mug = bench + 14
            p.shape(.soft([pt(mug - 6, 136), pt(mug + 6, 136), pt(mug + 5.5, 149), pt(mug - 5.5, 149)], radius: 2), Ink.tomato)
            p.line(.curve(pt(mug + 6, 139), [(pt(mug + 11, 139), pt(mug + 11, 146), pt(mug + 5.5, 146))], close: false), width: Ink.detail)
        }
    }
}

// MARK: - Clean Up: the workshop

/// The Clean Up workshop. Each group of results is a heap of Dustlings, larger for more bytes;
/// a marigold flag marks a selected heap. Roly searches while scanning, carries heaps to the bin
/// while moving, and the floor is clear when it is done.
public struct WorkshopScene: View {
    public enum Phase: Sendable { case idle, scanning, found, moving, done, empty }
    let piles: [SceneItem]
    let phase: Phase
    let reserve: CGFloat
    let tap: ((String) -> Void)?

    public init(piles: [SceneItem], phase: Phase, reserve: CGFloat = 0, tap: ((String) -> Void)? = nil) {
        self.piles = piles; self.phase = phase; self.reserve = reserve; self.tap = tap
    }

    static func shown(_ piles: [SceneItem], width: CGFloat, reserve: CGFloat) -> [SceneItem] {
        piles.fitting(width - 230 - max(reserve, 120) - 20, slot: 108)
    }

    static func slots(_ count: Int, width: CGFloat, reserve: CGFloat) -> [CGFloat] {
        let start = max(reserve, 120) + 20, end = width - 230
        guard count > 0 else { return [] }
        let step = (end - start) / CGFloat(max(count, 1))
        return (0..<count).map { start + step * (CGFloat($0) + 0.5) }
    }

    public var body: some View {
        let piles = piles, phase = phase, reserve = reserve
        SceneFrame(readings: Readings(piles.map(\.weight) + [phase == .done ? 1 : 0]),
                   live: phase == .scanning || phase == .moving,
                   hit: { point, width in
                       let shown = Self.shown(piles, width: width, reserve: reserve)
                       let xs = Self.slots(shown.count, width: width, reserve: reserve)
                       return zip(shown, xs).first { abs($1 - point.x) < 50 && point.y > 90 }?.0.id
                   }, tap: tap) { p, width, r, t in
            let binX = width - 50
            if reserve == 0 { Stage.pegboard(p, x: 24, y: 34) }
            Stage.shelf(p, x: binX - 190, y: 64, width: 110)
            let carried = phase == .moving ? (t * 0.5).truncatingRemainder(dividingBy: 1) : 0
            Stage.bin(p, x: binX, fill: phase == .done ? 1 : phase == .moving ? 0.35 + carried * 0.3 : 0)

            let shown = Self.shown(piles, width: width, reserve: reserve)
            let xs = Self.slots(shown.count, width: width, reserve: reserve)
            if phase != .done && phase != .empty {
                for (index, (pile, x)) in zip(shown, xs).enumerated() {
                    let weight = r[piles.firstIndex(of: pile) ?? 0], radius = 14 + 30 * CGFloat(weight.squareRoot())
                    let mound = Stage.lump(pt(x, Stage.ground - radius * 0.32), radius, seed: index).applying(
                        CGAffineTransform(translationX: 0, y: Stage.ground - radius * 0.32).scaledBy(x: 1.25, y: 0.5).translatedBy(x: 0, y: -(Stage.ground - radius * 0.32)))
                    p.shape(mound.applying(CGAffineTransform(translationX: -x * 0.25, y: 0)), Ink.lint)
                    // Dustlings on the heap: more for a bigger heap. They hop while Roly searches.
                    let count = 1 + Int((weight * 3).rounded())
                    for k in 0..<count {
                        let dx = (CGFloat(k) - CGFloat(count - 1) / 2) * radius * 0.55
                        let hop = phase == .scanning ? max(0, sin(t * 5 + Double(index * 3 + k))) * 4 : 0
                        let leaving = phase == .moving && k == 0 ? carried : 0
                        let hx = x + dx + (binX - x - dx) * leaving, hy = Stage.ground - radius * 0.55 - sin(leaving * .pi) * 60
                        Stage.dustling(p, x: hx, ground: hy, size: 9 + radius * 0.2, look: phase == .found ? 0 : (index.isMultiple(of: 2) ? -0.8 : 0.8),
                                       seed: index + k, hop: hop, scared: phase == .moving)
                    }
                    if pile.selected > 0 {
                        // A flag in the heap: this group is selected (half-raised when partly).
                        let top = Stage.ground - radius * 1.25 - 14
                        p.line(.line([pt(x + radius * 0.6, Stage.ground - radius * 0.3), pt(x + radius * 0.6, top)]), width: Ink.detail)
                        let flagY = top + (pile.selected < 1 ? 10 : 0)
                        p.shape(.curve(pt(x + radius * 0.6, flagY), [(pt(x + radius * 0.6 + 8, flagY + 1), pt(x + radius * 0.6 + 14, flagY + 3), pt(x + radius * 0.6 + 20, flagY + 6)), (pt(x + radius * 0.6 + 12, flagY + 9), pt(x + radius * 0.6 + 6, flagY + 11), pt(x + radius * 0.6, flagY + 12))]), Ink.marigold)
                    }
                    Stage.label(p, Stage.short(pile.title, 13), pile.detail, at: pt(x, 205), tilt: index.isMultiple(of: 2) ? -1.5 : 1.5, accent: pile.selected > 0 ? Ink.marigold : Ink.card)
                }
            }

            switch phase {
            case .idle:
                // Before any scan: Roly is ready, and something is watching from under the shelf.
                Stage.roly(p, .idle, t: nil, x: binX - 150)
                for dx in [0.0, 14] { p.fill(.oval(pt(binX - 120 + dx, 84), 5, 6), Ink.card); p.fill(.oval(pt(binX - 119 + dx, 85), 2.4, 2.8), Ink.ink) }
            case .scanning:
                let from = xs.first ?? max(reserve, 120) + 40, to = max(xs.last ?? binX - 150, from + 1)
                let s = sin(t * 0.45)
                Stage.roly(p, .working, t: t, x: from + (to - from) * (s * 0.5 + 0.5), facingLeft: cos(t * 0.45) < 0)
            case .found:
                Stage.roly(p, .discovering, t: nil, x: binX - 110, scale: 0.85, facingLeft: true)
            case .moving:
                Stage.roly(p, .cleaning, t: t, x: binX - 140 + carried * 40, scale: 0.85)
            case .done:
                Stage.roly(p, .celebrating, t: nil, x: binX - 140)
            case .empty:
                Stage.roly(p, .resting, t: nil, x: binX - 160)
            }
        }
    }
}

// MARK: - Uninstall Apps: the departure station

/// Apps as parcels on a departure platform. The largest apps wait on the floor; the selected ones
/// sit on the platform under the departure sign, with their real name and size on the label.
public struct StationScene: View {
    let packages: [SceneItem]
    let isMoving: Bool
    let reserve: CGFloat
    let tap: ((String) -> Void)?

    public init(packages: [SceneItem], isMoving: Bool, reserve: CGFloat = 0, tap: ((String) -> Void)? = nil) {
        self.packages = packages; self.isMoving = isMoving; self.reserve = reserve; self.tap = tap
    }

    static func layout(_ packages: [SceneItem], width: CGFloat, reserve: CGFloat) -> [(SceneItem, CGFloat)] {
        let leaving = Array(packages.filter { $0.selected > 0 }.prefix(width < 520 ? 1 : 3))
        let platform = width - 50 - CGFloat(max(leaving.count, 1)) * 66, start = reserve + 130
        let waiting = packages.filter { $0.selected == 0 }.fitting(platform - start - 10, slot: 78)
        let step = (platform - start - 10) / CGFloat(max(waiting.count, 1))
        var placed = waiting.enumerated().map { ($1, start + step * (CGFloat($0) + 0.5)) }
        placed += leaving.enumerated().map { ($1, platform + 36 + CGFloat($0) * 66) }
        return placed
    }

    public var body: some View {
        let packages = packages, isMoving = isMoving, reserve = reserve
        SceneFrame(readings: Readings(packages.map(\.weight)), live: isMoving,
                   hit: { point, width in Self.layout(packages, width: width, reserve: reserve).first { abs($1 - point.x) < 34 && point.y > 80 }?.0.id },
                   tap: tap) { p, width, r, t in
            let leavingCount = min(packages.filter { $0.selected > 0 }.count, width < 520 ? 1 : 3)
            let platform = width - 50 - CGFloat(max(leavingCount, 1)) * 66
            // The platform and the departure sign: a parcel and an arrow out through a door.
            p.shape(.soft([pt(platform, 158), pt(width + 10, 157), pt(width + 10, Stage.ground), pt(platform + 4, Stage.ground)], radius: 3), Ink.steel)
            p.detail(.line([pt(platform + 6, 166), pt(width, 165.5)]))
            let post = width - 16
            p.line(.line([pt(post, 158), pt(post, 52)]))
            let sign = Path.soft([pt(post - 70, 22), pt(post + 4, 20), pt(post + 5, 54), pt(post - 69, 56)], radius: 4)
            p.shape(sign, Ink.cobalt)
            p.shape(.soft([pt(post - 20, 28), pt(post - 4, 28), pt(post - 4, 48), pt(post - 20, 48)], radius: 1.5), Ink.card)
            p.line(.line([pt(post - 56, 38), pt(post - 26, 38)]), width: Ink.line)
            p.line(.line([pt(post - 34, 31), pt(post - 26, 38), pt(post - 34, 45)]))
            for (index, (item, x)) in Self.layout(packages, width: width, reserve: reserve).enumerated() {
                let weight = r[packages.firstIndex(of: item) ?? 0]
                let side = 28 + 46 * CGFloat(weight.squareRoot())
                let ground = item.selected > 0 ? 158 : Stage.ground
                let lift = isMoving && item.selected > 0 ? max(0, sin(t * 3 + Double(index))) * 3 : 0
                _ = Stage.crate(p, x: x, width: side * 0.92, height: side * 0.8, ground: ground - lift, selected: item.selected > 0)
                // String around the parcel.
                p.detail(.line([pt(x, ground - lift - side * 0.8), pt(x, ground - lift)]))
                Stage.label(p, Stage.short(item.title, 13), item.detail, at: pt(x, ground - lift - side * 0.8 - 20), tilt: index.isMultiple(of: 2) ? -2 : 2)
            }
            let leaving = packages.contains { $0.selected > 0 }
            Stage.roly(p, isMoving ? .cleaning : leaving ? .working : .idle, t: isMoving ? t : nil, x: reserve + 58, scale: 0.8)
        }
    }
}

// MARK: - Disk Usage: the warehouse

/// The folder on screen as a warehouse: each item a container sized by its real share.
/// Folders are crates, files are drums. A ladder leans on the biggest.
public struct WarehouseScene: View {
    let containers: [SceneItem]
    let isScanning: Bool
    let reserve: CGFloat
    let tap: ((String) -> Void)?

    public init(containers: [SceneItem], isScanning: Bool, reserve: CGFloat = 0, tap: ((String) -> Void)? = nil) {
        self.containers = containers; self.isScanning = isScanning; self.reserve = reserve; self.tap = tap
    }

    static func shown(_ containers: [SceneItem], width: CGFloat, reserve: CGFloat) -> [SceneItem] {
        containers.fitting(width - 30 - reserve - 140, slot: 84)
    }

    static func slots(_ count: Int, width: CGFloat, reserve: CGFloat) -> [CGFloat] {
        let start = reserve + 140, end = width - 30
        let step = (end - start) / CGFloat(max(count, 1))
        return (0..<count).map { start + step * (CGFloat($0) + 0.5) }
    }

    public var body: some View {
        let containers = containers, isScanning = isScanning, reserve = reserve
        SceneFrame(readings: Readings(containers.map(\.weight)), live: isScanning,
                   hit: { point, width in
                       let shown = Self.shown(containers, width: width, reserve: reserve)
                       return zip(shown, Self.slots(shown.count, width: width, reserve: reserve)).first { abs($1 - point.x) < 45 }?.0.id },
                   tap: tap) { p, width, r, t in
            let shown = Self.shown(containers, width: width, reserve: reserve)
            let xs = Self.slots(shown.count, width: width, reserve: reserve)
            let step = containers.count > 1 ? xs[1] - xs[0] : 120
            var tallest: (x: CGFloat, h: CGFloat, w: CGFloat) = (0, 0, 0)
            for (index, (item, x)) in zip(shown, xs).enumerated() {
                let weight = CGFloat(r[containers.firstIndex(of: item) ?? 0]), h = 24 + 128 * weight, w = min(step - 14, 34 + 70 * weight.squareRoot())
                if item.extra > 0 {
                    _ = Stage.crate(p, x: x, width: w, height: h, selected: item.selected > 0)
                } else {
                    let drum = Path.soft([pt(x - w / 2, Stage.ground - h), pt(x + w / 2, Stage.ground - h), pt(x + w / 2 + 1, Stage.ground), pt(x - w / 2 - 1, Stage.ground)], radius: min(w * 0.3, 12))
                    p.shape(drum, item.selected > 0 ? Ink.marigold : Ink.mint)
                    p.shade(Path(CGRect(x: x + w * 0.2, y: Stage.ground - h, width: w, height: h)), inside: drum, item.selected > 0 ? Ink.marigoldDeep : Color(hex: 0x3FA582))
                    for f in [0.3, 0.7] where h > 40 { p.detail(.line([pt(x - w / 2, Stage.ground - h * f), pt(x + w / 2, Stage.ground - h * f)])) }
                }
                if h > tallest.h { tallest = (x, h, w) }
                Stage.label(p, Stage.short(item.title, 14), item.detail, at: pt(x, max(Stage.ground - h - 20, 22)), tilt: index.isMultiple(of: 2) ? -1.5 : 1.5)
            }
            if tallest.h > 60 {
                // A ladder against the biggest one: it is the one worth climbing.
                let lx = tallest.x - tallest.w / 2 - 6
                p.line(.line([pt(lx - 22, Stage.ground), pt(lx, Stage.ground - tallest.h + 6)]))
                p.line(.line([pt(lx - 10, Stage.ground), pt(lx + 10, Stage.ground - tallest.h + 10)]))
                var k: CGFloat = 0.15
                while k < 0.95 {
                    p.detail(.line([pt(lx - 22 + 22 * k, Stage.ground - (tallest.h - 6) * k), pt(lx - 10 + 20 * k, Stage.ground - (tallest.h - 10) * k)]))
                    k += 0.16
                }
            }
            Stage.roly(p, isScanning ? .working : .idle, t: isScanning ? t : nil, x: reserve + 60, scale: 0.85)
        }
    }
}

// MARK: - Processes: the control room

/// The busiest apps as machines. The dial reads the app's real CPU, the tank its memory,
/// and the light blinks faster the harder it works. Roly minds the busiest one.
public struct ControlRoomScene: View {
    let machines: [SceneItem]
    let reserve: CGFloat

    /// For each machine: `weight` is CPU (1 = one full core or more), `extra` memory against the largest.
    public init(machines: [SceneItem], reserve: CGFloat = 0) {
        self.machines = machines; self.reserve = reserve
    }

    public var body: some View {
        let machines = machines, reserve = reserve
        SceneFrame(readings: Readings(machines.flatMap { [$0.weight, $0.extra] }), live: false) { p, width, r, _ in
            let start = reserve + 130, room = max(Int((width - start - 20) / 92), 1)
            let machines = Array(machines.prefix(room)), step = (width - start - 20) / CGFloat(max(machines.count, 1))
            // Pipes along the wall join the machines.
            p.shape(.soft([pt(start - 30, 40), pt(width + 10, 39), pt(width + 10, 50), pt(start - 30, 51)], radius: 3), Ink.steel)
            for (index, item) in machines.enumerated() {
                let x = start + step * (CGFloat(index) + 0.5), cpu = r[index * 2], memory = r[index * 2 + 1]
                let w = min(step - 18, 96), h: CGFloat = 112
                p.shape(.soft([pt(x - 6, 50), pt(x + 6, 50), pt(x + 6, Stage.ground - h), pt(x - 6, Stage.ground - h)], radius: 1), Ink.steel)
                let body = Path.soft([pt(x - w / 2, Stage.ground - h), pt(x + w / 2, Stage.ground - h - 1), pt(x + w / 2 + 1, Stage.ground), pt(x - w / 2 - 1, Stage.ground)], radius: 5)
                p.shape(body, index == 0 ? Ink.cobalt : Color(hex: 0x6F7891))
                p.shade(Path(CGRect(x: x + w * 0.25, y: Stage.ground - h, width: w, height: h + 2)), inside: body, index == 0 ? Ink.cobaltDeep : Color(hex: 0x5A627A))
                // Dial: CPU.
                let dial = pt(x - w * 0.18, Stage.ground - h + 30)
                p.shape(.oval(dial, 30, 30), Ink.card)
                let a = (-110 + min(cpu, 1) * 220) * .pi / 180
                p.line(.line([dial, pt(dial.x + sin(a) * 10, dial.y - cos(a) * 10)]), width: Ink.detail * 1.2)
                // Tank: memory.
                let tank = Path.soft([pt(x + w * 0.16, Stage.ground - h + 14), pt(x + w * 0.38, Stage.ground - h + 14), pt(x + w * 0.38, Stage.ground - 14), pt(x + w * 0.16, Stage.ground - 14)], radius: 4)
                p.shape(tank, Ink.card)
                p.shade(Path(CGRect(x: x, y: Stage.ground - 14 - (h - 28) * CGFloat(min(memory, 1)), width: w, height: h)), inside: tank, Ink.mint)
                // Light: tomato when the app keeps a core busy, marigold when working, dark when idle.
                p.shape(.oval(pt(x - w * 0.18, Stage.ground - 30), 12, 12), cpu > 0.8 ? Ink.tomato : cpu > 0.05 ? Ink.marigold : Ink.kraftDeep)
                Stage.label(p, Stage.short(item.title, 13), item.detail, at: pt(x, Stage.ground - h - 22), tilt: index.isMultiple(of: 2) ? -1.5 : 1.5)
            }
            Stage.roly(p, (machines.first?.weight ?? 0) > 0.8 ? .worried : .discovering, t: nil, x: reserve + 58, scale: 0.85)
        }
    }
}

// MARK: - Start and empty states

/// A corner of the room for a page with nothing to show yet: the page's object, Roly beside it
/// doing something with it, and the shelf behind. One composition, used by every start page.
public struct CornerScene: View {
    let object: ArtObject
    let pose: RolyPose

    public init(_ object: ArtObject, pose: RolyPose = .idle) {
        self.object = object; self.pose = pose
    }

    public var body: some View {
        let object = object, pose = pose
        SceneFrame(readings: Readings([]), live: pose.loops) { p, width, _, t in
            let mid = width / 2
            Stage.shelf(p, x: mid - 150, y: 72, width: 100)
            Stage.lamp(p, x: mid + 110, color: Ink.marigold)
            Stage.object(p, object, x: mid + 46, size: 118)
            Stage.roly(p, pose, t: pose.loops ? t : nil, x: mid - 58, scale: 1.05)
            if object == .dustBall { Stage.dustling(p, x: mid + 118, size: 9, look: -1, seed: 2) }
        }
    }
}

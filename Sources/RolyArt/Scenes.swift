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

/// Shared frame for the public scenes: the stage, real readings that animate, a small hop of the
/// whole cast when `react` changes (a new state, not a loop), and taps on items.
struct SceneFrame: View {
    let readings: Readings
    let live: Bool
    var react: Int = 0
    var hit: ((CGPoint, CGFloat) -> String?)?
    var tap: ((String) -> Void)?
    let draw: (Pen, StageFrame) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            KeyframeAnimator(initialValue: CGFloat(0), trigger: reduceMotion ? 0 : react) { hop in
                StageView(readings: readings, live: live && !reduceMotion, hop: hop, draw: draw)
                    .animation(reduceMotion ? nil : .smooth(duration: 0.45), value: readings)
            } keyframes: { _ in
                // A start, a hop, a soft landing: a reaction, then stillness.
                KeyframeTrack {
                    CubicKeyframe(-1.5, duration: 0.08)
                    CubicKeyframe(8, duration: 0.16)
                    CubicKeyframe(-1.5, duration: 0.14)
                    SpringKeyframe(0, duration: 0.25, spring: .snappy)
                }
            }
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

/// What the office shows Roly doing. It follows the Mac's real state: one look tells how the Mac is.
public enum OfficeMood: Int, Sendable, CaseIterable {
    /// Nothing to report: Roly leans on the machine with a mug.
    case calm
    /// No readings yet: Roly looks around with the glass.
    case checking
    /// Something small could use a look.
    case curious
    /// Something serious that the room cannot show, such as a failing drive.
    case alarmed
    /// The processor is working hard or the Mac is hot: the machine steams and Roly fans it.
    case hot
    /// Memory is tight: Roly holds up a stack of crates that leans more the fuller it is.
    case crowded
    /// The disk is nearly full: the cabinet's drawer will not shut and Roly pushes it.
    case stuffed

    /// The mood for the Mac's state. What strains the Mac comes first, because the room can show it;
    /// a high processor reading shows even when nothing else is wrong.
    public static func resolve(health: OfficeScene.Health, strain: OfficeScene.Strain, cpu: Double) -> OfficeMood {
        if health == .unknown { return .checking }
        switch strain {
        case .heat: return .hot
        case .memory: return .crowded
        case .disk: return .stuffed
        case .none: break
        }
        if cpu >= 85 { return .hot }
        switch health {
        case .serious: return .alarmed
        case .advice: return .curious
        case .fine, .unknown: return .calm
        }
    }
}

/// The Overview's office: the Mac as a machine on the floor, its memory as a stack of crates and its disk
/// as a filing cabinet, and Roly reacting to whichever is under strain. Values are 0...100.
public struct OfficeScene: View {
    public enum Health: Sendable { case fine, advice, serious, unknown }
    /// The part of the Mac under strain, as the health advice says.
    public enum Strain: Sendable { case none, heat, memory, disk }
    let cpu: Double, memory: Double, disk: Double, fanRpm: Double
    let labels: [(String, String)]
    let mood: OfficeMood
    let reserve: CGFloat
    let paperOverride: Color?
    let onSelectPart: ((OfficePart) -> Void)?
    @Environment(\.colorScheme) private var scheme

    /// `labels` are the three readings as text: CPU, memory, disk.
    public init(cpu: Double, memory: Double, disk: Double, fanRpm: Double = 0, labels: [(String, String)], health: Health, strain: Strain = .none, reserve: CGFloat, paperOverride: Color? = nil, onSelectPart: ((OfficePart) -> Void)? = nil) {
        self.cpu = cpu; self.memory = memory; self.disk = disk; self.fanRpm = fanRpm; self.labels = labels
        self.mood = OfficeMood.resolve(health: health, strain: strain, cpu: cpu)
        self.reserve = reserve
        self.paperOverride = paperOverride
        self.onSelectPart = onSelectPart
    }

    public var body: some View {
        let dark = scheme == .dark
        if PixelArt.officeRoomSpec(dark: dark) != nil, PixelArt.prop(.macMachine, dark: dark) != nil {
            InteractiveOfficeScene(
                cpu: cpu,
                memory: memory,
                disk: disk,
                fanRpm: fanRpm,
                labels: labels,
                mood: mood,
                reserve: reserve,
                paperOverride: paperOverride,
                onSelectPart: onSelectPart
            )
        } else if let spec = PixelArt.office(mood, dark: dark) {
            PixelOffice(spec: spec, mood: mood, reserve: reserve, dark: dark, paperOverride: paperOverride)
        } else {
            proceduralBody
        }
    }
}

/// Full-bleed pixel-art workshop backdrop for editorial start screens without needing live metrics.
public struct OfficeBackdrop: View {
    let mood: OfficeMood
    let reserve: CGFloat
    let paperOverride: Color?
    @Environment(\.colorScheme) private var scheme

    public init(mood: OfficeMood, reserve: CGFloat = 440, paperOverride: Color? = nil) {
        self.mood = mood
        self.reserve = reserve
        self.paperOverride = paperOverride
    }

    public var body: some View {
        if let spec = PixelArt.office(mood, dark: scheme == .dark) {
            PixelOffice(spec: spec, mood: mood, reserve: reserve, dark: scheme == .dark, paperOverride: paperOverride)
        } else {
            paperOverride ?? Color.clear
        }
    }
}

extension OfficeScene {

    @ViewBuilder
    private var proceduralBody: some View {
        let labels = labels, mood = mood, reserve = reserve
        SceneFrame(readings: Readings([cpu, memory, disk]), live: mood == .checking, react: mood.rawValue + 1) { p, f in
            let x0 = max(reserve, f.width * 0.36), span = max(f.width - x0 - 10, 380)
            let mx = x0 + span * 0.5, stackX = x0 + span * 0.1, cabinetX = x0 + span * 0.82
            let cpu = min(f.r[0], 100), memory = min(f.r[1], 100), disk = min(f.r[2], 100)

            // The colour block behind the machine, cut off by the top of the frame: its colour is the mood.
            let tone: Color = switch mood {
            case .calm: Ink.mint
            case .checking, .crowded: Ink.cobaltLight
            case .curious: Ink.mustard
            case .hot, .alarmed: Ink.coral
            case .stuffed: Ink.tangerine
            }
            let disc = Path.oval(pt(mx + 34, 52), 250, 240)
            Stage.backdrop(p, disc, f.block(tone), dots: f.block(Ink.card.opacity(0.6)), toward: pt(mx - 90, -20))

            // On the wall: a crooked portrait of Roly, and the lamp.
            portrait(p, at: pt(x0 + span * 0.31, 54))
            Stage.lamp(p, x: x0 + span * 0.69, color: mood == .calm ? Ink.mustard : mood == .alarmed || mood == .hot ? Ink.coral : Ink.card, swing: f.hop * 0.8, drop: 16)
            if f.width - x0 > 470 { Stage.plant(p, x: f.width - 6, size: 1.05, droop: mood == .hot ? 0.6 : 0) }

            // Disk: the cabinet. Paper sticks out of every drawer as the disk fills; when it is nearly full
            // the top drawer will not shut and pages spill out.
            if disk > 85 {
                // Nearly full: something has moved in behind the cabinet.
                Stage.clutter(p, .fuzz, x: cabinetX + 40, size: 9, look: -1, seed: 1)
            }
            cabinet(p, x: cabinetX, fill: disk, jammed: mood == .stuffed, t: f.hop)
            if labels.count > 2 { Stage.label(p, labels[2].0, labels[2].1, at: pt(cabinetX, 52), tilt: 3) }

            // Memory: a stack of crates, one for each fifth in use, leaning more as memory gets tight.
            let crates = max(1, Int((memory / 20).rounded(.up)))
            let lean = CGFloat(max(memory - 65, 0) / 35) * (mood == .crowded ? 9 : 3)
            var y = Stage.ground
            for k in 0..<min(crates, 5) {
                let w: CGFloat = k.isMultiple(of: 2) ? 52 : 46, cx = stackX + lean * CGFloat(k * k) * 0.35 + (k == 2 ? -3 : 0)
                // Each crate tips a little further than the one under it.
                let tipped = p.moved(CGAffineTransform(translationX: cx, y: y).rotated(by: lean * CGFloat(k) * 0.012).translatedBy(x: -cx, y: -y))
                Stage.crate(tipped, x: cx, width: w, height: 19, ground: y, color: k == 3 ? Ink.cobaltLight : Ink.kraft, deep: Ink.kraftDeep)
                y -= 20
            }
            if labels.count > 1 { Stage.label(p, labels[1].0, labels[1].1, at: pt(stackX + lean * CGFloat(crates * crates) * 0.3, y - 18), tilt: -3 + lean * 0.6) }

            // The Mac: a machine whose screen traces the processor and whose chimney steams with it.
            let big = p.moved(CGAffineTransform(translationX: mx, y: Stage.ground).scaledBy(x: 1.15, y: 1.15).translatedBy(x: -mx, y: -Stage.ground), scale: 1.15)
            machine(big, x: mx, cpu: cpu, hot: mood == .hot)
            if labels.count > 0 { Stage.label(p, labels[0].0, labels[0].1, at: pt(mx + 54, 24), tilt: -2) }

            roly(p, mood: mood, f: f, mx: mx, stackX: stackX, cabinetX: cabinetX)
        }
    }

    private func roly(_ p: Pen, mood: OfficeMood, f: StageFrame, mx: CGFloat, stackX: CGFloat, cabinetX: CGFloat) {
        // Roly stands in front, lower on the floor and a size up: the room goes back behind him.
        let front: CGFloat = 207
        var rig = Roly.Rig()
        rig.lift = f.hop
        switch mood {
        case .calm:
            // Leaning back on the machine, mug up, lids low.
            rig.tilt = -8; rig.lid = 0.55; rig.brow = -0.2; rig.mouth = .smile
            rig.prop = .mug; rig.near = (86, -78); rig.far = (-10, 60); rig.look = CGPoint(x: 0.8, y: -0.2)
            Stage.roly(p, rig: rig, x: mx - 84, ground: front, scale: 1.02, facingLeft: true)
        case .checking:
            Stage.roly(p, .working, t: f.live ? f.t : nil, x: mx - 112, ground: front, scale: 1.02, hop: f.hop)
        case .curious:
            Stage.roly(p, .discovering, t: nil, x: mx - 112, ground: front, scale: 1.02, hop: f.hop)
        case .alarmed:
            Stage.roly(p, .worried, t: nil, x: mx - 112, ground: front, scale: 1.02, hop: f.hop)
        case .hot:
            // Fanning the machine, sweating.
            rig.worry = 0.6; rig.brow = 0.4; rig.lid = 0.1; rig.mouth = .puff; rig.marks = .sweat
            rig.prop = .fan; rig.near = (56, 30); rig.propTurn = 30 - f.hop * 4; rig.far = (20, 50); rig.look = CGPoint(x: 1, y: -0.3)
            Stage.roly(p, rig: rig, x: mx - 118, ground: front, scale: 1.02)
        case .crowded:
            // Propping up the leaning stack with both antennae.
            rig.worry = 1; rig.brow = 0.5; rig.lid = 0; rig.mouth = .wobble; rig.marks = .sweat; rig.squash = 0.93
            rig.near = (18, -14); rig.far = (8, -10); rig.look = CGPoint(x: 0.6, y: -0.8); rig.tilt = -4
            Stage.roly(p, rig: rig, x: stackX + 84, ground: front, scale: 1.02, facingLeft: true)
        case .stuffed:
            // Shoulder to the drawer, pushing.
            rig.tilt = 11; rig.pivot = pt(22, 99); rig.worry = 0.3; rig.brow = -0.5; rig.lid = 0.2; rig.mouth = .puff
            rig.near = (90, 4); rig.far = (80, 10); rig.flutter = -16; rig.marks = .steam
            Stage.roly(p, rig: rig, x: cabinetX - 96, ground: front, scale: 1.02)
        }
    }

    /// The Mac, as a squat machine on stubby feet.
    private func machine(_ p: Pen, x: CGFloat, cpu: Double, hot: Bool) {
        let g = Stage.ground, top = g - 98
        // Chimney, with steam for a busy processor.
        let chimney = Path.soft([pt(x + 30, top - 30), pt(x + 44, top - 31), pt(x + 45, top + 4), pt(x + 31, top + 4)], radius: 2)
        p.shape(chimney, Ink.steel)
        p.shape(.soft([pt(x + 27, top - 36), pt(x + 48, top - 37), pt(x + 48, top - 29), pt(x + 27, top - 29)], radius: 2), Ink.navy)
        let puffs = cpu > 70 ? 3 : cpu > 35 ? 2 : cpu > 10 ? 1 : 0
        for k in 0..<puffs {
            let c = pt(x + 40 - CGFloat(k) * 15, top - 46 - CGFloat(k) * 13), r = 7 + CGFloat(k) * 2.5
            p.shape(.blob([pt(c.x - r, c.y + r * 0.2), pt(c.x - r * 0.5, c.y - r * 0.8), pt(c.x + r * 0.4, c.y - r), pt(c.x + r, c.y - r * 0.1), pt(c.x + r * 0.6, c.y + r * 0.8), pt(c.x - r * 0.5, c.y + r * 0.8)]), Ink.card)
        }
        for dx in [-40.0, 36] { p.shape(.soft([pt(x + dx - 6, g - 9), pt(x + dx + 6, g - 9), pt(x + dx + 7, g), pt(x + dx - 7, g)], radius: 2), Ink.navy) }
        let body = Path.blob([pt(x - 60, g - 10), pt(x - 62, top + 18), pt(x - 56, top + 2), pt(x - 10, top - 3), pt(x + 54, top), pt(x + 62, top + 14), pt(x + 60, g - 12), pt(x, g - 7)])
        p.shape(body, hot ? Ink.coral : Ink.card)
        if hot {
            p.halftone(Path(CGRect(x: x, y: top, width: 70, height: 100)), inside: body, Ink.coralDeep, toward: pt(x + 60, g), spacing: 4)
        } else {
            p.hatch(Path(CGRect(x: x + 38, y: top, width: 30, height: 100)), inside: body, spacing: 3.4)
        }
        // The screen: a trace of the processor, taller and quicker as it works harder.
        let screen = Path.soft([pt(x - 50, top + 12), pt(x + 18, top + 10), pt(x + 19, top + 58), pt(x - 49, top + 60)], radius: 6)
        p.shape(screen, Ink.navy)
        p.inside(screen) { inner in
            var trace = Path()
            let amplitude = 3 + CGFloat(cpu) / 100 * 17, waves = 2 + CGFloat(cpu) / 100 * 3
            for k in 0...40 {
                let u = CGFloat(k) / 40
                let point = pt(x - 48 + u * 64, top + 36 - sin(u * waves * 2 * .pi) * amplitude * (0.6 + 0.4 * sin(u * 7)))
                if k == 0 { trace.move(to: point) } else { trace.addLine(to: point) }
            }
            inner.context.stroke(trace, with: .color(hot ? Ink.mustard : Ink.mint), style: Pen.round(2.2))
            for row in stride(from: top + 14, to: top + 60, by: 4) {
                inner.context.stroke(.line([pt(x - 52, row), pt(x + 20, row)]), with: .color(Ink.ink.opacity(0.25)), style: StrokeStyle(lineWidth: 0.8))
            }
        }
        // The dial: the processor's needle.
        let dial = pt(x + 40, top + 30)
        p.shape(.oval(dial, 26, 25), Ink.card)
        let a = (-120 + cpu * 2.4) * .pi / 180
        p.line(.line([dial, pt(dial.x + sin(a) * 9, dial.y - cos(a) * 9)]), width: Ink.detail * 1.3)
        p.exact.fill(.oval(dial, 4, 4), Ink.ink)
        // Two buttons and a vent.
        p.shape(.oval(pt(x + 33, top + 56), 8, 8), Ink.coral)
        p.shape(.oval(pt(x + 47, top + 57), 7, 7), Ink.mustard)
        for k in 0..<4 { p.detail(.line([pt(x - 44 + CGFloat(k) * 12, top + 74), pt(x - 46 + CGFloat(k) * 12, top + 84)])) }
        // A sticker on the side: someone loves this machine.
        p.exact.shape(Roly.sparkle(pt(x + 8, top + 80), 6), Ink.cobalt)
        if hot {
            for k in 0..<3 {
                let hx = x - 30 + CGFloat(k) * 26
                p.line(.curve(pt(hx, top - 8), [(pt(hx - 5, top - 14), pt(hx + 5, top - 18), pt(hx, top - 24))], close: false), width: Ink.detail)
            }
        }
    }

    /// The filing cabinet: three drawers, paper sticking out as the disk fills.
    private func cabinet(_ p: Pen, x: CGFloat, fill: Double, jammed: Bool, t: CGFloat) {
        let g = Stage.ground, h: CGFloat = 112, w: CGFloat = 64, top = g - h
        let body = Path.soft([pt(x - w / 2, top), pt(x + w / 2, top - 1), pt(x + w / 2 + 1, g), pt(x - w / 2 - 1, g)], radius: 4)
        p.shape(body, Ink.cobalt)
        p.hatch(Path(CGRect(x: x + w * 0.2, y: top, width: w, height: h)), inside: body, spacing: 3.4, color: Ink.ink.opacity(0.45))
        let level = CGFloat(fill) / 100
        for k in 0..<3 {
            let dy = top + 8 + CGFloat(k) * 34
            let open: CGFloat = jammed && k == 0 ? 12 + t : 0
            // Paper first, so the drawer front covers it.
            let paper = 2 + level * 7 + (jammed && k == 0 ? 12 : 0)
            p.shape(.soft([pt(x - w / 2 + 7 - open, dy - paper), pt(x + w / 2 - 9 - open, dy - paper - 1.5), pt(x + w / 2 - 8 - open, dy + 2), pt(x - w / 2 + 6 - open, dy + 2)], radius: 1.5), Ink.card)
            let drawer = Path.soft([pt(x - w / 2 + 4 - open, dy), pt(x + w / 2 - 4 - open, dy - 0.6), pt(x + w / 2 - 4 - open, dy + 28), pt(x - w / 2 + 4 - open, dy + 28.5)], radius: 3)
            p.shape(drawer, Ink.cobaltLight)
            p.shape(.soft([pt(x - 9 - open, dy + 8), pt(x + 9 - open, dy + 8), pt(x + 9 - open, dy + 15), pt(x - 9 - open, dy + 15)], radius: 1.5), Ink.card)
            p.line(.line([pt(x - 7 - open, dy + 21), pt(x + 7 - open, dy + 21)]), width: Ink.line * 1.1)
        }
        if jammed {
            // Pages that got away.
            Stage.clutter(p, .scrap, x: x - 60, size: 10, look: 0.8, seed: 1)
            Stage.clutter(p, .scrap, x: x - 44, size: 7, look: -0.6, seed: 4)
        }
    }

    /// A crooked frame on the wall with Roly's portrait, drawn by someone with more love than skill.
    private func portrait(_ p: Pen, at c: CGPoint) {
        let f = p.moved(CGAffineTransform(translationX: c.x, y: c.y).rotated(by: -0.12))
        f.line(.line([pt(-8, -22), pt(0, -32), pt(8, -22)]), width: Ink.detail)
        let frame = Path.soft([pt(-19, -22), pt(19, -23), pt(20, 22), pt(-20, 23)], radius: 2)
        f.shape(frame, Ink.kraft)
        f.shape(.soft([pt(-13, -16), pt(13, -17), pt(14, 16), pt(-14, 17)], radius: 1.5), Ink.card)
        f.shape(.blob([pt(-10, 10), pt(-8, -4), pt(2, -9), pt(9, -1), pt(9, 10)]), Ink.cobalt)
        f.exact.shape(.oval(pt(10, 4), 5, 5), Ink.coral)
    }
}

// MARK: - Clean Up: the workshop

/// The Clean Up workshop. Each group of results is a heap of clutter, larger for more bytes, and each
/// kind of clutter looks different; a mustard flag marks a selected heap. Roly searches while scanning,
/// carries heaps to the bin while moving, and the floor is clear when it is done.
public struct WorkshopScene: View {
    public enum Phase: Sendable { case idle, scanning, found, moving, done, empty }
    let piles: [SceneItem]
    let phase: Phase
    let reserve: CGFloat
    let paperOverride: Color?
    let tap: ((String) -> Void)?

    public init(piles: [SceneItem], phase: Phase, reserve: CGFloat = 0, paperOverride: Color? = nil, tap: ((String) -> Void)? = nil) {
        self.piles = piles; self.phase = phase; self.reserve = reserve; self.paperOverride = paperOverride; self.tap = tap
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

    private var react: Int {
        switch phase { case .idle: 1; case .scanning: 2; case .found: 3; case .moving: 4; case .done: 5; case .empty: 6 }
    }

    @Environment(\.colorScheme) private var scheme

    public var body: some View {
        if PixelArt.room(.workshop, dark: scheme == .dark) != nil {
            InteractiveWorkshopScene(piles: piles, phase: phase, reserve: reserve, paperOverride: paperOverride, tap: tap)
        } else {
            proceduralBody
        }
    }

    private var proceduralBody: some View {
        SceneFrame(readings: Readings(piles.map(\.weight) + [phase == .done ? 1 : 0]),
                   live: phase == .scanning || phase == .moving, react: react,
                   hit: { point, width in
                       let shown = Self.shown(piles, width: width, reserve: reserve)
                       let xs = Self.slots(shown.count, width: width, reserve: reserve)
                       return zip(shown, xs).first { abs($1 - point.x) < 50 && point.y > 90 }?.0.id
                   }, tap: tap) { p, f in
            let t = f.t, width = f.width
            let binX = width - 50
            let start = max(reserve, 120) + 20
            // A big mustard block behind the floor where the heaps are, and the room's working wall.
            let panel = Path(CGRect(x: start + 10, y: -10, width: max(width - start - 190, 60), height: Stage.ground + 10))
            Stage.backdrop(p, panel, f.block(Ink.mustard), dots: f.block(Ink.mustardDeep.opacity(0.7)), toward: pt(width - 180, Stage.ground))
            if reserve == 0 { Stage.pegboard(p, x: 24, y: 34) }
            Stage.shelf(p, x: binX - 190, y: 60, width: 110)
            broom(p, x: binX - 46)
            let carried = phase == .moving ? (t * 0.5).truncatingRemainder(dividingBy: 1) : 0
            Stage.bin(p, x: binX, fill: phase == .done ? 1 : phase == .moving ? 0.35 + carried * 0.3 : 0)

            let shown = Self.shown(piles, width: width, reserve: reserve)
            let xs = Self.slots(shown.count, width: width, reserve: reserve)
            if phase != .done && phase != .empty {
                for (index, (pile, x)) in zip(shown, xs).enumerated() {
                    let weight = f.r[piles.firstIndex(of: pile) ?? 0], radius = 14 + 30 * CGFloat(weight.squareRoot())
                    let kind = Cast.Clutter(rawValue: index % 3) ?? .fuzz
                    let base = Stage.ground - radius * 0.32
                    let mound = Stage.lump(pt(x, base), radius, seed: index).applying(
                        CGAffineTransform(translationX: 0, y: base).scaledBy(x: 1.25, y: 0.5).translatedBy(x: 0, y: -base))
                    let heap = mound.applying(CGAffineTransform(translationX: -x * 0.25, y: 0))
                    p.shape(heap, kind == .crumb ? Ink.cardDeep : Ink.lint)
                    p.hatch(Path(CGRect(x: x, y: base - radius, width: radius * 2, height: radius)), inside: heap, spacing: 3)
                    // Clutter on the heap: more for a bigger heap. They hop while Roly searches.
                    let count = 1 + Int((weight * 2.2).rounded())
                    for k in 0..<count {
                        let dx = (CGFloat(k) - CGFloat(count - 1) / 2) * radius * 0.85
                        let hop = phase == .scanning ? max(0, sin(t * 5 + Double(index * 3 + k))) * 4 : f.hop * 0.6
                        let leaving = phase == .moving && k == 0 ? carried : 0
                        let hx = x + dx + (binX - x - dx) * leaving, hy = Stage.ground - radius * 0.55 - sin(leaving * .pi) * 60
                        Stage.clutter(p, kind, x: hx, ground: hy, size: 10 + radius * 0.3, look: phase == .found ? 0 : (index.isMultiple(of: 2) ? -0.8 : 0.8),
                                      seed: index + k, hop: hop, scared: phase == .moving)
                    }
                    if pile.selected > 0 {
                        // A flag in the heap: this group is selected (half-raised when partly).
                        let fx = x + radius * 0.6, top = Stage.ground - radius * 1.25 - 14
                        p.line(.line([pt(fx, Stage.ground - radius * 0.3), pt(fx, top)]), width: Ink.detail)
                        let flagY = top + (pile.selected < 1 ? 10 : 0)
                        p.shape(.curve(pt(fx, flagY), [(pt(fx + 8, flagY + 1), pt(fx + 14, flagY + 3), pt(fx + 20, flagY + 6)), (pt(fx + 12, flagY + 9), pt(fx + 6, flagY + 11), pt(fx, flagY + 12))]), Ink.coral)
                    }
                    Stage.label(p, Stage.short(pile.title, 13), pile.detail, at: pt(x, 205), tilt: index.isMultiple(of: 2) ? -1.5 : 1.5, accent: pile.selected > 0 ? Ink.mustard : Ink.card)
                }
            }

            switch phase {
            case .idle:
                // Before any scan: Roly is ready, and something is watching from under the shelf.
                Stage.roly(p, .idle, t: nil, x: binX - 150, hop: f.hop)
                for (dx, s) in [(0.0, 5.0), (13, 6.5)] {
                    p.exact.fill(.oval(pt(binX - 122 + dx, 86), s, s * 1.2), Ink.card)
                    p.exact.fill(.oval(pt(binX - 121 + dx, 87), s * 0.5, s * 0.6), Ink.ink)
                }
            case .scanning:
                let from = xs.first ?? max(reserve, 120) + 40, to = max(xs.last ?? binX - 150, from + 1)
                let s = sin(t * 0.45)
                Stage.roly(p, .working, t: t, x: from + (to - from) * (s * 0.5 + 0.5), facingLeft: cos(t * 0.45) < 0)
            case .found:
                Stage.roly(p, .discovering, t: nil, x: binX - 110, scale: 0.85, facingLeft: true, hop: f.hop)
            case .moving:
                Stage.roly(p, .cleaning, t: t, x: binX - 140 + carried * 40, scale: 0.85)
            case .done:
                Stage.roly(p, .celebrating, t: nil, x: binX - 140, hop: f.hop)
            case .empty:
                Stage.roly(p, .resting, t: nil, x: binX - 160, hop: f.hop)
            }
        }
    }

    /// A broom leaning on the wall by the bin, worn to one side.
    private func broom(_ p: Pen, x: CGFloat) {
        let b = p.moved(CGAffineTransform(translationX: x, y: Stage.ground).rotated(by: 0.22))
        b.line(.line([pt(0, -26), pt(0, -122)]), width: Ink.line * 1.2)
        let head = Path.blob([pt(-14, 0), pt(-11, -14), pt(-4, -28), pt(5, -28), pt(11, -12), pt(16, 0)])
        b.shape(head, Ink.kraft)
        b.inside(head) { inner in
            for k in 0..<6 { inner.detail(.line([pt(-10 + CGFloat(k) * 5, 0), pt(-6 + CGFloat(k) * 3, -20)]), width: Ink.detail * 0.7) }
        }
        b.shape(.soft([pt(-7, -32), pt(7, -32), pt(6, -25), pt(-6, -25)], radius: 1.5), Ink.coral)
    }
}

// MARK: - Uninstall Apps: the departure station

/// Apps as suitcases at a station. The largest apps wait on the floor; the selected ones sit on the
/// platform under the departure board. Hal, the porter, stands at the gate and flags each departure.
public struct StationScene: View {
    let packages: [SceneItem]
    let isMoving: Bool
    let reserve: CGFloat
    let tap: ((String) -> Void)?
    let tapWithCommand: ((String, Bool) -> Void)?

    public init(packages: [SceneItem], isMoving: Bool, reserve: CGFloat = 0, tap: ((String) -> Void)? = nil) {
        self.packages = packages; self.isMoving = isMoving; self.reserve = reserve; self.tap = tap; self.tapWithCommand = nil
    }

    public init(packages: [SceneItem], isMoving: Bool, reserve: CGFloat = 0, onSelect: @escaping (String, Bool) -> Void) {
        self.packages = packages; self.isMoving = isMoving; self.reserve = reserve; self.tap = { onSelect($0, false) }; self.tapWithCommand = onSelect
    }

    static func layout(_ packages: [SceneItem], width: CGFloat, reserve: CGFloat) -> [(SceneItem, CGFloat)] {
        let leaving = Array(packages.filter { $0.selected > 0 }.prefix(width < 520 ? 1 : 3))
        let platform = width - 50 - CGFloat(max(leaving.count, 1)) * 66, start = reserve + 130
        let waiting = packages.filter { $0.selected == 0 }.fitting(platform - start - 40, slot: 78)
        let step = (platform - start - 40) / CGFloat(max(waiting.count, 1))
        var placed = waiting.enumerated().map { ($1, start + step * (CGFloat($0) + 0.5)) }
        placed += leaving.enumerated().map { ($1, platform + 58 + CGFloat($0) * 64) }
        return placed
    }

    @Environment(\.colorScheme) private var scheme

    public var body: some View {
        if PixelArt.room(.station, dark: scheme == .dark) != nil {
            InteractiveStationScene(packages: packages, isMoving: isMoving) { id, cmd in
                if let tapWithCommand { tapWithCommand(id, cmd) } else { tap?(id) }
            }
        } else {
            proceduralBody
        }
    }

    @ViewBuilder
    private var proceduralBody: some View {
        let leaving = packages.contains { $0.selected > 0 }
        SceneFrame(readings: Readings(packages.map(\.weight)), live: isMoving, react: isMoving ? 2 : leaving ? 1 : 0,
                   hit: { point, width in Self.layout(packages, width: width, reserve: reserve).first { abs($1 - point.x) < 34 && point.y > 80 }?.0.id },
                   tap: tap) { p, f in
            let width = f.width, t = f.t
            let leavingCount = min(packages.filter { $0.selected > 0 }.count, width < 520 ? 1 : 3)
            let platform = width - 50 - CGFloat(max(leavingCount, 1)) * 66
            // The station's great arched window, flat cobalt with printed dots and two mullions.
            let ax = (reserve + 130 + platform) / 2, aw = min(platform - reserve - 120, 260)
            let arch = Path.curve(pt(ax - aw / 2, Stage.ground), [
                (pt(ax - aw / 2, 70), pt(ax - aw / 2 + 10, 14), pt(ax, 12)),
                (pt(ax + aw / 2 - 8, 14), pt(ax + aw / 2, 72), pt(ax + aw / 2, Stage.ground)),
            ])
            Stage.backdrop(p, arch, f.block(Ink.cobaltLight), dots: f.block(Ink.cobalt.opacity(0.35)), toward: pt(ax, 12))
            if !p.isShadow {
                for dx in [-aw * 0.17, aw * 0.17] {
                    p.context.stroke(.line([pt(ax + dx, 30), pt(ax + dx, Stage.ground)]), with: .color(f.block(Ink.cobalt.opacity(0.5))), style: Pen.round(3))
                }
                p.context.stroke(.line([pt(ax - aw / 2, 96), pt(ax + aw / 2, 96)]), with: .color(f.block(Ink.cobalt.opacity(0.5))), style: Pen.round(3))
            }
            // The platform and the departure board: a suitcase and an arrow out.
            p.shape(.soft([pt(platform, 158), pt(width + 10, 157), pt(width + 10, Stage.ground), pt(platform + 4, Stage.ground)], radius: 3), Ink.steel)
            p.hatch(Path(CGRect(x: platform, y: 166, width: width - platform + 10, height: 24)), inside: .soft([pt(platform, 158), pt(width + 10, 157), pt(width + 10, Stage.ground), pt(platform + 4, Stage.ground)], radius: 3), spacing: 3.4)
            p.detail(.line([pt(platform + 6, 164), pt(width, 163.5)]))
            let board = width - 54
            p.line(.line([pt(board - 26, -2), pt(board - 26, 20)]), width: Ink.detail)
            p.line(.line([pt(board + 26, -2), pt(board + 26, 20)]), width: Ink.detail)
            let sign = Path.soft([pt(board - 42, 20), pt(board + 42, 18), pt(board + 43, 52), pt(board - 41, 54)], radius: 4)
            p.shape(sign, Ink.navy)
            p.exact.shape(.soft([pt(board + 10, 27), pt(board + 30, 27), pt(board + 30, 45), pt(board + 10, 45)], radius: 2), Ink.mustard)
            p.line(.line([pt(board - 30, 36), pt(board - 2, 36)]), width: Ink.line)
            p.line(.line([pt(board - 10, 29), pt(board - 2, 36), pt(board - 10, 43)]))
            if !p.isShadow {
                p.context.stroke(.line([pt(board - 30, 36), pt(board - 2, 36)]), with: .color(Ink.card), style: Pen.round(Ink.line * 0.5))
            }

            let palette = [Ink.cobalt, Ink.tangerine, Ink.mint, Ink.coral, Ink.cobaltLight]
            for (index, (item, x)) in Self.layout(packages, width: width, reserve: reserve).enumerated() {
                let weight = f.r[packages.firstIndex(of: item) ?? 0]
                let side = 30 + 44 * CGFloat(weight.squareRoot())
                let onPlatform = item.selected > 0
                let ground: CGFloat = onPlatform ? 158 : Stage.ground
                let lift = isMoving && onPlatform ? max(0, sin(t * 3 + Double(index))) * 3 : onPlatform ? f.hop * 0.5 : 0
                Stage.suitcase(p, x: x, width: side * 0.95, height: side * 0.72, ground: ground - lift, color: onPlatform ? Ink.mustard : palette[index % palette.count],
                               seed: index, lean: onPlatform ? 0 : (index.isMultiple(of: 2) ? -2 : 3))
                // A departing case's tag hangs on the platform's edge, clear of Hal's flag.
                Stage.label(p, Stage.short(item.title, 13), item.detail, at: onPlatform ? pt(x, 174) : pt(x, ground - lift - side * 0.72 - 26),
                            tilt: index.isMultiple(of: 2) ? -3 : 2.5, accent: onPlatform ? Ink.mustard : Ink.card)
            }
            // Hal at the gate: flag up while anything is leaving, waving while it goes.
            Stage.at(p, x: platform + 2, ground: 158, scale: 0.8, facingLeft: true) { Cast.heron($0, waving: leaving || isMoving, t: isMoving ? t : nil) }
            Stage.roly(p, isMoving ? .working : leaving ? .discovering : .idle, t: isMoving ? t : nil, x: reserve + 62, scale: 0.75, hop: f.hop)
        }
    }
}

// MARK: - Disk Usage: the warehouse

/// The folder on screen as a store room: each item a container sized by its real share. Folders are
/// crates, files are jars. Ottilie the archivist climbs the biggest one; it is the one worth a look.
public struct WarehouseScene: View {
    let containers: [SceneItem]
    let diskPercent: Double
    let isScanning: Bool
    let reserve: CGFloat
    let paperOverride: Color?
    let tap: ((String) -> Void)?

    public init(containers: [SceneItem], diskPercent: Double = 0, isScanning: Bool, reserve: CGFloat = 0, paperOverride: Color? = nil, tap: ((String) -> Void)? = nil) {
        self.containers = containers; self.diskPercent = diskPercent; self.isScanning = isScanning; self.reserve = reserve; self.paperOverride = paperOverride; self.tap = tap
    }

    static func shown(_ containers: [SceneItem], width: CGFloat, reserve: CGFloat) -> [SceneItem] {
        containers.fitting(width - 30 - reserve - 140, slot: 84)
    }

    static func slots(_ count: Int, width: CGFloat, reserve: CGFloat) -> [CGFloat] {
        let start = reserve + 140, end = width - 30
        let step = (end - start) / CGFloat(max(count, 1))
        return (0..<count).map { start + step * (CGFloat($0) + 0.5) }
    }

    @Environment(\.colorScheme) private var scheme

    public var body: some View {
        if PixelArt.room(.warehouse, dark: scheme == .dark) != nil {
            InteractiveWarehouseScene(containers: containers, diskPercent: diskPercent, isScanning: isScanning, reserve: reserve, paperOverride: paperOverride, tap: tap)
        } else {
            proceduralBody
        }
    }

    private var proceduralBody: some View {
        SceneFrame(readings: Readings(containers.map(\.weight)), live: isScanning, react: isScanning ? 1 : 0,
                   hit: { point, width in
                       let shown = Self.shown(containers, width: width, reserve: reserve)
                       return zip(shown, Self.slots(shown.count, width: width, reserve: reserve)).first { abs($1 - point.x) < 45 }?.0.id },
                   tap: tap) { p, f in
            let width = f.width
            let shown = Self.shown(containers, width: width, reserve: reserve)
            let xs = Self.slots(shown.count, width: width, reserve: reserve)
            let step = xs.count > 1 ? xs[1] - xs[0] : 120
            // The store room's racking behind, flat, and a mint block where the light falls.
            let block = Path(CGRect(x: reserve + 30, y: -10, width: max(width * 0.62 - reserve, 120), height: Stage.ground + 10))
            Stage.backdrop(p, block, f.block(Ink.mint), dots: f.block(Ink.mintDeep.opacity(0.55)), toward: pt(reserve + 40, 30))
            if !p.isShadow {
                let rack = Ink.navy.opacity(f.dark ? 0.6 : 0.22)
                var rx = reserve + 120
                while rx < width {
                    p.context.stroke(.line([pt(rx, 8), pt(rx + 1, Stage.ground)]), with: .color(rack), style: Pen.round(5))
                    rx += 150
                }
                for ry in [44.0, 104] { p.context.stroke(.line([pt(reserve + 110, ry), pt(width, ry - 2)]), with: .color(rack), style: Pen.round(4)) }
            }

            var tallest: (x: CGFloat, h: CGFloat, w: CGFloat) = (0, 0, 0)
            for (index, (item, x)) in zip(shown, xs).enumerated() {
                let weight = CGFloat(f.r[containers.firstIndex(of: item) ?? 0]), h = 24 + 120 * weight, w = min(step - 14, 34 + 70 * weight.squareRoot())
                let selected = item.selected > 0
                if item.extra > 0 {
                    Stage.crate(p, x: x, width: w, height: h, selected: selected)
                } else {
                    jar(p, x: x, width: w, height: h, color: selected ? Ink.mustard : index.isMultiple(of: 2) ? Ink.cobaltLight : Ink.tangerine)
                }
                if h > tallest.h { tallest = (x, h, w) }
                Stage.label(p, Stage.short(item.title, 14), item.detail, at: pt(x, max(Stage.ground - h - 22, 22)), tilt: index.isMultiple(of: 2) ? -2.5 : 2,
                            accent: selected ? Ink.mustard : Ink.card)
            }
            let t: Double? = isScanning ? f.t : nil
            if tallest.h > 70 {
                // Up the side of the biggest one, with a shine where she has been.
                let side = tallest.x - tallest.w / 2 - 1
                if !p.isShadow {
                    p.context.stroke(.curve(pt(side - 1, Stage.ground), [(pt(side - 3, Stage.ground - 20), pt(side + 1, Stage.ground - 40), pt(side - 1, Stage.ground - tallest.h * 0.3 + 30))], close: false),
                                     with: .color(Ink.cobaltLight), style: Pen.round(2.4))
                }
                let climb = p.moved(CGAffineTransform(translationX: side, y: Stage.ground - tallest.h * 0.3 - f.hop).rotated(by: -.pi / 2).scaledBy(x: 0.85, y: 0.85), scale: 0.85)
                Cast.snail(climb, searching: isScanning, t: t)
            } else {
                Stage.at(p, x: reserve + 72, ground: Stage.ground - f.hop, scale: 0.95) { Cast.snail($0, searching: isScanning, t: t) }
            }
        }
    }

    /// A storage jar for a file: round-shouldered, a lid, and a level line.
    private func jar(_ p: Pen, x: CGFloat, width w: CGFloat, height h: CGFloat, color: Color) {
        let g = Stage.ground, top = g - h
        let body = Path.blob([pt(x - w / 2, g - 2), pt(x - w / 2 - 1, top + 12), pt(x - w * 0.3, top + 2), pt(x + w * 0.3, top + 2), pt(x + w / 2 + 1, top + 12), pt(x + w / 2, g - 2), pt(x, g + 1)])
        p.shape(body, color)
        p.halftone(Path(CGRect(x: x, y: top, width: w, height: h)), inside: body, Ink.ink.opacity(0.35), toward: pt(x + w / 2, g), spacing: 3.6, size: 1.5)
        p.shape(.soft([pt(x - w * 0.36, top - 6), pt(x + w * 0.36, top - 7), pt(x + w * 0.36, top + 3), pt(x - w * 0.36, top + 3)], radius: 2), Ink.navy)
        if h > 44 {
            p.shape(.soft([pt(x - w * 0.3, top + h * 0.3), pt(x + w * 0.3, top + h * 0.3 - 1), pt(x + w * 0.3, top + h * 0.3 + 12), pt(x - w * 0.3, top + h * 0.3 + 12)], radius: 1.5), Ink.card)
        }
    }
}

// MARK: - Processes: the control room

/// The busiest apps as boilers. The dial reads the app's real CPU, the window its memory, and the
/// chimney puffs harder the more it works. Volt, the engineer, minds them; he worries at a busy core.
public struct ControlRoomScene: View {
    let machines: [SceneItem]
    let reserve: CGFloat
    let activeID: String?
    let tap: ((String) -> Void)?

    /// For each machine: `weight` is CPU (1 = one full core or more), `extra` memory against the largest.
    public init(machines: [SceneItem], reserve: CGFloat = 0, activeID: String? = nil, tap: ((String) -> Void)? = nil) {
        self.machines = machines; self.reserve = reserve; self.activeID = activeID; self.tap = tap
    }

    @Environment(\.colorScheme) private var scheme

    public var body: some View {
        if PixelArt.room(.control, dark: scheme == .dark) != nil {
            InteractiveControlRoomScene(machines: machines, activeID: activeID, tap: tap)
        } else {
            proceduralBody
        }
    }

    @ViewBuilder
    private var proceduralBody: some View {
        let alarm = machines.first?.weight ?? 0
        SceneFrame(readings: Readings(machines.flatMap { [$0.weight, $0.extra] }), live: false, react: alarm > 0.8 ? 1 : 0) { p, f in
            let width = f.width
            let start = reserve + 130, room = max(Int((width - start - 20) / 92), 1)
            let machines = Array(machines.prefix(room)), step = (width - start - 20) / CGFloat(max(machines.count, 1))
            // A tangerine block high on the wall, and the pipe that joins the boilers.
            let block = Path(CGRect(x: start - 70, y: -10, width: width - start + 90, height: 76))
            Stage.backdrop(p, block, f.block(Ink.tangerine), dots: f.block(Ink.tangerineDeep.opacity(0.6)), toward: pt(width, 0))
            Stage.tube(p, .line([pt(start - 40, 30), pt(width + 10, 28)]), width: 7, Ink.steel)
            let colors = [Ink.cobalt, Ink.mintDeep, Ink.steel, Ink.navy]
            for (index, item) in machines.enumerated() {
                let x = start + step * (CGFloat(index) + 0.5), cpu = f.r[index * 2], memory = f.r[index * 2 + 1]
                // A boiler's size is its app's real memory against the largest: big apps are big machines.
                let h = 84 + 44 * CGFloat(min(memory, 1).squareRoot())
                boiler(p, x: x, width: min(step - 18, 92), height: h, cpu: cpu, memory: memory, color: colors[index % colors.count], index: index)
                Stage.label(p, Stage.short(item.title, 13), item.detail, at: pt(x, Stage.ground - h - 20), tilt: index.isMultiple(of: 2) ? -2.5 : 2)
            }
            // Volt on an upturned crate, so he can read the dials.
            Stage.crate(p, x: reserve + 64, width: 62, height: 22)
            Stage.at(p, x: reserve + 62, ground: Stage.ground - 22 - f.hop, scale: 1.3) { Cast.frog($0, alarm: CGFloat(alarm)) }
        }
    }

    private func boiler(_ p: Pen, x: CGFloat, width w: CGFloat, height h: CGFloat, cpu: Double, memory: Double, color: Color, index: Int) {
        let g = Stage.ground, top = g - h
        // The flue up to the pipe, with puffs for a busy app.
        Stage.tube(p, .line([pt(x + w * 0.22, top + 4), pt(x + w * 0.22, 30)]), width: 6, Ink.steel)
        let puffs = cpu > 0.8 ? 2 : cpu > 0.2 ? 1 : 0
        for k in 0..<puffs {
            let c = pt(x + w * 0.22 + 10 + CGFloat(k) * 12, 16 - CGFloat(k) * 6), r: CGFloat = 6 + CGFloat(k) * 2
            p.shape(.blob([pt(c.x - r, c.y), pt(c.x - r * 0.3, c.y - r), pt(c.x + r, c.y - r * 0.3), pt(c.x + r * 0.5, c.y + r * 0.8), pt(c.x - r * 0.6, c.y + r * 0.7)]), Ink.card)
        }
        for dx in [-w * 0.3, w * 0.3] { p.shape(.soft([pt(x + dx - 5, g - 8), pt(x + dx + 5, g - 8), pt(x + dx + 6, g), pt(x + dx - 6, g)], radius: 1.5), Ink.ink) }
        let body = Path.blob([pt(x - w / 2, g - 6), pt(x - w / 2 - 1, top + 28), pt(x - w * 0.36, top + 4), pt(x, top - 2), pt(x + w * 0.36, top + 4), pt(x + w / 2 + 1, top + 28), pt(x + w / 2, g - 6), pt(x, g - 4)])
        p.shape(body, color)
        p.halftone(Path(CGRect(x: x + w * 0.1, y: top, width: w, height: h)), inside: body, Ink.ink.opacity(0.4), toward: pt(x + w / 2, g), spacing: 3.8, size: 1.6)
        // Rivets along the seam.
        p.inside(body) { inner in
            inner.detail(.line([pt(x - w / 2, top + 36), pt(x + w / 2, top + 35)]))
            for k in 0..<5 { inner.context.fill(.oval(pt(x - w * 0.4 + CGFloat(k) * w * 0.2, top + 30), 2.6, 2.6), with: .color(Ink.ink.opacity(0.7))) }
        }
        // Dial: CPU.
        let dial = pt(x - w * 0.16, top + 18)
        if index == 0 {
            // The busiest one wears a coral band: it is the one to watch.
            p.inside(body) { inner in inner.context.fill(Path(CGRect(x: x - w, y: g - 22, width: w * 2, height: 8)), with: .color(Ink.coral)) }
        }
        p.shape(.oval(dial, 28, 27), Ink.card)
        let a = (-110 + min(cpu, 1) * 220) * .pi / 180
        p.line(.line([dial, pt(dial.x + sin(a) * 10, dial.y - cos(a) * 10)]), width: Ink.detail * 1.3)
        // Window: memory, a level of mint behind the glass.
        let glass = Path.soft([pt(x + w * 0.1, top + 40), pt(x + w * 0.36, top + 40), pt(x + w * 0.36, g - 16), pt(x + w * 0.1, g - 16)], radius: 5)
        p.shape(glass, Ink.card)
        p.shade(Path(CGRect(x: x, y: g - 16 - (h - 56) * CGFloat(min(memory, 1)), width: w, height: h)), inside: glass, Ink.mint)
        // Light: coral when the app keeps a core busy, mustard when working, dark when idle.
        p.shape(.oval(pt(x - w * 0.18, g - 36), 13, 13), cpu > 0.8 ? Ink.coral : cpu > 0.05 ? Ink.mustard : Ink.navy)
    }
}

// MARK: - Start and empty states

/// A corner of the room for a page with nothing to show yet: the page's object, Roly beside it,
/// a colour block behind them and one small odd thing. One composition, used by every start page.
public struct CornerScene: View {
    let object: ArtObject
    let pose: RolyPose
    @Environment(\.colorScheme) private var scheme

    public init(_ object: ArtObject, pose: RolyPose = .idle) {
        self.object = object; self.pose = pose
    }

    public var body: some View {
        if PixelArt.icon(object) != nil, PixelArt.roly(pose, dark: scheme == .dark) != nil {
            HStack(alignment: .bottom, spacing: 28) {
                PixelBadgeView(icon: object)
                    .frame(width: 72, height: 72)
                RolyView(pose, animates: false)
                    .frame(width: 148, height: 112)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .accessibilityHidden(true)
        } else {
            let object = object, pose = pose
            SceneFrame(readings: Readings([]), live: pose.loops) { p, f in
                let mid = f.width / 2
                let tones = [Ink.cobaltLight, Ink.mustard, Ink.mint, Ink.coral, Ink.tangerine]
                let tone = tones[ArtObject.allCases.firstIndex(of: object).map { $0 % tones.count } ?? 0]
                Stage.backdrop(p, .oval(pt(mid + 60, 92), 210, 200), f.block(tone), dots: f.block(Ink.card.opacity(0.55)), toward: pt(mid + 160, 0))
                Stage.shelf(p, x: mid - 170, y: 72, width: 100)
                Stage.lamp(p, x: mid + 118, color: Ink.mustard)
                Stage.plant(p, x: mid - 196, size: 0.85)
                Stage.object(p, object, x: mid + 54, size: 118)
                Stage.roly(p, pose, t: pose.loops ? f.t : nil, x: mid - 56, scale: 1.05)
                if object == .dustBall { Stage.clutter(p, .fuzz, x: mid + 126, size: 9, look: -1, seed: 2) }
            }
        }
    }
}

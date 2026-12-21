// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SpriteKit
import SwiftUI

// MARK: - Procedural 16-Bit Utility Prop Textures (Cached Once, GPU Batched)

extension BaseDioramaSKScene {
    static func postalSignTexture(dark: Bool) -> SKTexture {
        let suffix = dark ? "d" : "l"
        return PixelArt.proceduralTexture(key: "sk-postal-sign-\(suffix)", width: 18, height: 22) { ctx, _, _ in
            func px(_ x: Int, _ topY: Int, _ w: Int = 1, _ h: Int = 1, _ r: CGFloat, _ g: CGFloat, _ b: CGFloat) {
                ctx.setFillColor(CGColor(red: r, green: g, blue: b, alpha: 1))
                ctx.fill(CGRect(x: x, y: 22 - topY - h, width: w, height: h))
            }
            let ink: (CGFloat, CGFloat, CGFloat) = dark ? (0.08, 0.07, 0.07) : (0.17, 0.12, 0.10)
            let post: (CGFloat, CGFloat, CGFloat) = dark ? (0.42, 0.34, 0.25) : (0.52, 0.39, 0.26)
            let brass: (CGFloat, CGFloat, CGFloat) = dark ? (0.86, 0.68, 0.30) : (0.78, 0.58, 0.22)
            let panel: (CGFloat, CGFloat, CGFloat) = dark ? (0.18, 0.35, 0.44) : (0.14, 0.43, 0.55)
            let cream: (CGFloat, CGFloat, CGFloat) = (0.96, 0.93, 0.86)

            // Stand base & pole
            px(5, 20, 8, 2, ink.0, ink.1, ink.2)
            px(6, 19, 6, 1, post.0, post.1, post.2)
            px(8, 2, 2, 18, ink.0, ink.1, ink.2)
            px(8, 3, 1, 16, post.0, post.1, post.2)
            // Brass top finial
            px(7, 0, 4, 2, ink.0, ink.1, ink.2)
            px(8, 1, 2, 1, brass.0, brass.1, brass.2)
            // Teal postal plaque
            px(1, 3, 16, 10, ink.0, ink.1, ink.2)
            px(2, 4, 14, 8, panel.0, panel.1, panel.2)
            px(2, 4, 14, 1, brass.0, brass.1, brass.2)
            px(2, 11, 14, 1, brass.0, brass.1, brass.2)
            // Little envelope & down arrow icon
            px(4, 6, 7, 4, cream.0, cream.1, cream.2)
            px(5, 7, 1, 1, panel.0, panel.1, panel.2)
            px(7, 8, 1, 1, panel.0, panel.1, panel.2)
            px(9, 7, 1, 1, panel.0, panel.1, panel.2)
            px(12, 6, 2, 3, brass.0, brass.1, brass.2)
            px(11, 8, 4, 1, brass.0, brass.1, brass.2)
            px(12, 9, 2, 1, brass.0, brass.1, brass.2)
        }
    }

    static func relayPanelTexture(dark: Bool) -> SKTexture {
        let suffix = dark ? "d" : "l"
        return PixelArt.proceduralTexture(key: "sk-relay-panel-\(suffix)", width: 16, height: 20) { ctx, _, _ in
            func px(_ x: Int, _ topY: Int, _ w: Int = 1, _ h: Int = 1, _ r: CGFloat, _ g: CGFloat, _ b: CGFloat) {
                ctx.setFillColor(CGColor(red: r, green: g, blue: b, alpha: 1))
                ctx.fill(CGRect(x: x, y: 20 - topY - h, width: w, height: h))
            }
            let ink: (CGFloat, CGFloat, CGFloat) = dark ? (0.07, 0.06, 0.06) : (0.16, 0.12, 0.10)
            let body: (CGFloat, CGFloat, CGFloat) = dark ? (0.24, 0.25, 0.30) : (0.44, 0.44, 0.48)
            let face: (CGFloat, CGFloat, CGFloat) = dark ? (0.17, 0.18, 0.23) : (0.86, 0.83, 0.77)
            let brass: (CGFloat, CGFloat, CGFloat) = dark ? (0.84, 0.65, 0.30) : (0.72, 0.52, 0.20)
            let slit: (CGFloat, CGFloat, CGFloat) = dark ? (0.09, 0.10, 0.13) : (0.28, 0.26, 0.24)

            px(1, 1, 14, 18, ink.0, ink.1, ink.2)
            px(2, 2, 12, 16, body.0, body.1, body.2)
            px(3, 3, 10, 12, face.0, face.1, face.2)
            // Corner brass rivets
            px(2, 2, 1, 1, brass.0, brass.1, brass.2)
            px(13, 2, 1, 1, brass.0, brass.1, brass.2)
            px(2, 16, 1, 1, brass.0, brass.1, brass.2)
            px(13, 16, 1, 1, brass.0, brass.1, brass.2)
            // Recessed switch bay & louver slits
            px(6, 7, 4, 6, slit.0, slit.1, slit.2)
            px(7, 8, 2, 4, brass.0, brass.1, brass.2)
            px(4, 16, 8, 1, slit.0, slit.1, slit.2)
            // Feet
            px(2, 18, 3, 2, ink.0, ink.1, ink.2)
            px(11, 18, 3, 2, ink.0, ink.1, ink.2)
        }
    }

    static func brassCogTexture(dark: Bool, teeth: Int = 8) -> SKTexture {
        let suffix = dark ? "d" : "l"
        return PixelArt.proceduralTexture(key: "sk-cog-\(teeth)-\(suffix)", width: 18, height: 18) { ctx, _, _ in
            func px(_ x: Int, _ topY: Int, _ w: Int = 1, _ h: Int = 1, _ r: CGFloat, _ g: CGFloat, _ b: CGFloat) {
                ctx.setFillColor(CGColor(red: r, green: g, blue: b, alpha: 1))
                ctx.fill(CGRect(x: x, y: 18 - topY - h, width: w, height: h))
            }
            let ink: (CGFloat, CGFloat, CGFloat) = dark ? (0.09, 0.08, 0.07) : (0.17, 0.12, 0.10)
            let brass: (CGFloat, CGFloat, CGFloat) = dark ? (0.85, 0.66, 0.31) : (0.76, 0.56, 0.22)
            let shine: (CGFloat, CGFloat, CGFloat) = dark ? (0.98, 0.85, 0.50) : (0.93, 0.78, 0.42)
            let shade: (CGFloat, CGFloat, CGFloat) = dark ? (0.55, 0.40, 0.18) : (0.52, 0.36, 0.14)

            // Outer teeth
            px(7, 0, 4, 2, ink.0, ink.1, ink.2); px(8, 1, 2, 1, shine.0, shine.1, shine.2)
            px(7, 16, 4, 2, ink.0, ink.1, ink.2); px(8, 16, 2, 1, shade.0, shade.1, shade.2)
            px(0, 7, 2, 4, ink.0, ink.1, ink.2); px(1, 8, 1, 2, brass.0, brass.1, brass.2)
            px(16, 7, 2, 4, ink.0, ink.1, ink.2); px(16, 8, 1, 2, shade.0, shade.1, shade.2)
            // Diagonal teeth
            px(2, 2, 3, 3, ink.0, ink.1, ink.2); px(3, 3, 1, 1, shine.0, shine.1, shine.2)
            px(13, 2, 3, 3, ink.0, ink.1, ink.2); px(14, 3, 1, 1, brass.0, brass.1, brass.2)
            px(2, 13, 3, 3, ink.0, ink.1, ink.2); px(3, 14, 1, 1, brass.0, brass.1, brass.2)
            px(13, 13, 3, 3, ink.0, ink.1, ink.2); px(14, 14, 1, 1, shade.0, shade.1, shade.2)
            // Gear ring
            px(4, 2, 10, 14, ink.0, ink.1, ink.2)
            px(2, 4, 14, 10, ink.0, ink.1, ink.2)
            px(5, 3, 8, 12, brass.0, brass.1, brass.2)
            px(3, 5, 12, 8, brass.0, brass.1, brass.2)
            px(5, 3, 5, 2, shine.0, shine.1, shine.2)
            px(8, 13, 5, 2, shade.0, shade.1, shade.2)
            // Center axle cutout
            px(7, 7, 4, 4, ink.0, ink.1, ink.2)
            px(8, 8, 2, 2, shade.0, shade.1, shade.2)
        }
    }

    static func coffeeMugTexture(dark: Bool, warm: Bool) -> SKTexture {
        let suffix = "\(dark ? "d" : "l")-\(warm ? "w" : "c")"
        return PixelArt.proceduralTexture(key: "sk-coffee-\(suffix)", width: 16, height: 16) { ctx, _, _ in
            func px(_ x: Int, _ topY: Int, _ w: Int = 1, _ h: Int = 1, _ r: CGFloat, _ g: CGFloat, _ b: CGFloat) {
                ctx.setFillColor(CGColor(red: r, green: g, blue: b, alpha: 1))
                ctx.fill(CGRect(x: x, y: 16 - topY - h, width: w, height: h))
            }
            let ink: (CGFloat, CGFloat, CGFloat) = dark ? (0.08, 0.07, 0.06) : (0.17, 0.12, 0.10)
            let cup: (CGFloat, CGFloat, CGFloat) = warm
                ? (dark ? (0.86, 0.42, 0.32) : (0.76, 0.28, 0.20))
                : (dark ? (0.62, 0.60, 0.56) : (0.86, 0.82, 0.75))
            let shade: (CGFloat, CGFloat, CGFloat) = warm
                ? (dark ? (0.64, 0.26, 0.20) : (0.54, 0.18, 0.12))
                : (dark ? (0.44, 0.42, 0.38) : (0.68, 0.64, 0.56))
            let coffee: (CGFloat, CGFloat, CGFloat) = (0.31, 0.18, 0.11)
            let cream: (CGFloat, CGFloat, CGFloat) = (0.97, 0.94, 0.88)

            // Coaster
            px(1, 14, 12, 2, ink.0, ink.1, ink.2)
            px(2, 14, 10, 1, shade.0, shade.1, shade.2)
            // Mug body
            px(2, 4, 10, 10, ink.0, ink.1, ink.2)
            px(3, 6, 8, 7, cup.0, cup.1, cup.2)
            px(8, 6, 3, 7, shade.0, shade.1, shade.2)
            px(4, 7, 1, 4, cream.0, cream.1, cream.2)
            // Rim & coffee surface
            px(3, 5, 8, 1, coffee.0, coffee.1, coffee.2)
            px(2, 4, 10, 1, cream.0, cream.1, cream.2)
            // Handle
            px(12, 6, 3, 6, ink.0, ink.1, ink.2)
            px(12, 7, 2, 4, cup.0, cup.1, cup.2)
            px(12, 8, 1, 2, ink.0, ink.1, ink.2)
        }
    }

    static func signalMastTexture(dark: Bool, online: Bool) -> SKTexture {
        let suffix = "\(dark ? "d" : "l")-\(online ? "on" : "off")"
        return PixelArt.proceduralTexture(key: "sk-mast-\(suffix)", width: 16, height: 22) { ctx, _, _ in
            func px(_ x: Int, _ topY: Int, _ w: Int = 1, _ h: Int = 1, _ r: CGFloat, _ g: CGFloat, _ b: CGFloat) {
                ctx.setFillColor(CGColor(red: r, green: g, blue: b, alpha: 1))
                ctx.fill(CGRect(x: x, y: 22 - topY - h, width: w, height: h))
            }
            let ink: (CGFloat, CGFloat, CGFloat) = dark ? (0.08, 0.07, 0.06) : (0.16, 0.12, 0.10)
            let metal: (CGFloat, CGFloat, CGFloat) = dark ? (0.58, 0.62, 0.70) : (0.42, 0.45, 0.50)
            let brass: (CGFloat, CGFloat, CGFloat) = dark ? (0.85, 0.66, 0.30) : (0.76, 0.56, 0.22)
            let lamp: (CGFloat, CGFloat, CGFloat) = online
                ? (dark ? (0.42, 0.85, 0.64) : (0.20, 0.62, 0.42))
                : (dark ? (0.52, 0.48, 0.44) : (0.62, 0.58, 0.52))

            // Tripod base
            px(2, 20, 12, 2, ink.0, ink.1, ink.2)
            px(3, 18, 10, 2, metal.0, metal.1, metal.2)
            // Mast & crossbars
            px(7, 4, 2, 15, ink.0, ink.1, ink.2)
            px(7, 5, 1, 13, metal.0, metal.1, metal.2)
            px(4, 13, 8, 2, ink.0, ink.1, ink.2)
            px(5, 13, 6, 1, brass.0, brass.1, brass.2)
            px(5, 9, 6, 2, ink.0, ink.1, ink.2)
            px(6, 9, 4, 1, brass.0, brass.1, brass.2)
            // Beacon bulb
            px(6, 1, 4, 4, ink.0, ink.1, ink.2)
            px(7, 2, 2, 2, lamp.0, lamp.1, lamp.2)
        }
    }
}

// MARK: - 1. Updates: Postal Parcel Dock SKScene

@MainActor
final class UpdatesDockSKScene: BaseDioramaSKScene {
    struct State: Equatable {
        var items: [SceneItem] = []
        var isChecking: Bool = false
        var isUpdating: Bool = false
        var hasChecked: Bool = false
        var reserve: CGFloat = 0
        var dark: Bool = false
        var quiet: Bool = false
    }

    var state = State()
    var onHoverChange: ((String?) -> Void)?
    var onTap: ((String) -> Void)?

    private var chevron: SKSpriteNode?
    private var rolyNode: SKSpriteNode?
    private var rolyShadow: SKSpriteNode?
    private var halNode: SKSpriteNode?
    private var parcelNodes: [String: (sprite: SKSpriteNode, cx: CGFloat, topY: CGFloat)] = [:]
    private var rolyHomeX: CGFloat = 60
    private var rolyHeight: CGFloat = 52
    private var stageLeft: CGFloat = 24
    private var parcelsRight: CGFloat = 380
    private var patrolTime: TimeInterval = 0
    private var lastUpdateTime: TimeInterval = 0
    private var sparkleTimer: TimeInterval = 0
    private var hasBuilt = false

    func apply(_ newState: State, size: CGSize) {
        let needsRebuild = !hasBuilt || newState != state || size != lastSize
        state = newState
        dark = newState.dark
        if needsRebuild {
            lastSize = size
            rebuild(size: size)
        }
    }

    private func rebuild(size: CGSize) {
        hasBuilt = true
        removeAllChildren()
        hotspots.removeAll()
        parcelNodes.removeAll()

        let W = size.width
        let H = size.height
        let g = DioramaLayout.stationGeometry(width: W, height: H)
        let hasTags = !state.quiet && !state.items.isEmpty
        let floorY = H * (hasTags ? 0.77 : 0.84)
        let groundSK = skY(floorY)
        let platformSK = skY(state.quiet ? floorY : g.platformY)
        let s = min(1.0, max(0.60, H / 160.0))
        stageLeft = state.reserve > 0 ? state.reserve + 26 : 24
        let halX = max(stageLeft + 150, max(g.platformStepX + 30 * s, W - 78 * s)).rounded()
        let signX = min(W - 24 * s, halX + 38 * s).rounded()
        parcelsRight = max(stageLeft + 100, min(g.platformStepX - 24 * s, halX - 54 * s))

        if !state.quiet {
            let atm = SKNode()
            addChild(atm)
            buildAtmosphere(in: CGRect(x: stageLeft, y: groundSK + 16, width: max(50, W - stageLeft - 16), height: max(30, H - groundSK - 20)), dark: dark, parent: atm)
        }

        let ch = makeInspectChevron(dark: dark)
        addChild(ch)
        chevron = ch

        // Postal dock sign grounded on the raised stone platform beside Hal
        let signTex = Self.postalSignTexture(dark: dark)
        let sign = makeFloorSprite(texture: signTex, height: 48 * s, zPosition: 9)
        sign.position = CGPoint(x: signX, y: platformSK)
        let ss = makeFloorShadow(width: 24 * s, height: 4, dark: dark, zPosition: 5)
        ss.position = CGPoint(x: signX, y: platformSK - 2)
        addChild(ss)
        addChild(sign)

        // Hal the Heron Porter supervising on the raised stone platform under the → sign
        let halMember: CastMember = (state.isUpdating || !state.items.isEmpty) ? .halWaving : .halIdle
        let halTexs = PixelArt.castTextures(halMember, dark: dark)
        if let f = halTexs.first {
            let halH = (62 * s).rounded()
            let hal = makeFloorSprite(texture: f, height: halH, zPosition: 14)
            hal.position = CGPoint(x: halX, y: platformSK)
            let hs = makeFloorShadow(width: hal.size.width * 0.72, height: 4, dark: dark, zPosition: 6)
            hs.position = CGPoint(x: halX, y: platformSK - 2)
            addChild(hs)
            addChild(hal)
            halNode = hal
            applyFrameLoop(to: hal, textures: halTexs, timePerFrame: halMember == .halWaving ? 0.24 : 0.70)
            hotspots.append(Hotspot(id: "hal", rect: CGRect(x: halX - 24 * s, y: platformSK, width: 48 * s, height: halH + 6)))
        }

        let shown = Array(state.items.prefix(5))
        if !shown.isEmpty {
            let centers = DioramaLayout.slots(count: shown.count, minX: stageLeft + 52 * s, maxX: parcelsRight)
            for (idx, pair) in zip(shown, centers).enumerated() {
                let item = pair.0
                let cx = pair.1.rounded()
                let propKind: DioramaProp = switch idx % 3 {
                case 0: .parcelTaped
                case 1: .suitcaseCobalt
                default: .suitcaseCoral
                }
                guard let tex = PixelArt.texture(propKind.rawValue, dark: dark) else { continue }
                let h = (42 * s).rounded()
                let sp = makeFloorSprite(texture: tex, height: h, zPosition: 12)
                sp.position = CGPoint(x: cx, y: groundSK)
                let ps = makeFloorShadow(width: sp.size.width * 0.84, height: 4, dark: dark, zPosition: 6)
                ps.position = CGPoint(x: cx, y: groundSK - 2)
                addChild(ps)
                addChild(sp)
                if state.isUpdating && idx == 0 {
                    let bounce = SKAction.repeatForever(SKAction.sequence([
                        SKAction.moveBy(x: 0, y: 5, duration: 0.18),
                        SKAction.moveBy(x: 0, y: -5, duration: 0.18),
                    ]))
                    sp.run(bounce)
                }
                parcelNodes[item.id] = (sprite: sp, cx: cx, topY: groundSK + h)
                hotspots.append(Hotspot(id: item.id, rect: CGRect(x: cx - 32 * s, y: groundSK, width: 64 * s, height: h + 10)))
            }
            rolyHomeX = (stageLeft + 24 * s).rounded()
        } else if state.hasChecked {
            if let tex = PixelArt.texture(DioramaProp.parcelTaped.rawValue, dark: dark) {
                let sp = makeFloorSprite(texture: tex, height: 34 * s, zPosition: 10)
                let px = (stageLeft + (parcelsRight - stageLeft) * 0.56).rounded()
                sp.position = CGPoint(x: px, y: groundSK)
                addFloorShadow(width: 28 * s, height: 4, at: CGPoint(x: px, y: groundSK - 2), zPosition: 5)
                addChild(sp)
            }
            rolyHomeX = (stageLeft + (parcelsRight - stageLeft) * 0.34).rounded()
        } else {
            rolyHomeX = (stageLeft + (parcelsRight - stageLeft) * 0.44).rounded()
        }

        // Roly
        rolyHeight = (50 * s).rounded()
        let rolyPose: RolyPose = state.isChecking ? .working : state.isUpdating ? .cleaning : (!shown.isEmpty ? .discovering : state.hasChecked ? .celebrating : .idle)
        let rTexs = state.isChecking ? PixelArt.rolyWalkTextures(dark: dark) : PixelArt.rolyPoseTextures(rolyPose, dark: dark)
        if let f = rTexs.first {
            let roly = makeFloorSprite(texture: f, height: rolyHeight, facingRightFlip: true, zPosition: 16)
            roly.position = CGPoint(x: rolyHomeX, y: groundSK - 2)
            let rs = makeFloorShadow(width: roly.size.width * 0.80, height: 4, dark: dark, zPosition: 12)
            rs.position = CGPoint(x: rolyHomeX, y: groundSK - 4)
            addChild(rs)
            addChild(roly)
            rolyShadow = rs
            rolyNode = roly
            applyFrameLoop(to: roly, textures: rTexs, timePerFrame: state.isChecking ? 0.12 : 0.65)
            hotspots.append(Hotspot(id: "roly", rect: CGRect(x: rolyHomeX - 28, y: groundSK - 2, width: 56, height: rolyHeight + 6)))
        }
        setPreferredFPS((state.isChecking || state.isUpdating) ? 15 : 6)
    }

    private func walkRoly(to targetX: CGFloat, faceRight: Bool) {
        guard let roly = rolyNode, !state.isChecking else { return }
        let clampedX = min(max(targetX, stageLeft + 18), parcelsRight - 14).rounded()
        let dist = abs(clampedX - roly.position.x)
        roly.removeAction(forKey: "updWalk")
        rolyShadow?.removeAction(forKey: "updWalk")
        guard dist > 6 else {
            roly.xScale = faceRight ? -1 : 1
            return
        }
        let walkFrames = PixelArt.rolyWalkTextures(dark: dark)
        roly.xScale = clampedX < roly.position.x ? 1 : -1
        if let f = walkFrames.first {
            let asp = f.size().width / max(f.size().height, 1)
            roly.size = CGSize(width: (rolyHeight * asp).rounded(), height: rolyHeight)
            applyFrameLoop(to: roly, textures: walkFrames, timePerFrame: 0.11, key: "anim")
        }
        setPreferredFPS(15)
        let dur = TimeInterval(min(0.75, max(0.20, dist / 170.0)))
        let move = SKAction.moveTo(x: clampedX, duration: dur)
        move.timingMode = .easeInEaseOut
        rolyShadow?.run(move, withKey: "updWalk")
        roly.run(SKAction.sequence([
            move,
            SKAction.run { [weak self] in
                guard let self, let r = self.rolyNode else { return }
                r.xScale = faceRight ? -1 : 1
                let settle = PixelArt.rolyPoseTextures(!self.state.items.isEmpty ? .discovering : .idle, dark: self.dark)
                if let sf = settle.first {
                    let asp = sf.size().width / max(sf.size().height, 1)
                    r.size = CGSize(width: (self.rolyHeight * asp).rounded(), height: self.rolyHeight)
                    self.applyFrameLoop(to: r, textures: settle, timePerFrame: 0.65, key: "anim")
                }
                self.setPreferredFPS(self.state.isUpdating ? 15 : 6)
            },
        ]), withKey: "updWalk")
    }

    override func onHoverChanged(_ id: String?) {
        let reported = (id == "roly" || id == "hal") ? nil : id
        onHoverChange?(reported)
        if let id, let p = parcelNodes[id] {
            chevron?.position = CGPoint(x: p.cx, y: p.topY + 10)
            chevron?.isHidden = false
            walkRoly(to: p.cx - 38, faceRight: true)
        } else {
            chevron?.isHidden = true
            walkRoly(to: rolyHomeX, faceRight: true)
        }
    }

    override func onHotspotClicked(_ id: String, commandPressed: Bool) {
        if id == "roly", let roly = rolyNode {
            pulseGroundedTap(roly)
            spawnEmote(state.hasChecked && state.items.isEmpty ? .heart : .sparkle, at: CGPoint(x: roly.position.x, y: roly.position.y + rolyHeight + 6), dark: dark, throttle: 0.25)
            return
        }
        if id == "hal", let hal = halNode {
            pulseGroundedTap(hal)
            spawnEmote(.note, at: CGPoint(x: hal.position.x, y: hal.position.y + hal.size.height + 6), dark: dark, throttle: 0.25)
            return
        }
        if let p = parcelNodes[id] {
            pulseGroundedTap(p.sprite)
            spawnDustBurst(at: CGPoint(x: p.cx, y: p.sprite.position.y + 8), dark: dark, count: 3)
            onTap?(id)
        }
    }

    override func update(_ currentTime: TimeInterval) {
        let dt = lastUpdateTime == 0 ? 0 : min(0.15, currentTime - lastUpdateTime)
        lastUpdateTime = currentTime
        guard dt > 0 else { return }

        if state.isChecking, let roly = rolyNode {
            patrolTime += dt
            let step = DioramaLayout.patrolStep(time: patrolTime, cycleDuration: 4.8)
            let center = (stageLeft + parcelsRight) * 0.50
            let radius = max(24, min(90, (parcelsRight - stageLeft) * 0.30))
            let x = (center + step.offsetFraction * radius).rounded()
            roly.position.x = x
            rolyShadow?.position.x = x
            roly.xScale = step.facingLeft ? 1 : -1
        } else if state.isUpdating, let roly = rolyNode {
            sparkleTimer += dt
            if sparkleTimer >= 0.85 {
                sparkleTimer = 0
                spawnEmote(.sparkle, at: CGPoint(x: roly.position.x, y: roly.position.y + rolyHeight + 6), dark: dark, throttle: 0.5)
            }
        }
    }
}

// MARK: - 2. Startup Items: Clockwork Switchboard SKScene

@MainActor
final class StartupClockworkSKScene: BaseDioramaSKScene {
    struct State: Equatable {
        var totalCount: Int = 0
        var enabledCount: Int = 0
        var newCount: Int = 0
        var brokenCount: Int = 0
        var activeFilter: String = "all"
        var dark: Bool = false
        var quiet: Bool = false
    }

    var state = State()
    var onHoverChange: ((String?) -> Void)?
    var onTapFilter: ((String) -> Void)?

    private var chevron: SKSpriteNode?
    private var voltNode: SKSpriteNode?
    private var voltShadow: SKSpriteNode?
    private var rolyNode: SKSpriteNode?
    private var relays: [String: (panel: SKSpriteNode, led: SKSpriteNode, cx: CGFloat, topY: CGFloat)] = [:]
    private var voltHeight: CGFloat = 50
    private var voltHomeX: CGFloat = 46
    private var blinkClock: Double = 0
    private var lastUpdateTime: TimeInterval = 0
    private var hasBuilt = false

    func apply(_ newState: State, size: CGSize) {
        let needsRebuild = !hasBuilt || newState.dark != state.dark || size != lastSize
            || newState.brokenCount != state.brokenCount || newState.newCount != state.newCount
        let filterChanged = newState.activeFilter != state.activeFilter
        state = newState
        dark = newState.dark
        if needsRebuild {
            lastSize = size
            rebuild(size: size)
        } else if filterChanged {
            updateActiveHighlight(animated: true)
        }
    }

    private func rebuild(size: CGSize) {
        hasBuilt = true
        removeAllChildren()
        hotspots.removeAll()
        relays.removeAll()

        let W = size.width
        let H = size.height
        let floorY = H * (state.quiet ? 0.84 : 0.775)
        let groundSK = skY(floorY)
        let s = min(1.0, max(0.62, H / 118.0))
        voltHomeX = 46
        let rolyX = (W - 48).rounded()
        let bankLeft = voltHomeX + 102
        let bankRight = max(bankLeft + 180, rolyX - 96)
        let ids = ["all", "on", "new", "broken"]
        let centers = DioramaLayout.slots(count: ids.count, minX: bankLeft, maxX: bankRight)

        let ch = makeInspectChevron(dark: dark)
        addChild(ch)
        chevron = ch

        let panelTex = Self.relayPanelTexture(dark: dark)
        for (id, rawX) in zip(ids, centers) {
            let cx = rawX.rounded()
            let h = (48 * s).rounded()
            let panel = makeFloorSprite(texture: panelTex, height: h, zPosition: 10)
            panel.position = CGPoint(x: cx, y: groundSK)
            addFloorShadow(width: panel.size.width * 0.84, height: 4, at: CGPoint(x: cx, y: groundSK - 2), zPosition: 5)
            addChild(panel)

            let ledColor: NSColor = switch id {
            case "on": NSColor(red: 0.30, green: 0.78, blue: 0.54, alpha: 1)
            case "new": state.newCount > 0 ? NSColor(red: 0.94, green: 0.72, blue: 0.22, alpha: 1) : NSColor(red: 0.45, green: 0.44, blue: 0.42, alpha: 0.55)
            case "broken": state.brokenCount > 0 ? NSColor(red: 0.88, green: 0.32, blue: 0.24, alpha: 1) : NSColor(red: 0.45, green: 0.44, blue: 0.42, alpha: 0.55)
            default: NSColor(red: 0.44, green: 0.62, blue: 0.92, alpha: 1)
            }
            let led = SKSpriteNode(color: ledColor, size: CGSize(width: 6, height: 5))
            led.position = CGPoint(x: 0, y: (h * 0.72).rounded())
            led.zPosition = 2
            panel.addChild(led)

            relays[id] = (panel: panel, led: led, cx: cx, topY: groundSK + h)
            hotspots.append(Hotspot(id: id, rect: CGRect(x: cx - 32, y: groundSK, width: 64, height: h + 8)))
        }

        // Volt the engineer on the left
        let alarmed = state.brokenCount > 0
        voltHeight = (52 * s).rounded()
        let vTexs = PixelArt.castTextures(alarmed ? .voltAlarmed : .voltCalm, dark: dark)
        if let f = vTexs.first {
            let volt = makeFloorSprite(texture: f, height: voltHeight, zPosition: 16)
            volt.position = CGPoint(x: voltHomeX, y: groundSK - 2)
            let vs = makeFloorShadow(width: volt.size.width * 0.82, height: 4, dark: dark, zPosition: 12)
            vs.position = CGPoint(x: voltHomeX, y: groundSK - 4)
            addChild(vs)
            addChild(volt)
            voltShadow = vs
            voltNode = volt
            applyFrameLoop(to: volt, textures: vTexs, timePerFrame: alarmed ? 0.32 : 0.68)
            hotspots.append(Hotspot(id: "volt", rect: CGRect(x: voltHomeX - 24, y: groundSK - 2, width: 48, height: voltHeight + 6)))
        }

        // Roly on the right
        let rolyH = (50 * s).rounded()
        let rTexs = PixelArt.rolyPoseTextures(alarmed ? .worried : .idle, dark: dark)
        if let f = rTexs.first {
            let roly = makeFloorSprite(texture: f, height: rolyH, facingRightFlip: false, zPosition: 16)
            roly.position = CGPoint(x: rolyX, y: groundSK - 2)
            addFloorShadow(width: roly.size.width * 0.82, height: 4, at: CGPoint(x: rolyX, y: groundSK - 4), zPosition: 12)
            addChild(roly)
            rolyNode = roly
            applyFrameLoop(to: roly, textures: rTexs, timePerFrame: alarmed ? 0.38 : 0.68)
            hotspots.append(Hotspot(id: "roly", rect: CGRect(x: rolyX - 28, y: groundSK - 2, width: 56, height: rolyH + 6)))
        }

        updateActiveHighlight(animated: false)
        setPreferredFPS(alarmed ? 12 : 6)
    }

    private func updateActiveHighlight(animated: Bool) {
        for (id, entry) in relays {
            let isSelected = id == state.activeFilter
            entry.panel.alpha = isSelected ? 1.0 : 0.84
        }
        guard let target = relays[state.activeFilter], let volt = voltNode else { return }
        let destX = max(voltHomeX, target.cx - 58).rounded()
        if animated {
            let dist = abs(destX - volt.position.x)
            volt.xScale = destX >= volt.position.x ? 1 : -1
            setPreferredFPS(15)
            let dur = TimeInterval(min(0.55, max(0.18, dist / 240.0)))
            let move = SKAction.moveTo(x: destX, duration: dur)
            move.timingMode = .easeInEaseOut
            voltShadow?.run(move, withKey: "swWalk")
            volt.run(SKAction.sequence([
                move,
                SKAction.run { [weak self] in
                    volt.xScale = 1
                    self?.setPreferredFPS((self?.state.brokenCount ?? 0) > 0 ? 12 : 6)
                },
            ]), withKey: "swWalk")
        } else {
            volt.position.x = destX
            voltShadow?.position.x = destX
            volt.xScale = 1
        }
    }

    override func onHoverChanged(_ id: String?) {
        let filterID = (id == "volt" || id == "roly") ? nil : id
        onHoverChange?(filterID)
        if let filterID, let r = relays[filterID] {
            chevron?.position = CGPoint(x: r.cx, y: r.topY + 8)
            chevron?.isHidden = false
        } else {
            chevron?.isHidden = true
        }
    }

    override func onHotspotClicked(_ id: String, commandPressed: Bool) {
        if id == "roly", let roly = rolyNode {
            pulseGroundedTap(roly)
            spawnEmote(.heart, at: CGPoint(x: roly.position.x, y: roly.position.y + roly.size.height + 6), dark: dark, throttle: 0.25)
            return
        }
        if id == "volt", let volt = voltNode {
            pulseGroundedTap(volt)
            spawnEmote(.sparkle, at: CGPoint(x: volt.position.x, y: volt.position.y + voltHeight + 6), dark: dark, throttle: 0.25)
            return
        }
        if let r = relays[id] {
            pulseGroundedTap(r.panel)
            onTapFilter?(id)
        }
    }

    override func update(_ currentTime: TimeInterval) {
        let dt = lastUpdateTime == 0 ? 0 : min(0.15, currentTime - lastUpdateTime)
        lastUpdateTime = currentTime
        guard dt > 0 else { return }
        blinkClock += dt
        if state.brokenCount > 0, let broken = relays["broken"] {
            broken.led.alpha = Int(blinkClock * 3.0).isMultiple(of: 2) ? 1.0 : 0.2
        }
        if state.newCount > 0, let newRelay = relays["new"] {
            newRelay.led.alpha = Int(blinkClock * 1.6).isMultiple(of: 2) ? 1.0 : 0.45
        }
    }
}

// MARK: - 3. Maintenance: Workshop Tune-Up Bench SKScene

@MainActor
final class MaintenanceBenchSKScene: BaseDioramaSKScene {
    struct State: Equatable {
        var runningTaskTitle: String? = nil
        var completedCount: Int = 0
        var findsCount: Int = 0
        var dark: Bool = false
    }

    var state = State()
    var onHoverChange: ((String?) -> Void)?
    var onTapStation: ((Int) -> Void)?

    private var chevron: SKSpriteNode?
    private var stationCenters: [String: (cx: CGFloat, topY: CGFloat)] = [:]
    private var cogLarge: SKSpriteNode?
    private var cogSmall: SKSpriteNode?
    private var rolyNode: SKSpriteNode?
    private var voltNode: SKSpriteNode?
    private var macNode: SKSpriteNode?
    private var oilNode: SKSpriteNode?
    private var steamAcc: TimeInterval = 0
    private var lastUpdateTime: TimeInterval = 0
    private var lastCompleted: Int = 0
    private var hasBuilt = false

    func apply(_ newState: State, size: CGSize) {
        let justCompleted = hasBuilt && newState.completedCount > lastCompleted
        let needsRebuild = !hasBuilt || newState.dark != state.dark || size != lastSize
            || (newState.runningTaskTitle != nil) != (state.runningTaskTitle != nil)
        lastCompleted = newState.completedCount
        state = newState
        dark = newState.dark
        if needsRebuild {
            lastSize = size
            rebuild(size: size)
        }
        if justCompleted, let roly = rolyNode {
            pulseGroundedTap(roly)
            spawnEmote(.sparkle, at: CGPoint(x: roly.position.x, y: roly.position.y + roly.size.height + 6), dark: dark, throttle: 0.2)
            spawnDustBurst(at: CGPoint(x: roly.position.x, y: roly.position.y + 8), dark: dark, count: 4)
        }
    }

    private func rebuild(size: CGSize) {
        hasBuilt = true
        removeAllChildren()
        hotspots.removeAll()
        stationCenters.removeAll()

        let W = size.width
        let H = size.height
        let groundSK = skY(H * 0.84)
        let s = min(1.0, max(0.62, H / 118.0))
        let running = state.runningTaskTitle != nil

        let ch = makeInspectChevron(dark: dark)
        addChild(ch)
        chevron = ch

        let c1 = (W * 0.26).rounded()
        let c2 = (W * 0.50).rounded()
        let c3 = (W * 0.74).rounded()

        // Station 1: Grounded dark-iron pedestal + Meshed Brass Cogwheels
        let ironColor = dark ? NSColor(red: 0.20, green: 0.20, blue: 0.23, alpha: 1) : NSColor(red: 0.24, green: 0.22, blue: 0.20, alpha: 1)
        let basePlate = SKSpriteNode(color: ironColor, size: CGSize(width: 58 * s, height: max(4, 6 * s)))
        basePlate.anchorPoint = CGPoint(x: 0.5, y: 0)
        basePlate.position = CGPoint(x: c1 + 2 * s, y: groundSK)
        basePlate.zPosition = 8
        addChild(basePlate)
        let postBig = SKSpriteNode(color: ironColor, size: CGSize(width: max(4, 6 * s), height: 32 * s))
        postBig.anchorPoint = CGPoint(x: 0.5, y: 0)
        postBig.position = CGPoint(x: c1 - 12 * s, y: groundSK)
        postBig.zPosition = 8
        addChild(postBig)
        let postSmall = SKSpriteNode(color: ironColor, size: CGSize(width: max(4, 5 * s), height: 20 * s))
        postSmall.anchorPoint = CGPoint(x: 0.5, y: 0)
        postSmall.position = CGPoint(x: c1 + 18 * s, y: groundSK)
        postSmall.zPosition = 8
        addChild(postSmall)
        addFloorShadow(width: 64 * s, height: 5, at: CGPoint(x: c1 + 2 * s, y: groundSK - 2), zPosition: 5)

        let cogTex = Self.brassCogTexture(dark: dark, teeth: 8)
        let big = SKSpriteNode(texture: cogTex, size: CGSize(width: 44 * s, height: 44 * s))
        big.position = CGPoint(x: c1 - 12 * s, y: groundSK + 30 * s)
        big.zPosition = 9
        let small = SKSpriteNode(texture: cogTex, size: CGSize(width: 30 * s, height: 30 * s))
        small.position = CGPoint(x: c1 + 18 * s, y: groundSK + 18 * s)
        small.zPosition = 10
        addChild(big)
        addChild(small)
        cogLarge = big
        cogSmall = small
        stationCenters["st-0"] = (cx: c1, topY: groundSK + 54 * s)
        hotspots.append(Hotspot(id: "st-0", rect: CGRect(x: c1 - 36 * s, y: groundSK, width: 72 * s, height: 56 * s)))

        // Station 2: Oil Can on Crate
        if let crateTex = PixelArt.texture(DioramaProp.crateRam.rawValue, dark: dark) {
            let crate = makeFloorSprite(texture: crateTex, height: 22 * s, zPosition: 9)
            crate.position = CGPoint(x: c2, y: groundSK)
            addFloorShadow(width: 32 * s, height: 4, at: CGPoint(x: c2, y: groundSK - 2), zPosition: 5)
            addChild(crate)
            if let oilCG = PixelArt.icon(.oilCan) {
                let oilTex = SKTexture(cgImage: oilCG)
                oilTex.filteringMode = .nearest
                let oil = makeFloorSprite(texture: oilTex, height: 34 * s, zPosition: 12)
                oil.position = CGPoint(x: c2, y: groundSK + 18 * s)
                addChild(oil)
                oilNode = oil
            }
            stationCenters["st-1"] = (cx: c2, topY: groundSK + 54 * s)
            hotspots.append(Hotspot(id: "st-1", rect: CGRect(x: c2 - 28 * s, y: groundSK, width: 56 * s, height: 54 * s)))
        }

        // Station 3: Diagnostic Mac Terminal
        if let macTex = PixelArt.texture(DioramaProp.macMachine.rawValue, dark: dark) {
            let mac = makeFloorSprite(texture: macTex, height: 56 * s, zPosition: 10)
            mac.position = CGPoint(x: c3, y: groundSK)
            addFloorShadow(width: mac.size.width * 0.84, height: 4, at: CGPoint(x: c3, y: groundSK - 2), zPosition: 5)
            addChild(mac)
            macNode = mac
            stationCenters["st-2"] = (cx: c3, topY: groundSK + 58 * s)
            hotspots.append(Hotspot(id: "st-2", rect: CGRect(x: c3 - 30 * s, y: groundSK, width: 60 * s, height: 58 * s)))
        }

        // Volt tending the gears on the left
        let vTexs = PixelArt.castTextures(running ? .voltAlarmed : .voltCalm, dark: dark)
        if let f = vTexs.first {
            let volt = makeFloorSprite(texture: f, height: 52 * s, zPosition: 16)
            let vx = (W * 0.10).rounded()
            volt.position = CGPoint(x: vx, y: groundSK - 2)
            addFloorShadow(width: 28 * s, height: 4, at: CGPoint(x: vx, y: groundSK - 4), zPosition: 12)
            addChild(volt)
            voltNode = volt
            applyFrameLoop(to: volt, textures: vTexs, timePerFrame: running ? 0.28 : 0.70)
            hotspots.append(Hotspot(id: "volt", rect: CGRect(x: vx - 24, y: groundSK - 2, width: 48, height: 56 * s)))
        }

        // Roly supervising on the right
        let rPose: RolyPose = running ? .working : (state.completedCount > 0 ? .celebrating : .idle)
        let rTexs = PixelArt.rolyPoseTextures(rPose, dark: dark)
        if let f = rTexs.first {
            let roly = makeFloorSprite(texture: f, height: 50 * s, facingRightFlip: false, zPosition: 16)
            let rx = (W * 0.90).rounded()
            roly.position = CGPoint(x: rx, y: groundSK - 2)
            addFloorShadow(width: 34 * s, height: 4, at: CGPoint(x: rx, y: groundSK - 4), zPosition: 12)
            addChild(roly)
            rolyNode = roly
            applyFrameLoop(to: roly, textures: rTexs, timePerFrame: running ? 0.30 : 0.65)
            hotspots.append(Hotspot(id: "roly", rect: CGRect(x: rx - 28, y: groundSK - 2, width: 56, height: 54 * s)))
        }

        setPreferredFPS(running ? 15 : 6)
    }

    override func onHoverChanged(_ id: String?) {
        let reported = (id == "roly" || id == "volt") ? nil : id
        onHoverChange?(reported)
        if let reported, let st = stationCenters[reported] {
            chevron?.position = CGPoint(x: st.cx, y: st.topY + 8)
            chevron?.isHidden = false
        } else {
            chevron?.isHidden = true
        }
    }

    override func onHotspotClicked(_ id: String, commandPressed: Bool) {
        if id == "roly", let roly = rolyNode {
            pulseGroundedTap(roly)
            spawnEmote(.heart, at: CGPoint(x: roly.position.x, y: roly.position.y + roly.size.height + 6), dark: dark, throttle: 0.25)
            return
        }
        if id == "volt", let volt = voltNode {
            pulseGroundedTap(volt)
            spawnEmote(.note, at: CGPoint(x: volt.position.x, y: volt.position.y + volt.size.height + 6), dark: dark, throttle: 0.25)
            return
        }
        if id == "st-0", let cogLarge {
            cogLarge.run(SKAction.rotate(byAngle: -.pi * 0.5, duration: 0.28))
            cogSmall?.run(SKAction.rotate(byAngle: .pi * 0.75, duration: 0.28))
            onTapStation?(0)
        } else if id == "st-1", let oilNode {
            pulseGroundedTap(oilNode)
            spawnEmote(.sparkle, at: CGPoint(x: oilNode.position.x, y: oilNode.position.y + oilNode.size.height + 6), dark: dark, throttle: 0.25)
            onTapStation?(1)
        } else if id == "st-2", let macNode {
            pulseGroundedTap(macNode)
            spawnSteamPuff(at: CGPoint(x: macNode.position.x + macNode.size.width * 0.22, y: macNode.position.y + macNode.size.height), intensity: 0.5, dark: dark)
            onTapStation?(2)
        }
    }

    override func update(_ currentTime: TimeInterval) {
        let dt = lastUpdateTime == 0 ? 0 : min(0.15, currentTime - lastUpdateTime)
        lastUpdateTime = currentTime
        guard dt > 0 else { return }

        let running = state.runningTaskTitle != nil
        let speed: CGFloat = running ? 2.4 : 0.32
        cogLarge?.zRotation -= speed * CGFloat(dt)
        cogSmall?.zRotation += speed * 1.45 * CGFloat(dt)

        if running, let mac = macNode {
            steamAcc += dt
            if steamAcc >= 0.55 {
                steamAcc = 0
                spawnSteamPuff(at: CGPoint(x: mac.position.x + mac.size.width * 0.22, y: mac.position.y + mac.size.height), intensity: 0.72, dark: dark)
            }
        }
    }
}

// MARK: - 4. Tools: Living Gadget Workbench SKScene

@MainActor
final class ToolsBenchSKScene: BaseDioramaSKScene {
    struct State: Equatable {
        var isAwakeOn: Bool = false
        var driveCount: Int = 0
        var isTestingSpeed: Bool = false
        var isOnline: Bool = true
        var dark: Bool = false
        var quiet: Bool = false
    }

    var state = State()
    var onHoverChange: ((String?) -> Void)?
    var onToggleAwake: (() -> Void)?

    private var chevron: SKSpriteNode?
    private var gadgetCenters: [String: (cx: CGFloat, topY: CGFloat)] = [:]
    private var mugNode: SKSpriteNode?
    private var mastNode: SKSpriteNode?
    private var rolyNode: SKSpriteNode?
    private var toolboxNode: SKSpriteNode?
    private var steamAcc: TimeInterval = 0
    private var lastUpdateTime: TimeInterval = 0
    private var hasBuilt = false

    func apply(_ newState: State, size: CGSize) {
        let needsRebuild = !hasBuilt || newState != state || size != lastSize
        state = newState
        dark = newState.dark
        if needsRebuild {
            lastSize = size
            rebuild(size: size)
        }
    }

    private func rebuild(size: CGSize) {
        hasBuilt = true
        removeAllChildren()
        hotspots.removeAll()
        gadgetCenters.removeAll()

        let W = size.width
        let H = size.height
        let groundSK = skY(H * 0.84)
        let s = min(1.0, max(0.62, H / 120.0))

        if !state.quiet {
            let atm = SKNode()
            addChild(atm)
            buildAtmosphere(in: CGRect(x: 20, y: groundSK + 16, width: max(40, W - 40), height: max(28, H - groundSK - 20)), dark: dark, parent: atm)
        }

        let ch = makeInspectChevron(dark: dark)
        addChild(ch)
        chevron = ch

        let slots = DioramaLayout.slots(count: 4, minX: W * 0.14, maxX: W * 0.74)

        // 1. Keep-Awake Coffee Mug (steams warmly when Keep Awake is active; click toggles!)
        let mugX = slots[0].rounded()
        let mug = makeFloorSprite(texture: Self.coffeeMugTexture(dark: dark, warm: state.isAwakeOn), height: 34 * s, zPosition: 12)
        mug.position = CGPoint(x: mugX, y: groundSK)
        addFloorShadow(width: 26 * s, height: 4, at: CGPoint(x: mugX, y: groundSK - 2), zPosition: 5)
        addChild(mug)
        mugNode = mug
        gadgetCenters["mug"] = (cx: mugX, topY: groundSK + 40 * s)
        hotspots.append(Hotspot(id: "mug", rect: CGRect(x: mugX - 26, y: groundSK, width: 52, height: 44 * s)))

        // 2. External Drive Crates (1..3 visible based on mounted drives)
        let driveX = slots[1].rounded()
        let count = max(1, min(3, state.driveCount))
        if let crateTex = PixelArt.texture(DioramaProp.warehouseCrate.rawValue, dark: dark) {
            addFloorShadow(width: 34 * s, height: 4, at: CGPoint(x: driveX, y: groundSK - 2), zPosition: 5)
            for k in 0..<count {
                let c = makeFloorSprite(texture: crateTex, height: 24 * s, zPosition: CGFloat(10 + k))
                c.position = CGPoint(x: driveX + CGFloat(k.isMultiple(of: 2) ? 0 : 2), y: groundSK + CGFloat(k) * (17 * s))
                c.alpha = state.driveCount > 0 ? 1.0 : 0.45
                addChild(c)
            }
            let topH = 24 * s + CGFloat(count - 1) * (17 * s)
            gadgetCenters["drives"] = (cx: driveX, topY: groundSK + topH + 6)
            hotspots.append(Hotspot(id: "drives", rect: CGRect(x: driveX - 26, y: groundSK, width: 52, height: topH + 8)))
        }

        // 3. Network Signal Mast
        let mastX = slots[2].rounded()
        let mast = makeFloorSprite(texture: Self.signalMastTexture(dark: dark, online: state.isOnline), height: 52 * s, zPosition: 12)
        mast.position = CGPoint(x: mastX, y: groundSK)
        addFloorShadow(width: 26 * s, height: 4, at: CGPoint(x: mastX, y: groundSK - 2), zPosition: 5)
        addChild(mast)
        mastNode = mast
        gadgetCenters["mast"] = (cx: mastX, topY: groundSK + 56 * s)
        hotspots.append(Hotspot(id: "mast", rect: CGRect(x: mastX - 24, y: groundSK, width: 48, height: 56 * s)))

        // 4. Toolbox
        let boxX = slots[3].rounded()
        if let toolCG = PixelArt.icon(.toolbox) {
            let toolTex = SKTexture(cgImage: toolCG)
            toolTex.filteringMode = .nearest
            let box = makeFloorSprite(texture: toolTex, height: 34 * s, zPosition: 12)
            box.position = CGPoint(x: boxX, y: groundSK)
            addFloorShadow(width: 30 * s, height: 4, at: CGPoint(x: boxX, y: groundSK - 2), zPosition: 5)
            addChild(box)
            toolboxNode = box
            gadgetCenters["toolbox"] = (cx: boxX, topY: groundSK + 40 * s)
            hotspots.append(Hotspot(id: "toolbox", rect: CGRect(x: boxX - 26, y: groundSK, width: 52, height: 42 * s)))
        }

        // Roly on the right
        let rolyX = (W * 0.88).rounded()
        let rPose: RolyPose = state.isTestingSpeed ? .working : (state.isAwakeOn ? .discovering : .idle)
        let rTexs = PixelArt.rolyPoseTextures(rPose, dark: dark)
        if let f = rTexs.first {
            let roly = makeFloorSprite(texture: f, height: 50 * s, facingRightFlip: false, zPosition: 16)
            roly.position = CGPoint(x: rolyX, y: groundSK - 2)
            addFloorShadow(width: 34 * s, height: 4, at: CGPoint(x: rolyX, y: groundSK - 4), zPosition: 12)
            addChild(roly)
            rolyNode = roly
            applyFrameLoop(to: roly, textures: rTexs, timePerFrame: state.isTestingSpeed ? 0.25 : 0.68)
            hotspots.append(Hotspot(id: "roly", rect: CGRect(x: rolyX - 28, y: groundSK - 2, width: 56, height: 54 * s)))
        }

        setPreferredFPS((state.isAwakeOn || state.isTestingSpeed) ? 12 : 6)
    }

    override func onHoverChanged(_ id: String?) {
        let reported = id == "roly" ? nil : id
        onHoverChange?(reported)
        if let reported, let g = gadgetCenters[reported] {
            chevron?.position = CGPoint(x: g.cx, y: g.topY + 8)
            chevron?.isHidden = false
        } else {
            chevron?.isHidden = true
        }
    }

    override func onHotspotClicked(_ id: String, commandPressed: Bool) {
        if id == "mug", let mugNode {
            pulseGroundedTap(mugNode)
            spawnEmote(.note, at: CGPoint(x: mugNode.position.x, y: mugNode.position.y + mugNode.size.height + 6), dark: dark, throttle: 0.25)
            onToggleAwake?()
        } else if id == "mast", let mastNode {
            pulseGroundedTap(mastNode)
            spawnEmote(state.isOnline ? .sparkle : .alert, at: CGPoint(x: mastNode.position.x, y: mastNode.position.y + mastNode.size.height + 6), dark: dark, throttle: 0.25)
        } else if id == "toolbox", let toolboxNode {
            pulseGroundedTap(toolboxNode)
            spawnDustBurst(at: CGPoint(x: toolboxNode.position.x, y: toolboxNode.position.y + 8), dark: dark, count: 3)
        } else if id == "roly", let rolyNode {
            pulseGroundedTap(rolyNode)
            spawnEmote(.heart, at: CGPoint(x: rolyNode.position.x, y: rolyNode.position.y + rolyNode.size.height + 6), dark: dark, throttle: 0.25)
        }
    }

    override func update(_ currentTime: TimeInterval) {
        let dt = lastUpdateTime == 0 ? 0 : min(0.15, currentTime - lastUpdateTime)
        lastUpdateTime = currentTime
        guard dt > 0 else { return }

        if state.isAwakeOn, let mug = mugNode {
            steamAcc += dt
            if steamAcc >= 0.72 {
                steamAcc = 0
                spawnSteamPuff(at: CGPoint(x: mug.position.x, y: mug.position.y + mug.size.height), intensity: 0.35, dark: dark)
            }
        }
        if state.isTestingSpeed, let mast = mastNode {
            steamAcc += dt
            if steamAcc >= 0.65 {
                steamAcc = 0
                spawnEmote(.sparkle, at: CGPoint(x: mast.position.x, y: mast.position.y + mast.size.height + 4), dark: dark, throttle: 0.45)
            }
        }
    }
}

// MARK: - 5. History: Trash Archive Ledger SKScene

@MainActor
final class HistoryArchiveSKScene: BaseDioramaSKScene {
    struct State: Equatable {
        var batches: [SceneItem] = []
        var isRestoring: Bool = false
        var reserve: CGFloat = 0
        var dark: Bool = false
        var quiet: Bool = false
    }

    var state = State()
    var onHoverChange: ((String?) -> Void)?
    var onTapBatch: ((String) -> Void)?

    private var chevron: SKSpriteNode?
    private var ottilieNode: SKSpriteNode?
    private var ottilieShadow: SKSpriteNode?
    private var rolyNode: SKSpriteNode?
    private var batchNodes: [String: (sprite: SKSpriteNode, cx: CGFloat, topY: CGFloat)] = [:]
    private var stageLeft: CGFloat = 24
    private var itemsRight: CGFloat = 400
    private var ottilieHomeX: CGFloat = 60
    private var ottilieHeight: CGFloat = 44
    private var hasBuilt = false

    func apply(_ newState: State, size: CGSize) {
        let needsRebuild = !hasBuilt || newState != state || size != lastSize
        state = newState
        dark = newState.dark
        if needsRebuild {
            lastSize = size
            rebuild(size: size)
        }
    }

    private func rebuild(size: CGSize) {
        hasBuilt = true
        removeAllChildren()
        hotspots.removeAll()
        batchNodes.removeAll()

        let W = size.width
        let H = size.height
        let hasTags = !state.quiet && !state.batches.isEmpty
        let floorY = H * (hasTags ? 0.75 : (state.quiet ? 0.84 : 0.85))
        let groundSK = skY(floorY)
        let s = min(1.0, max(0.60, H / 145.0))
        stageLeft = state.reserve > 0 ? state.reserve + 26 : 24
        let rolyX = (W - 48 * s).rounded()
        itemsRight = max(stageLeft + 100, rolyX - 60 * s)

        if !state.quiet {
            let atm = SKNode()
            addChild(atm)
            buildAtmosphere(in: CGRect(x: stageLeft, y: groundSK + 16, width: max(40, W - stageLeft - 20), height: max(28, H - groundSK - 20)), dark: dark, parent: atm)
        }

        let ch = makeInspectChevron(dark: dark)
        addChild(ch)
        chevron = ch

        let shown = Array(state.batches.prefix(4))
        if shown.isEmpty {
            let podiumX = (stageLeft + (itemsRight - stageLeft) * 0.52).rounded()
            if let ledgerCG = PixelArt.icon(.ledger) {
                let tex = SKTexture(cgImage: ledgerCG)
                tex.filteringMode = .nearest
                let ledger = makeFloorSprite(texture: tex, height: 52 * s, zPosition: 10)
                ledger.position = CGPoint(x: podiumX, y: groundSK)
                addFloorShadow(width: 40 * s, height: 5, at: CGPoint(x: podiumX, y: groundSK - 2), zPosition: 5)
                addChild(ledger)
            }
            ottilieHomeX = (stageLeft + 34 * s).rounded()
            ottilieHeight = (46 * s).rounded()
        } else {
            let centers = DioramaLayout.slots(count: shown.count, minX: stageLeft + 58 * s, maxX: itemsRight)
            for (item, rawX) in zip(shown, centers) {
                let cx = rawX.rounded()
                let scale = 0.72 + CGFloat(item.weight.squareRoot()) * 0.34
                let h = (44 * scale * s).rounded()
                if let tex = PixelArt.texture(DioramaProp.warehouseCrate.rawValue, dark: dark) {
                    let sp = makeFloorSprite(texture: tex, height: h, zPosition: 10)
                    sp.position = CGPoint(x: cx, y: groundSK)
                    addFloorShadow(width: sp.size.width * 0.84, height: 4, at: CGPoint(x: cx, y: groundSK - 2), zPosition: 5)
                    addChild(sp)
                    batchNodes[item.id] = (sprite: sp, cx: cx, topY: groundSK + h)
                    hotspots.append(Hotspot(id: item.id, rect: CGRect(x: cx - 34 * s, y: groundSK, width: 68 * s, height: h + 8)))
                }
            }
            ottilieHomeX = max(stageLeft + 24, (centers.first ?? stageLeft + 50) - 46).rounded()
            ottilieHeight = (42 * s).rounded()
        }

        // Ottilie the archivist snail
        let ottMember: CastMember = state.isRestoring ? .ottilieSearching : .ottilieIdle
        let oTexs = PixelArt.castTextures(ottMember, dark: dark)
        if let f = oTexs.first {
            let ott = makeFloorSprite(texture: f, height: ottilieHeight, zPosition: 16)
            ott.position = CGPoint(x: ottilieHomeX, y: groundSK - 2)
            let os = makeFloorShadow(width: ott.size.width * 0.82, height: 4, dark: dark, zPosition: 12)
            os.position = CGPoint(x: ottilieHomeX, y: groundSK - 4)
            addChild(os)
            addChild(ott)
            ottilieShadow = os
            ottilieNode = ott
            applyFrameLoop(to: ott, textures: oTexs, timePerFrame: state.isRestoring ? 0.34 : 0.78)
        }

        // Roly on the right
        let rPose: RolyPose = state.isRestoring ? .cleaning : (shown.isEmpty ? .resting : .idle)
        let rTexs = PixelArt.rolyPoseTextures(rPose, dark: dark)
        if let f = rTexs.first {
            let roly = makeFloorSprite(texture: f, height: 50 * s, facingRightFlip: false, zPosition: 16)
            roly.position = CGPoint(x: rolyX, y: groundSK - 2)
            addFloorShadow(width: 34 * s, height: 4, at: CGPoint(x: rolyX, y: groundSK - 4), zPosition: 12)
            addChild(roly)
            rolyNode = roly
            applyFrameLoop(to: roly, textures: rTexs, timePerFrame: state.isRestoring ? 0.30 : 0.68)
            hotspots.append(Hotspot(id: "roly", rect: CGRect(x: rolyX - 28, y: groundSK - 2, width: 56, height: 54 * s)))
        }

        if state.isRestoring, let roly = rolyNode {
            spawnEmote(.sparkle, at: CGPoint(x: roly.position.x, y: roly.position.y + roly.size.height + 6), dark: dark, throttle: 0.25)
        }
        setPreferredFPS(state.isRestoring ? 15 : 6)
    }

    private func glideOttilie(to targetX: CGFloat, searching: Bool) {
        guard let ott = ottilieNode else { return }
        let clampedX = min(max(targetX, stageLeft + 20), itemsRight - 10).rounded()
        let dist = abs(clampedX - ott.position.x)
        let texs = PixelArt.castTextures(searching ? .ottilieSearching : .ottilieIdle, dark: dark)
        if let f = texs.first {
            let asp = f.size().width / max(f.size().height, 1)
            ott.size = CGSize(width: (ottilieHeight * asp).rounded(), height: ottilieHeight)
            applyFrameLoop(to: ott, textures: texs, timePerFrame: searching ? 0.34 : 0.78)
        }
        ott.xScale = (dist > 6 && clampedX < ott.position.x) ? -1 : 1
        setPreferredFPS(15)
        let dur = TimeInterval(min(0.85, max(0.22, dist / 150.0)))
        let move = SKAction.moveTo(x: clampedX, duration: dur)
        move.timingMode = .easeInEaseOut
        ottilieShadow?.run(move, withKey: "hGlide")
        ott.run(SKAction.sequence([
            move,
            SKAction.run { [weak self] in
                ott.xScale = 1
                self?.setPreferredFPS(self?.state.isRestoring == true ? 15 : 6)
            },
        ]), withKey: "hGlide")
    }

    override func onHoverChanged(_ id: String?) {
        onHoverChange?(id == "roly" ? nil : id)
        if let id, let b = batchNodes[id] {
            chevron?.position = CGPoint(x: b.cx, y: b.topY + 8)
            chevron?.isHidden = false
            glideOttilie(to: b.cx - 42, searching: true)
        } else {
            chevron?.isHidden = true
            glideOttilie(to: ottilieHomeX, searching: state.isRestoring)
        }
    }

    override func onHotspotClicked(_ id: String, commandPressed: Bool) {
        if id == "roly", let roly = rolyNode {
            pulseGroundedTap(roly)
            spawnEmote(.heart, at: CGPoint(x: roly.position.x, y: roly.position.y + roly.size.height + 6), dark: dark, throttle: 0.25)
            return
        }
        if let b = batchNodes[id] {
            pulseGroundedTap(b.sprite)
            spawnDustBurst(at: CGPoint(x: b.cx, y: b.sprite.position.y + 8), dark: dark, count: 3)
            onTapBatch?(id)
        }
    }
}

private extension BaseDioramaSKScene {
    func addFloorShadow(width: CGFloat, height: CGFloat, at point: CGPoint, zPosition: CGFloat) {
        let shadow = makeFloorShadow(width: width, height: height, dark: dark, zPosition: zPosition)
        shadow.position = point
        addChild(shadow)
    }
}

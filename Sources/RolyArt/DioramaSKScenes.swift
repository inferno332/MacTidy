// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SpriteKit
import SwiftUI

// MARK: - 1. Overview: Living 16-Bit Office SKScene

/// GPU-accelerated 16-bit Overview Office:
/// - Real spinning pixel wall exhaust fan synced to `fanRpm`
/// - Real scrolling CRT oscilloscope trace + analog CPU needle + blinking LED + billowing steam on Mac
/// - Real 1...5 stacked wooden RAM crates leaning with memory pressure
/// - Cursor-reactive Roly using true 4-frame 6-leg walk cycle (`roly-walk-1..4`)
/// - Click-to-roll pill-bug ball Easter egg (`roly-roll-1..4`) with pixel dust puffs
@MainActor
final class OfficeSKScene: BaseDioramaSKScene {
    struct State: Equatable {
        var cpu: Double = 0
        var memory: Double = 0
        var disk: Double = 0
        var fanRpm: Double = 0
        var mood: OfficeMood = .calm
        var reserve: CGFloat = 460
        var dark: Bool = false
    }

    var state = State()
    var onHoverPart: ((OfficePart?, Bool) -> Void)?
    var onSelectPart: ((OfficePart) -> Void)?

    private let atmosphereLayer = SKNode()
    private let fanRotor = SKNode()
    private let cratesContainer = SKNode()
    private var cratesShadow: SKSpriteNode?
    private var macNode: SKSpriteNode?
    private var macShadow: SKSpriteNode?
    private var crtBars: [SKSpriteNode] = []
    private var macNeedle: SKSpriteNode?
    private var macLed: SKSpriteNode?
    private var cabNode: SKSpriteNode?
    private var cabShadow: SKSpriteNode?
    private var rolyNode: SKSpriteNode?
    private var rolyShadow: SKSpriteNode?

    private var ramX: CGFloat = 0
    private var macX: CGFloat = 0
    private var diskX: CGFloat = 0
    private var floorY: CGFloat = 0
    private var stageLeft: CGFloat = 0
    private var stageRight: CGFloat = 0
    private var propScale: CGFloat = 1
    private var macSize: CGSize = .zero
    private var rolyHeight: CGFloat = 64

    private var rolyCurrentX: CGFloat = 0
    private var rolyTargetX: CGFloat = 0
    private var rolyTargetFacingLeft: Bool = false
    private var isRolyWalking: Bool = false
    private var isRolyRolling: Bool = false
    private var rolyDidRollOnce: Bool = false
    private var returnHomeTimer: TimeInterval = 0
    private var lastUpdateTime: TimeInterval = 0
    private var steamAccumulator: TimeInterval = 0
    private var idleCuriosityTimer: TimeInterval = 12.0
    private var strainEmoteTimer: TimeInterval = 4.0
    private var curiosityPhase: Int = 0
    private var crtPhase: Double = 0
    private var fanAngle: CGFloat = 0
    private var hasBuilt = false

    func apply(_ newState: State, size: CGSize) {
        let needsRebuild = !hasBuilt || newState.dark != state.dark || size != lastSize || abs(newState.reserve - state.reserve) > 0.5
        let cratesChanged = DioramaLayout.crateStackCount(memoryPercent: newState.memory) != DioramaLayout.crateStackCount(memoryPercent: state.memory)
            || abs(newState.memory - state.memory) >= 5
        let diskFullChanged = (newState.mood == .stuffed || newState.disk >= 82) != (state.mood == .stuffed || state.disk >= 82)
        let moodChanged = newState.mood != state.mood

        state = newState
        dark = newState.dark

        if needsRebuild {
            lastSize = size
            rebuild(size: size)
            return
        }
        if cratesChanged { rebuildCrates() }
        if diskFullChanged { updateCabinetTexture() }
        if moodChanged && hoveredID == nil && !isRolyRolling {
            let dest = moodStation(for: state.mood)
            commandRolyWalk(to: dest.x, facingLeft: dest.facingLeft, pose: dest.pose)
        }
        updateMacVisuals(dt: 0)
    }

    private func rebuild(size: CGSize) {
        hasBuilt = true
        removeAllChildren()
        hotspots.removeAll()
        crtBars.removeAll()

        let W = size.width
        let H = size.height
        let spec = PixelArt.officeRoomSpec(dark: dark)
        let tearX = spec?.tearX ?? 0.3311
        let aspect = spec.map { CGFloat($0.image.width) / max(CGFloat($0.image.height), 1) } ?? (447.0 / 251.0)
        let g = DioramaLayout.officeGeometry(width: W, height: H, reserve: state.reserve, tearX: tearX, imageAspect: aspect)
        propScale = g.propScale
        floorY = g.floorY
        stageLeft = g.floorLeftX + 26 * propScale
        stageRight = max(stageLeft + 150 * propScale, W - 22 * propScale)
        let span = stageRight - stageLeft

        ramX = (stageLeft + span * 0.11).rounded()
        macX = (stageLeft + span * 0.58).rounded()
        diskX = (stageLeft + span * 0.88).rounded()
        let groundSK = skY(floorY)

        // 0. Atmosphere (sunbeam pixel motes in Light, twinkling window stars in Dark)
        addChild(atmosphereLayer)
        buildAtmosphere(in: CGRect(x: g.floorLeftX, y: groundSK + 18, width: max(40, W - g.floorLeftX - 16), height: max(40, H - groundSK - 28)), dark: dark, parent: atmosphereLayer)

        // 1. Live Wall Exhaust Fan Rotor (hidden at 0 RPM so painted pixel fan shows cleanly;
        // aligned strictly to measured recess centers: Dark 0.941/0.261, Light 0.886/0.245)
        let fanCenterX = (g.drawX + g.drawW * (dark ? 0.941 : 0.886)).rounded()
        let fanTopDownY = g.drawY + g.drawH * (dark ? 0.261 : 0.245)
        let fanDiameter = max(14, (g.drawH * (dark ? 0.116 : 0.106)).rounded())
        fanRotor.removeAllChildren()
        fanRotor.position = CGPoint(x: fanCenterX, y: skY(fanTopDownY))
        fanRotor.zPosition = 4
        let backTex = Self.circleDiscTexture(
            key: "sk-fan-back-\(dark ? "d" : "l")",
            rgba: dark ? (0.14, 0.17, 0.24, 0.94) : (0.28, 0.30, 0.34, 0.90)
        )
        let backDisc = SKSpriteNode(texture: backTex, size: CGSize(width: fanDiameter, height: fanDiameter))
        backDisc.zPosition = 0
        fanRotor.addChild(backDisc)
        let bladeColor = dark ? NSColor(red: 0.56, green: 0.63, blue: 0.77, alpha: 0.92) : NSColor(red: 0.66, green: 0.69, blue: 0.75, alpha: 0.92)
        let hubColor = dark ? NSColor(red: 0.85, green: 0.64, blue: 0.24, alpha: 1) : NSColor(red: 0.78, green: 0.63, blue: 0.29, alpha: 1)
        let bladeLen = (fanDiameter * 0.42).rounded()
        let bladeThick = max(2, (fanDiameter * 0.14).rounded())
        for i in 0..<4 {
            let blade = SKSpriteNode(color: bladeColor, size: CGSize(width: bladeLen, height: bladeThick))
            blade.anchorPoint = CGPoint(x: 0.0, y: 0.5)
            blade.zRotation = CGFloat(i) * (.pi / 2)
            blade.zPosition = 1
            fanRotor.addChild(blade)
        }
        let hub = SKSpriteNode(color: hubColor, size: CGSize(width: max(3, bladeThick + 1), height: max(3, bladeThick + 1)))
        hub.zPosition = 2
        fanRotor.addChild(hub)
        fanRotor.isHidden = true
        addChild(fanRotor)

        // 2. RAM Crate Stack
        let cs = makeFloorShadow(width: 44 * propScale, height: max(5, 8 * propScale), dark: dark, zPosition: 6)
        cs.position = CGPoint(x: ramX, y: groundSK - 2)
        addChild(cs)
        cratesShadow = cs
        cratesContainer.position = CGPoint(x: ramX, y: groundSK)
        cratesContainer.zPosition = 10
        addChild(cratesContainer)
        rebuildCrates()

        // 3. Mac Workstation Machine (with rigid CRT oscilloscope + analog dial + blinking LED)
        if let macTex = PixelArt.texture(DioramaProp.macMachine.rawValue, dark: dark) {
            let macH = (90 * propScale).rounded()
            let mac = makeFloorSprite(texture: macTex, height: macH, zPosition: 11)
            mac.position = CGPoint(x: macX, y: groundSK)
            macSize = mac.size
            let ms = makeFloorShadow(width: mac.size.width * 0.84, height: max(5, macH * 0.11), dark: dark, zPosition: 6)
            ms.position = CGPoint(x: macX, y: groundSK - 2)
            addChild(ms)
            addChild(mac)
            macShadow = ms
            macNode = mac

            // CRT dark glass backing (inside bezel x: 0.145..0.46, top-down y: 0.44..0.66 -> SK y: 0.34..0.56)
            let w = mac.size.width, h = mac.size.height
            let scrW = (w * 0.315).rounded()
            let scrH = (h * 0.215).rounded()
            let scrLeft = (-w * 0.5 + w * 0.145).rounded()
            let scrBottom = (h * 0.345).rounded()
            let crtBg = SKSpriteNode(color: NSColor(red: 0.098, green: 0.149, blue: 0.220, alpha: 1), size: CGSize(width: scrW, height: scrH))
            crtBg.anchorPoint = CGPoint(x: 0, y: 0)
            crtBg.position = CGPoint(x: scrLeft, y: scrBottom)
            crtBg.zPosition = 1
            mac.addChild(crtBg)

            // 11 crisp 2x2 pixel oscilloscope bars inside the CRT screen
            let px: CGFloat = max(2, (scrW / 11.0).rounded(.down))
            let barCount = max(6, Int(scrW / px))
            for i in 0..<barCount {
                let bar = SKSpriteNode(color: NSColor(red: 0.38, green: 0.85, blue: 0.60, alpha: 1), size: CGSize(width: px, height: px))
                bar.position = CGPoint(x: scrLeft + CGFloat(i) * px + px * 0.5, y: scrBottom + scrH * 0.5)
                bar.zPosition = 2
                mac.addChild(bar)
                crtBars.append(bar)
            }

            // Analog CPU dial face + live needle (100% batched SKSpriteNode, zero SKShapeNode)
            let dialX = (-w * 0.5 + w * 0.659).rounded()
            let dialY = (h * 0.500).rounded()
            let dialR = max(4, (w * 0.068).rounded())
            let faceTex = Self.circleDiscTexture(key: "sk-dial-face", rgba: (0.953, 0.929, 0.878, 1))
            let face = SKSpriteNode(texture: faceTex, size: CGSize(width: dialR * 2, height: dialR * 2))
            face.position = CGPoint(x: dialX, y: dialY)
            face.zPosition = 1
            mac.addChild(face)

            let needle = SKSpriteNode(
                color: NSColor(red: 0.165, green: 0.118, blue: 0.102, alpha: 1),
                size: CGSize(width: 2, height: max(3, (dialR * 0.88).rounded()))
            )
            needle.anchorPoint = CGPoint(x: 0.5, y: 0.0)
            needle.position = CGPoint(x: dialX, y: dialY)
            needle.zPosition = 2
            mac.addChild(needle)
            macNeedle = needle

            // Blinking amber activity pixel LED (cx=0.715, top-down cy=0.655 -> SK cy=0.345)
            let led = SKSpriteNode(color: NSColor(red: 1.0, green: 0.95, blue: 0.70, alpha: 0.9), size: CGSize(width: max(2, px), height: max(2, px)))
            led.position = CGPoint(x: (-w * 0.5 + w * 0.715).rounded(), y: (h * 0.345).rounded())
            led.zPosition = 2
            mac.addChild(led)
            macLed = led

            hotspots.append(Hotspot(id: OfficePart.cpu.rawValue, rect: CGRect(x: macX - w * 0.5, y: groundSK, width: w, height: h)))
        }

        // 4. Disk Filing Cabinet
        let diskFull = state.mood == .stuffed || state.disk >= 82
        if let cabTex = PixelArt.texture((diskFull ? DioramaProp.cabinetOverflow : .cabinetClosed).rawValue, dark: dark) {
            let cabH = (98 * propScale).rounded()
            let cab = makeFloorSprite(texture: cabTex, height: cabH, zPosition: 11)
            cab.position = CGPoint(x: diskX, y: groundSK)
            let cs2 = makeFloorShadow(width: cab.size.width * 0.84, height: max(5, cabH * 0.11), dark: dark, zPosition: 6)
            cs2.position = CGPoint(x: diskX, y: groundSK - 2)
            addChild(cs2)
            addChild(cab)
            cabShadow = cs2
            cabNode = cab
            hotspots.append(Hotspot(id: OfficePart.disk.rawValue, rect: CGRect(x: diskX - cab.size.width * 0.5, y: groundSK, width: cab.size.width, height: cabH)))
        }

        // 5. Living Roly (foreground, grounded floorY + 10*s -> SK y = groundSK - 10*s)
        let dest = moodStation(for: state.mood)
        rolyHeight = (64 * propScale).rounded()
        rolyCurrentX = dest.x
        rolyTargetX = dest.x
        rolyTargetFacingLeft = dest.facingLeft
        let rolyY = (groundSK - 10 * propScale).rounded()
        let textures = PixelArt.rolyPoseTextures(dest.pose, dark: dark)
        if let firstTex = textures.first {
            let roly = makeFloorSprite(texture: firstTex, height: rolyHeight, facingRightFlip: !dest.facingLeft, zPosition: 20)
            roly.position = CGPoint(x: rolyCurrentX, y: rolyY)
            let rs = makeFloorShadow(width: roly.size.width * 0.82, height: max(5, rolyHeight * 0.11), dark: dark, zPosition: 15)
            rs.position = CGPoint(x: rolyCurrentX, y: rolyY - 2)
            addChild(rs)
            addChild(roly)
            rolyShadow = rs
            rolyNode = roly
            applyFrameLoop(to: roly, textures: textures, timePerFrame: dest.pose == .worried ? 0.32 : 0.65)
            refreshRolyHotspot()
        }

        updateMacVisuals(dt: 0)
    }

    private func rebuildCrates() {
        cratesContainer.removeAllChildren()
        guard let tex = PixelArt.texture(DioramaProp.crateRam.rawValue, dark: dark) else { return }
        let crates = DioramaLayout.crateStackCount(memoryPercent: state.memory)
        let isTight = state.mood == .crowded || state.memory >= 80
        let leanDeg = DioramaLayout.crateLeanDegrees(memoryPercent: state.memory, isTight: isTight)
        let crateH = (28 * propScale).rounded()
        let stepH = (20 * propScale).rounded()
        let stackH = crateH + CGFloat(crates - 1) * stepH

        for k in 0..<crates {
            let sprite = makeFloorSprite(texture: tex, height: crateH, zPosition: CGFloat(k))
            let stepX = (CGFloat(k * k) * CGFloat(leanDeg) * 0.15 * propScale + (k.isMultiple(of: 2) ? 0 : -1.5 * propScale)).rounded()
            let stepY = CGFloat(k) * stepH
            sprite.position = CGPoint(x: stepX, y: stepY)
            sprite.zRotation = -CGFloat(Double(k) * leanDeg * 0.35 * .pi / 180.0)
            cratesContainer.addChild(sprite)
        }

        hotspots.removeAll { $0.id == OfficePart.memory.rawValue }
        let groundSK = skY(floorY)
        hotspots.insert(Hotspot(id: OfficePart.memory.rawValue, rect: CGRect(x: ramX - 30 * propScale, y: groundSK, width: 60 * propScale, height: stackH + 12 * propScale)), at: 0)
    }

    private func updateCabinetTexture() {
        guard let cabNode else { return }
        let diskFull = state.mood == .stuffed || state.disk >= 82
        if let tex = PixelArt.texture((diskFull ? DioramaProp.cabinetOverflow : .cabinetClosed).rawValue, dark: dark) {
            cabNode.texture = tex
        }
    }

    private func refreshRolyHotspot() {
        guard let rolyNode else { return }
        hotspots.removeAll { $0.id == OfficePart.roly.rawValue }
        let w = max(56 * propScale, rolyNode.size.width)
        let h = rolyNode.size.height
        hotspots.append(Hotspot(id: OfficePart.roly.rawValue, rect: CGRect(x: rolyNode.position.x - w * 0.5, y: rolyNode.position.y, width: w, height: h)))
    }

    private func moodStation(for mood: OfficeMood) -> (x: CGFloat, pose: RolyPose, facingLeft: Bool) {
        switch mood {
        case .crowded: return ((ramX + 46 * propScale).rounded(), .worried, true)
        case .hot: return ((macX - 56 * propScale).rounded(), .worried, false)
        case .stuffed: return ((diskX - 50 * propScale).rounded(), .cleaning, false)
        case .checking: return ((macX - 48 * propScale).rounded(), .working, false)
        case .alarmed: return ((macX - 50 * propScale).rounded(), .worried, false)
        case .curious: return ((macX - 48 * propScale).rounded(), .discovering, false)
        case .calm: return (((ramX + macX) * 0.48).rounded(), .idle, false)
        }
    }

    /// Commands Roly to walk smoothly across the floor with his real 4-frame walk cycle (`roly-walk-1..4`),
    /// then settle into `pose` facing `facingLeft`.
    private func commandRolyWalk(to targetX: CGFloat, facingLeft: Bool, pose: RolyPose) {
        guard let rolyNode, !isRolyRolling else { return }
        let clampedX = min(max(targetX, stageLeft + 22 * propScale), stageRight - 22 * propScale).rounded()
        let dist = abs(clampedX - rolyNode.position.x)
        rolyTargetX = clampedX
        rolyTargetFacingLeft = facingLeft

        if dist < 6 {
            isRolyWalking = false
            rolyNode.xScale = facingLeft ? 1 : -1
            let textures = PixelArt.rolyPoseTextures(pose, dark: dark)
            if let first = textures.first {
                let aspect = first.size().width / max(first.size().height, 1)
                rolyNode.size = CGSize(width: (rolyHeight * aspect).rounded(), height: rolyHeight)
                applyFrameLoop(to: rolyNode, textures: textures, timePerFrame: pose == .worried ? 0.30 : 0.65)
            }
            return
        }

        let walkFrames = PixelArt.rolyWalkTextures(dark: dark)
        let walkingLeft = clampedX < rolyNode.position.x
        rolyNode.xScale = walkingLeft ? 1 : -1
        if let first = walkFrames.first {
            let aspect = first.size().width / max(first.size().height, 1)
            rolyNode.size = CGSize(width: (rolyHeight * aspect).rounded(), height: rolyHeight)
            applyFrameLoop(to: rolyNode, textures: walkFrames, timePerFrame: 0.11, key: "anim")
        }
        isRolyWalking = true
        setPreferredFPS(15)
        let duration = TimeInterval(min(1.15, max(0.22, dist / 155.0)))
        rolyNode.removeAction(forKey: "walkMove")
        rolyShadow?.removeAction(forKey: "walkMove")
        let move = SKAction.moveTo(x: clampedX, duration: duration)
        move.timingMode = .easeInEaseOut
        rolyShadow?.run(move, withKey: "walkMove")
        rolyNode.run(SKAction.sequence([
            move,
            SKAction.run { [weak self] in
                guard let self, let roly = self.rolyNode else { return }
                self.isRolyWalking = false
                self.rolyCurrentX = clampedX
                roly.xScale = facingLeft ? 1 : -1
                let settle = PixelArt.rolyPoseTextures(pose, dark: self.dark)
                if let f = settle.first {
                    let asp = f.size().width / max(f.size().height, 1)
                    roly.size = CGSize(width: (self.rolyHeight * asp).rounded(), height: self.rolyHeight)
                    self.applyFrameLoop(to: roly, textures: settle, timePerFrame: pose == .worried ? 0.30 : 0.65, key: "anim")
                }
                self.refreshRolyHotspot()
            },
        ]), withKey: "walkMove")
    }

    /// Signature pill-bug Easter egg: Roly curls into his 4-frame ball (`roly-roll-1..4`),
    /// rolls joyfully across the wooden floor leaving stepped pixel dust puffs, and pops back up!
    private func playRolyRoll() {
        guard let rolyNode, !isRolyRolling else { return }
        let rollFrames = PixelArt.rolyRollTextures(dark: dark)
        guard !rollFrames.isEmpty else { return }
        isRolyRolling = true
        setPreferredFPS(15)
        isRolyWalking = false
        rolyNode.removeAction(forKey: "walkMove")
        rolyShadow?.removeAction(forKey: "walkMove")

        let startX = rolyNode.position.x
        let rollRight = startX < (stageLeft + stageRight) * 0.52
        let travel: CGFloat = (rollRight ? 1 : -1) * min(115 * propScale, (stageRight - stageLeft) * 0.34)
        let destX = min(max(startX + travel, stageLeft + 26 * propScale), stageRight - 26 * propScale).rounded()
        let ballSize = (46 * propScale).rounded()

        rolyNode.size = CGSize(width: ballSize, height: ballSize)
        rolyNode.xScale = 1
        let ordered = rollRight ? rollFrames : Array(rollFrames.reversed())
        applyFrameLoop(to: rolyNode, textures: ordered, timePerFrame: 0.08, key: "anim")
        spawnDustBurst(at: CGPoint(x: startX, y: rolyNode.position.y + 4), dark: dark, count: 4)

        let rollDur: TimeInterval = 0.62
        let rollMove = SKAction.moveTo(x: destX, duration: rollDur)
        rollMove.timingMode = .easeInEaseOut
        rolyShadow?.run(rollMove, withKey: "rollMove")
        rolyNode.run(SKAction.sequence([
            rollMove,
            SKAction.run { [weak self] in
                guard let self, let roly = self.rolyNode else { return }
                self.spawnDustBurst(at: CGPoint(x: destX, y: roly.position.y + 4), dark: self.dark, count: 4)
                self.isRolyRolling = false
                self.rolyDidRollOnce = true
                self.rolyCurrentX = destX
                let cel = PixelArt.rolyPoseTextures(.celebrating, dark: self.dark)
                if let f = cel.first {
                    let asp = f.size().width / max(f.size().height, 1)
                    roly.size = CGSize(width: (self.rolyHeight * asp).rounded(), height: self.rolyHeight)
                    roly.xScale = rollRight ? 1 : -1
                    self.applyFrameLoop(to: roly, textures: cel, timePerFrame: 0.5, key: "anim")
                }
                self.refreshRolyHotspot()
                self.returnHomeTimer = 2.4
                self.spawnEmote(.heart, at: CGPoint(x: destX, y: roly.position.y + self.rolyHeight + 10), dark: self.dark, throttle: 0.1)
                self.onHoverPart?(.roly, true)
            },
        ]), withKey: "rollMove")
    }

    override func onHoverChanged(_ id: String?) {
        let part = id.flatMap(OfficePart.init(rawValue:))
        onHoverPart?(part, rolyDidRollOnce)

        // Roly genuinely walks over to inspect whichever real Mac component you hover!
        guard !isRolyRolling else { return }
        switch part {
        case .memory:
            returnHomeTimer = 0
            commandRolyWalk(to: ramX + 44 * propScale, facingLeft: true, pose: .discovering)
        case .cpu:
            returnHomeTimer = 0
            commandRolyWalk(to: macX - 54 * propScale, facingLeft: false, pose: .discovering)
        case .disk:
            returnHomeTimer = 0
            commandRolyWalk(to: diskX - 48 * propScale, facingLeft: false, pose: .discovering)
        case .roly:
            returnHomeTimer = 0
        case nil:
            returnHomeTimer = 1.6
        }
    }

    override func onHotspotClicked(_ id: String, commandPressed: Bool) {
        guard let part = OfficePart(rawValue: id) else { return }
        switch part {
        case .cpu:
            if let macNode {
                pulseGroundedTap(macNode)
                spawnEmote(.sparkle, at: CGPoint(x: macX, y: macNode.position.y + macNode.size.height + 10), dark: dark)
            }
            onSelectPart?(.cpu)
        case .memory:
            if let topCrate = cratesContainer.children.last as? SKSpriteNode {
                pulseGroundedTap(topCrate)
            }
            spawnDustBurst(at: CGPoint(x: ramX, y: skY(floorY) + 12), dark: dark, count: 4)
            onSelectPart?(.memory)
        case .disk:
            if let cabNode {
                pulseGroundedTap(cabNode)
                spawnEmote(.sparkle, at: CGPoint(x: diskX, y: cabNode.position.y + cabNode.size.height + 10), dark: dark)
            }
            onSelectPart?(.disk)
        case .roly:
            if rolyDidRollOnce {
                rolyDidRollOnce = false
                onSelectPart?(.roly)
            } else {
                playRolyRoll()
            }
        }
    }

    private func updateMacVisuals(dt: TimeInterval) {
        let cpu = min(max(state.cpu / 100.0, 0), 1)
        let isHot = state.mood == .hot || cpu >= 0.75

        // 1. Oscilloscope pixel trace
        crtPhase += dt * (1.8 + cpu * 4.2)
        if let mac = macNode, !crtBars.isEmpty {
            let h = mac.size.height
            let scrH = (h * 0.215).rounded()
            let scrBottom = (h * 0.345).rounded()
            let midY = scrBottom + scrH * 0.50
            let amp = scrH * 0.14 + scrH * 0.32 * CGFloat(cpu)
            let col = isHot
                ? NSColor(red: 0.94, green: 0.42, blue: 0.32, alpha: 1)
                : cpu >= 0.40 ? NSColor(red: 0.96, green: 0.80, blue: 0.43, alpha: 1) : NSColor(red: 0.38, green: 0.85, blue: 0.60, alpha: 1)

            for (i, bar) in crtBars.enumerated() {
                let u = Double(i) / Double(max(1, crtBars.count - 1))
                let phase = u * (2.4 + cpu * 2.2) * .pi * 2.0 - crtPhase
                let wave = sin(phase) * (0.65 + 0.35 * cos(phase * 0.5 + 0.7))
                let y = min(max((midY + CGFloat(wave) * amp).rounded(), scrBottom + 2), scrBottom + scrH - 3)
                bar.position.y = y
                bar.color = col
            }
        }

        // 2. Analog CPU dial needle
        let deg = DioramaLayout.boilerNeedleDegrees(cpuFraction: cpu)
        macNeedle?.zRotation = -CGFloat(deg * .pi / 180.0)
        macNeedle?.color = cpu >= 0.70
            ? NSColor(red: 0.78, green: 0.24, blue: 0.17, alpha: 1)
            : NSColor(red: 0.165, green: 0.118, blue: 0.102, alpha: 1)

        // 3. Blinking amber activity LED
        let blinkOn = Int(crtPhase * 1.4).isMultiple(of: 2)
        macLed?.alpha = blinkOn ? 0.92 : 0.12

        // 4. Keep wall exhaust fan visibility & adaptive GPU FPS synced
        let effectiveRpm = state.fanRpm > 50 ? state.fanRpm : (state.cpu >= 75 ? 900 : 0)
        fanRotor.isHidden = effectiveRpm <= 0
        let steamIntensity = state.mood == .hot ? max(state.cpu / 100.0, 0.85) : state.cpu / 100.0
        let needsFast = isRolyWalking || isRolyRolling || effectiveRpm > 0 || steamIntensity >= 0.28 || state.cpu >= 40
        setPreferredFPS(needsFast ? 15 : 6)
    }

    override func update(_ currentTime: TimeInterval) {
        let dt = lastUpdateTime == 0 ? 0 : min(0.15, currentTime - lastUpdateTime)
        lastUpdateTime = currentTime
        guard dt > 0 else { return }

        // 1. Live wall exhaust fan spinning strictly proportional to real `fanRpm`
        let effectiveRpm = state.fanRpm > 50 ? state.fanRpm : (state.cpu >= 75 ? 900 : 0)
        fanRotor.isHidden = effectiveRpm <= 0
        if effectiveRpm > 0 {
            let radPerSec = CGFloat(min(14.0, max(1.8, effectiveRpm / 360.0)))
            fanAngle -= radPerSec * CGFloat(dt)
            fanRotor.zRotation = fanAngle
        }

        // 2. Live Mac CRT oscilloscope, dial needle & activity LED
        updateMacVisuals(dt: dt)

        // 3. Sculpted GPU billowing steam puffs from top-right chimney lip (only when warm/busy)
        let steamIntensity = state.mood == .hot ? max(state.cpu / 100.0, 0.85) : state.cpu / 100.0
        if steamIntensity >= 0.28, let mac = macNode {
            steamAccumulator += dt
            let interval = max(0.32, 0.95 - steamIntensity * 0.58)
            if steamAccumulator >= interval {
                steamAccumulator = 0
                let origin = CGPoint(x: mac.position.x + mac.size.width * 0.229, y: mac.position.y + mac.size.height - 2)
                spawnSteamPuff(at: origin, intensity: steamIntensity, dark: dark)
            }
        }

        // 4. Return Roly calmly to his mood station after cursor leaves
        if returnHomeTimer > 0 && !isRolyRolling {
            returnHomeTimer -= dt
            if returnHomeTimer <= 0 {
                rolyDidRollOnce = false
                let dest = moodStation(for: state.mood)
                commandRolyWalk(to: dest.x, facingLeft: dest.facingLeft, pose: dest.pose)
            }
        }

        // 5. Occasional calm autonomous curiosity walk & subtle strain emote (zero CPU impact at 6 FPS)
        if state.mood == .calm && hoveredID == nil && !isRolyWalking && !isRolyRolling && returnHomeTimer <= 0 {
            idleCuriosityTimer -= dt
            if idleCuriosityTimer <= 0 {
                idleCuriosityTimer = Double.random(in: 11.0...15.0)
                curiosityPhase = (curiosityPhase + 1) % 3
                if curiosityPhase == 1 {
                    commandRolyWalk(to: ramX + 44 * propScale, facingLeft: true, pose: .discovering)
                    if let roly = rolyNode {
                        spawnEmote(.note, at: CGPoint(x: ramX + 44 * propScale, y: roly.position.y + rolyHeight + 8), dark: dark)
                    }
                    returnHomeTimer = 3.2
                } else if curiosityPhase == 2 {
                    commandRolyWalk(to: macX - 54 * propScale, facingLeft: false, pose: .discovering)
                    if let roly = rolyNode {
                        spawnEmote(.sparkle, at: CGPoint(x: macX - 54 * propScale, y: roly.position.y + rolyHeight + 8), dark: dark)
                    }
                    returnHomeTimer = 3.2
                }
            }
        } else if (state.mood == .hot || state.mood == .crowded) && !isRolyRolling, let roly = rolyNode {
            strainEmoteTimer -= dt
            if strainEmoteTimer <= 0 {
                strainEmoteTimer = Double.random(in: 6.5...9.5)
                spawnEmote(.sweat, at: CGPoint(x: roly.position.x, y: roly.position.y + rolyHeight + 8), dark: dark, throttle: 2.0)
            }
        }
    }
}

// MARK: - 2. Clean Up: Living 16-Bit Workshop SKScene

/// GPU-accelerated 16-bit Clean Up Workshop:
/// - Cursor-scattering blinking clutter critters on the start floor
/// - Real 4-frame 6-leg walking Roly patrol with magnifying-glass inspect stops while scanning
/// - Sweeping dust bursts (`poof!`) beside the open trash bin while moving items
/// - Grounded byte-scaled clutter piles + 2-frame fluttering terracotta flags
@MainActor
final class WorkshopSKScene: BaseDioramaSKScene {
    struct State: Equatable {
        var piles: [SceneItem] = []
        var phase: WorkshopScene.Phase = .idle
        var reserve: CGFloat = 0
        var dark: Bool = false
        var quiet: Bool = false
    }

    var state = State()
    var onHoverChange: ((String?) -> Void)?
    var onTap: ((String) -> Void)?

    private var chevron: SKSpriteNode?
    private var binNode: SKSpriteNode?
    private var rolyNode: SKSpriteNode?
    private var rolyShadow: SKSpriteNode?
    private var idleCritters: [(id: String, node: SKSpriteNode, shadow: SKSpriteNode, homeX: CGFloat, lastScatter: TimeInterval)] = []
    private var pileNodes: [String: (heap: SKSpriteNode, critter: SKSpriteNode?, cx: CGFloat, topY: CGFloat)] = [:]
    private var scatterBoostUntil: TimeInterval = 0

    private var stageLeft: CGFloat = 24
    private var pilesRight: CGFloat = 400
    private var rolyHomeX: CGFloat = 400
    private var floorY: CGFloat = 180
    private var rolyHeight: CGFloat = 62
    private var isRolyRolling: Bool = false
    private var lastUpdateTime: TimeInterval = 0
    private var patrolTime: TimeInterval = 0
    private var sweepDustTimer: TimeInterval = 0
    private var wasInspecting: Bool = false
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
        idleCritters.removeAll()
        pileNodes.removeAll()

        let W = size.width
        let H = size.height
        let hasTags = !state.quiet && !state.piles.isEmpty && state.phase != .done && state.phase != .empty
        floorY = H * (hasTags ? 0.81 : (state.quiet ? 0.84 : 0.885))
        let groundSK = skY(floorY)
        stageLeft = state.reserve > 0 ? state.reserve + 26 : 24
        let binX = (W - 46).rounded()
        let rolyX = (binX - 74).rounded()
        pilesRight = max(stageLeft + 100, rolyX - 64)
        let shown = state.piles.fitting(pilesRight - stageLeft, slot: 96)
        let centers = DioramaLayout.slots(count: shown.count, minX: stageLeft, maxX: pilesRight)
        let propScale = min(1.0, max(0.68, H / 215.0))

        // Atmosphere
        if !state.quiet {
            let atm = SKNode()
            addChild(atm)
            buildAtmosphere(in: CGRect(x: stageLeft, y: groundSK + 18, width: max(60, W - stageLeft - 24), height: max(40, H - groundSK - 28)), dark: dark, parent: atm)
        }

        // Hover inspect chevron
        let ch = makeInspectChevron(dark: dark)
        addChild(ch)
        chevron = ch

        // Idle floor critters (scatter nervously when cursor approaches!)
        if shown.isEmpty && state.phase == .idle {
            let kinds: [CastMember] = [.critterFuzz, .critterScrap, .critterCrumb]
            let slots = DioramaLayout.slots(count: kinds.count, minX: stageLeft + 12, maxX: max(stageLeft + 120, rolyX - 58))
            let periods: [TimeInterval] = [0.55, 0.72, 0.48]
            for (idx, pair) in zip(kinds, slots).enumerated() {
                let textures = PixelArt.castTextures(pair.0, dark: dark)
                guard let first = textures.first else { continue }
                let h: CGFloat = idx == 1 ? 42 : 36
                let node = makeFloorSprite(texture: first, height: h, zPosition: 12)
                let cx = pair.1.rounded()
                node.position = CGPoint(x: cx, y: groundSK)
                let sh = makeFloorShadow(width: node.size.width * 0.82, height: 5, dark: dark, zPosition: 6)
                sh.position = CGPoint(x: cx, y: groundSK - 2)
                addChild(sh)
                addChild(node)
                applyFrameLoop(to: node, textures: textures, timePerFrame: periods[idx])
                let id = "idle-\(idx)"
                idleCritters.append((id: id, node: node, shadow: sh, homeX: cx, lastScatter: 0))
                hotspots.append(Hotspot(id: id, rect: CGRect(x: cx - node.size.width * 0.6, y: groundSK, width: node.size.width * 1.2, height: h + 8)))
            }
        }

        // Scanned real byte-scaled clutter heaps + perched critters + fluttering terracotta flags
        if state.phase != .done && state.phase != .empty {
            let flagTexs = PixelArt.flagTextures(dark: dark)
            for (idx, pair) in zip(shown, centers).enumerated() {
                let item = pair.0
                let cx = pair.1.rounded()
                let isSel = item.selected > 0
                let scale = 0.68 + CGFloat(item.weight.squareRoot()) * 0.44
                let propKind: DioramaProp = switch idx % 3 {
                case 0: .heapLint
                case 1: .parcelTaped
                default: .crateRam
                }
                let critterKind: CastMember = switch idx % 3 {
                case 0: .critterFuzz
                case 1: .critterScrap
                default: .critterCrumb
                }
                let heapH = ((idx % 3 == 0 ? 40 : 48) * scale * propScale).rounded()
                let critterH = (30 * min(1.06, 0.8 + scale * 0.25) * propScale).rounded()

                guard let heapTex = PixelArt.texture(propKind.rawValue, dark: dark) else { continue }
                let heap = makeFloorSprite(texture: heapTex, height: heapH, zPosition: 10)
                heap.position = CGPoint(x: cx, y: groundSK)
                let hs = makeFloorShadow(width: heap.size.width * 0.86, height: 6, dark: dark, zPosition: 6)
                hs.position = CGPoint(x: cx, y: groundSK - 2)
                addChild(hs)
                addChild(heap)

                var critterNode: SKSpriteNode?
                let cTexs = PixelArt.castTextures(critterKind, dark: dark)
                if let cf = cTexs.first {
                    let cn = makeFloorSprite(texture: cf, height: critterH, zPosition: 12)
                    cn.position = CGPoint(x: cx + (idx.isMultiple(of: 2) ? -6 : 6), y: groundSK + (heapH * 0.66).rounded())
                    addChild(cn)
                    applyFrameLoop(to: cn, textures: cTexs, timePerFrame: 0.55 + Double(idx % 3) * 0.14)
                    critterNode = cn
                }

                if isSel, let fFirst = flagTexs.first {
                    let flag = makeFloorSprite(texture: fFirst, height: 34, zPosition: 13)
                    flag.position = CGPoint(x: cx + 18, y: groundSK + (heapH * 0.68).rounded())
                    addChild(flag)
                    applyFrameLoop(to: flag, textures: flagTexs, timePerFrame: 0.32)
                }

                let topY = groundSK + heapH + critterH * 0.72
                pileNodes[item.id] = (heap: heap, critter: critterNode, cx: cx, topY: topY)
                hotspots.append(Hotspot(id: item.id, rect: CGRect(x: cx - 44, y: groundSK, width: 88, height: heapH + critterH)))
            }
        }

        // Red workshop trash bin
        let anySelected = state.piles.contains { $0.selected > 0 }
        let binOpen = state.phase == .moving || state.phase == .done || anySelected
        if let binTex = PixelArt.texture((binOpen ? DioramaProp.binOpen : .binClosed).rawValue, dark: dark) {
            let binH = ((binOpen ? 64 : 56) * propScale).rounded()
            let bin = makeFloorSprite(texture: binTex, height: binH, zPosition: 11)
            bin.position = CGPoint(x: binX, y: groundSK)
            let bs = makeFloorShadow(width: bin.size.width * 0.84, height: 6, dark: dark, zPosition: 6)
            bs.position = CGPoint(x: binX, y: groundSK - 2)
            addChild(bs)
            addChild(bin)
            binNode = bin
        }

        // Roly
        rolyHeight = (62 * propScale).rounded()
        let rolyY = (groundSK - 4).rounded()
        let rolyPose: RolyPose = switch state.phase {
        case .idle: .idle
        case .scanning: .working
        case .found: .discovering
        case .moving: .cleaning
        case .done: .celebrating
        case .empty: .resting
        }
        let anchorX = state.phase == .scanning ? ((stageLeft + pilesRight) * 0.52).rounded() : rolyX
        rolyHomeX = anchorX
        isRolyRolling = false
        let textures = state.phase == .scanning ? PixelArt.rolyWalkTextures(dark: dark) : PixelArt.rolyPoseTextures(rolyPose, dark: dark)
        if let first = textures.first {
            // Remember: native Roly faces LEFT (xScale = +1 faces left, -1 faces right)
            let faceLeft = state.phase == .found
            let roly = makeFloorSprite(texture: first, height: rolyHeight, facingRightFlip: !faceLeft, zPosition: 18)
            roly.position = CGPoint(x: anchorX, y: rolyY)
            let rs = makeFloorShadow(width: roly.size.width * 0.82, height: 6, dark: dark, zPosition: 14)
            rs.position = CGPoint(x: anchorX, y: rolyY - 2)
            addChild(rs)
            addChild(roly)
            rolyShadow = rs
            rolyNode = roly
            applyFrameLoop(to: roly, textures: textures, timePerFrame: state.phase == .scanning ? 0.12 : 0.62)
            wasInspecting = false
            hotspots.append(Hotspot(id: "roly", rect: CGRect(x: anchorX - 34, y: rolyY, width: 68, height: rolyHeight + 8)))
        }
        setPreferredFPS((state.phase == .scanning || state.phase == .moving) ? 15 : 6)
    }

    private func commandWorkshopWalk(to targetX: CGFloat, faceLeft: Bool, pose: RolyPose) {
        guard let roly = rolyNode, !isRolyRolling, state.phase == .found else { return }
        let clampedX = min(max(targetX, stageLeft + 24), rolyHomeX + 10).rounded()
        let dist = abs(clampedX - roly.position.x)
        roly.removeAction(forKey: "wsWalk")
        rolyShadow?.removeAction(forKey: "wsWalk")
        guard dist > 6 else {
            roly.xScale = faceLeft ? 1 : -1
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
        let dur = TimeInterval(min(0.85, max(0.20, dist / 165.0)))
        let move = SKAction.moveTo(x: clampedX, duration: dur)
        move.timingMode = .easeInEaseOut
        rolyShadow?.run(move, withKey: "wsWalk")
        roly.run(SKAction.sequence([
            move,
            SKAction.run { [weak self] in
                guard let self, let r = self.rolyNode else { return }
                r.xScale = faceLeft ? 1 : -1
                let settle = PixelArt.rolyPoseTextures(pose, dark: self.dark)
                if let sf = settle.first {
                    let asp = sf.size().width / max(sf.size().height, 1)
                    r.size = CGSize(width: (self.rolyHeight * asp).rounded(), height: self.rolyHeight)
                    self.applyFrameLoop(to: r, textures: settle, timePerFrame: 0.62, key: "anim")
                }
                self.hotspots.removeAll { $0.id == "roly" }
                self.hotspots.append(Hotspot(id: "roly", rect: CGRect(x: r.position.x - 34, y: r.position.y, width: 68, height: self.rolyHeight + 8)))
                self.setPreferredFPS(6)
            },
        ]), withKey: "wsWalk")
    }

    override func onHoverChanged(_ id: String?) {
        onHoverChange?(id)
        if let id, let info = pileNodes[id] {
            chevron?.position = CGPoint(x: info.cx, y: info.topY + 10)
            chevron?.isHidden = false
            info.critter?.run(SKAction.moveBy(x: 0, y: 3, duration: 0.10))
            if let critter = info.critter {
                spawnEmote(.alert, at: CGPoint(x: critter.position.x, y: critter.position.y + critter.size.height + 6), dark: dark, throttle: 0.9)
            }
            commandWorkshopWalk(to: info.cx + 48, faceLeft: true, pose: .discovering)
        } else if let id, let c = idleCritters.first(where: { $0.id == id }) {
            chevron?.position = CGPoint(x: c.node.position.x, y: c.node.position.y + c.node.size.height + 10)
            chevron?.isHidden = false
            spawnEmote(.alert, at: CGPoint(x: c.node.position.x, y: c.node.position.y + c.node.size.height + 8), dark: dark, throttle: 0.9)
        } else {
            chevron?.isHidden = true
            commandWorkshopWalk(to: rolyHomeX, faceLeft: true, pose: .discovering)
        }
    }

    override func onPointerMoved(_ point: CGPoint) {
        guard state.phase == .idle, !idleCritters.isEmpty else { return }
        let now = lastUpdateTime
        for i in idleCritters.indices {
            let c = idleCritters[i]
            let dx = c.node.position.x - point.x
            let dy = (c.node.position.y + c.node.size.height * 0.5) - point.y
            let dist = hypot(dx, dy)
            if dist < 44 && (now - c.lastScatter) > 0.75 {
                let pushDir: CGFloat = dx >= 0 ? 1 : -1
                let maxX = max(stageLeft + 24, pilesRight - 18)
                let nextX = min(max(c.homeX + pushDir * 16, stageLeft + 18), maxX).rounded()
                idleCritters[i].lastScatter = now
                scatterBoostUntil = now + 0.4
                setPreferredFPS(15)
                let move = SKAction.moveTo(x: nextX, duration: 0.18)
                move.timingMode = .easeOut
                let hop = SKAction.sequence([
                    SKAction.moveBy(x: 0, y: 5, duration: 0.09),
                    SKAction.moveBy(x: 0, y: -5, duration: 0.09),
                ])
                c.shadow.run(move)
                c.node.run(SKAction.group([move, hop]))
            }
        }
    }

    override func onHotspotClicked(_ id: String, commandPressed: Bool) {
        if id == "roly", let roly = rolyNode, !isRolyRolling {
            pulseGroundedTap(roly)
            spawnDustBurst(at: CGPoint(x: roly.position.x, y: roly.position.y + 6), dark: dark, count: 4)
            spawnEmote(.heart, at: CGPoint(x: roly.position.x, y: roly.position.y + rolyHeight + 8), dark: dark, throttle: 0.2)
            return
        }
        if let info = pileNodes[id] {
            pulseGroundedTap(info.heap)
            spawnDustBurst(at: CGPoint(x: info.cx, y: info.heap.position.y + 8), dark: dark, count: 3)
            spawnEmote(.sparkle, at: CGPoint(x: info.cx, y: info.topY + 6), dark: dark, throttle: 0.25)
            onTap?(id)
        } else if id.hasPrefix("idle-") {
            if let c = idleCritters.first(where: { $0.id == id }) {
                spawnDustBurst(at: CGPoint(x: c.node.position.x, y: c.node.position.y + 6), dark: dark, count: 4)
            }
            onTap?("scan")
        }
    }

    override func update(_ currentTime: TimeInterval) {
        let dt = lastUpdateTime == 0 ? 0 : min(0.15, currentTime - lastUpdateTime)
        lastUpdateTime = currentTime
        guard dt > 0 else { return }

        if state.phase == .scanning, let roly = rolyNode {
            patrolTime += dt
            let step = DioramaLayout.patrolStep(time: patrolTime, cycleDuration: 6.4)
            let center = (stageLeft + pilesRight) * 0.52
            let radius = min(74, max(28, (pilesRight - stageLeft) * 0.26))
            let x = (center + step.offsetFraction * radius).rounded()
            roly.position.x = x
            rolyShadow?.position.x = x
            roly.xScale = step.facingLeft ? 1 : -1

            if step.isInspecting != wasInspecting {
                wasInspecting = step.isInspecting
                let textures = step.isInspecting ? PixelArt.rolyPoseTextures(.working, dark: dark) : PixelArt.rolyWalkTextures(dark: dark)
                if let f = textures.first {
                    let asp = f.size().width / max(f.size().height, 1)
                    roly.size = CGSize(width: (rolyHeight * asp).rounded(), height: rolyHeight)
                    applyFrameLoop(to: roly, textures: textures, timePerFrame: step.isInspecting ? 0.35 : 0.12)
                }
            }
        } else if state.phase == .moving, let bin = binNode {
            sweepDustTimer += dt
            if sweepDustTimer >= 0.55 {
                sweepDustTimer = 0
                spawnDustBurst(at: CGPoint(x: bin.position.x - 10, y: bin.position.y + bin.size.height * 0.72), dark: dark, count: 4)
            }
        } else if scatterBoostUntil > 0 && currentTime >= scatterBoostUntil {
            scatterBoostUntil = 0
            setPreferredFPS(6)
        }
    }
}

// MARK: - 3. Uninstall Apps: Living 16-Bit Departure Station SKScene

/// GPU-accelerated 16-bit Departure Station:
/// - Smooth arcing luggage transfer up onto the raised stone platform with landing dust puff
/// - Right-edge departure glide under the glowing `→` sign when uninstalling (`isMoving`)
/// - True 3-frame yellow flag wave for Hal (`cast-hal-waving`, `wave-2`, `wave-3`)
/// - Roly watching whichever suitcase you hover on the waiting floor
@MainActor
final class StationSKScene: BaseDioramaSKScene {
    struct State: Equatable {
        var packages: [SceneItem] = []
        var isMoving: Bool = false
        var dark: Bool = false
        var quiet: Bool = false
    }

    var state = State()
    var onHoverChange: ((String?) -> Void)?
    var onTap: ((String, Bool) -> Void)?

    private let atmosphereLayer = SKNode()
    private var chevron: SKSpriteNode?
    private var rolyNode: SKSpriteNode?
    private var rolyShadow: SKSpriteNode?
    private var halNode: SKSpriteNode?
    private var halShadow: SKSpriteNode?
    private var luggageNodes: [String: (container: SKNode, sprite: SKSpriteNode, shadow: SKSpriteNode, flag: SKSpriteNode?, onPlatform: Bool, propKind: DioramaProp)] = [:]
    private var halWasWaving: Bool?
    private var lastRolyPose: RolyPose?
    private var rolyHomeX: CGFloat = 46
    private var rolyHeight: CGFloat = 54
    private var halHomeX: CGFloat = 300
    private var halHeight: CGFloat = 76
    private var hasBuilt = false
    private var transferBoostUntil: TimeInterval = 0
    private var lastUpdateTime: TimeInterval = 0

    func apply(_ newState: State, size: CGSize) {
        let fullRebuild = !hasBuilt || newState.dark != state.dark || newState.quiet != state.quiet || size != lastSize
        state = newState
        dark = newState.dark
        if fullRebuild {
            lastSize = size
            rebuildBase(size: size)
        }
        syncLuggageAndCast(size: size, animateTransfers: !fullRebuild)
    }

    private func rebuildBase(size: CGSize) {
        hasBuilt = true
        removeAllChildren()
        luggageNodes.removeAll()
        halWasWaving = nil
        lastRolyPose = nil

        let W = size.width
        let H = size.height
        let g = DioramaLayout.stationGeometry(width: W, height: H)
        let floorY = state.quiet ? H * 0.84 : g.floorY
        let platformY = state.quiet ? floorY : g.platformY
        let groundSK = skY(floorY)
        let platformSK = skY(platformY)
        let s = min(1.0, max(0.72, H / 196.0))

        if !state.quiet {
            addChild(atmosphereLayer)
            buildAtmosphere(in: CGRect(x: 24, y: groundSK + 24, width: max(60, W - 48), height: max(40, H - groundSK - 32)), dark: dark, parent: atmosphereLayer)
        }

        let ch = makeInspectChevron(dark: dark)
        addChild(ch)
        chevron = ch

        // Roly on the left wooden waiting floor
        let rolyX = (46 * s).rounded()
        rolyHomeX = rolyX
        rolyHeight = (54 * s).rounded()
        let rolyTexs = PixelArt.rolyPoseTextures(.idle, dark: dark)
        if let first = rolyTexs.first {
            // Native Roly faces LEFT -> xScale = -1 faces RIGHT toward the luggage!
            let roly = makeFloorSprite(texture: first, height: rolyHeight, facingRightFlip: true, zPosition: 14)
            roly.position = CGPoint(x: rolyX, y: groundSK - 2)
            let rs = makeFloorShadow(width: roly.size.width * 0.82, height: 5, dark: dark, zPosition: 6)
            rs.position = CGPoint(x: rolyX, y: groundSK - 4)
            addChild(rs)
            addChild(roly)
            rolyShadow = rs
            rolyNode = roly
            applyFrameLoop(to: roly, textures: rolyTexs, timePerFrame: 0.65)
        }

        // Hal the Heron Porter at the stone steps (right below the golden → departure sign)
        let halX = (g.platformStepX + 26 * s).rounded()
        halHomeX = halX
        halHeight = (76 * s).rounded()
        let halTexs = PixelArt.castTextures(.halIdle, dark: dark)
        if let first = halTexs.first {
            let hal = makeFloorSprite(texture: first, height: halHeight, zPosition: 16)
            hal.position = CGPoint(x: halX, y: platformSK)
            let hs = makeFloorShadow(width: hal.size.width * 0.72, height: 5, dark: dark, zPosition: 7)
            hs.position = CGPoint(x: halX, y: platformSK - 2)
            addChild(hs)
            addChild(hal)
            halShadow = hs
            halNode = hal
            applyFrameLoop(to: hal, textures: halTexs, timePerFrame: 0.70)
        }
    }

    private func syncLuggageAndCast(size: CGSize, animateTransfers: Bool) {
        let W = size.width
        let H = size.height
        let g = DioramaLayout.stationGeometry(width: W, height: H)
        let floorY = state.quiet ? H * 0.84 : g.floorY
        let platformY = state.quiet ? floorY : g.platformY
        let groundSK = skY(floorY)
        let platformSK = skY(platformY)
        let s = min(1.0, max(0.72, H / 196.0))

        let leaving = Array(state.packages.filter { $0.selected > 0 }.prefix(3))
        let anyLeaving = !leaving.isEmpty || state.isMoving

        let waitingLeft = 94 * s
        let waitingRight = max(waitingLeft + 90, g.platformStepX - 28)
        let waiting = state.packages.filter { $0.selected == 0 }.fitting(waitingRight - waitingLeft, slot: 80)
        let waitingCenters = DioramaLayout.slots(count: waiting.count, minX: waitingLeft, maxX: waitingRight)

        let halX = g.platformStepX + 26 * s
        let platformLeft = halX + 36 * s
        let platformRight = W - 20
        let leavingCenters = DioramaLayout.slots(count: leaving.count, minX: platformLeft, maxX: max(platformLeft + 44, platformRight))

        // Update Hal's 3-frame wave vs calm idle
        if halWasWaving != anyLeaving, let halNode {
            halWasWaving = anyLeaving
            let member: CastMember = anyLeaving ? .halWaving : .halIdle
            let texs = PixelArt.castTextures(member, dark: dark)
            if let f = texs.first {
                let halH = (76 * s).rounded()
                let asp = f.size().width / max(f.size().height, 1)
                halNode.size = CGSize(width: (halH * asp).rounded(), height: halH)
                applyFrameLoop(to: halNode, textures: texs, timePerFrame: anyLeaving ? 0.16 : 0.70)
            }
        }

        // Update Roly's pose only when it changes
        let desiredRolyPose: RolyPose = state.isMoving ? .cleaning : anyLeaving ? .discovering : .idle
        if lastRolyPose != desiredRolyPose, let rolyNode {
            lastRolyPose = desiredRolyPose
            let texs = PixelArt.rolyPoseTextures(desiredRolyPose, dark: dark)
            if let f = texs.first {
                let rolyH = (54 * s).rounded()
                let asp = f.size().width / max(f.size().height, 1)
                rolyNode.size = CGSize(width: (rolyH * asp).rounded(), height: rolyH)
                applyFrameLoop(to: rolyNode, textures: texs, timePerFrame: 0.65)
            }
        }

        // Desired active luggage items
        var desired: [(item: SceneItem, idx: Int, x: CGFloat, y: CGFloat, onPlatform: Bool)] = []
        for (i, pair) in zip(waiting, waitingCenters).enumerated() {
            desired.append((pair.0, i, pair.1.rounded(), groundSK, false))
        }
        for (i, pair) in zip(leaving, leavingCenters).enumerated() {
            desired.append((pair.0, i + 1, pair.1.rounded(), platformSK, true))
        }
        let activeIDs = Set(desired.map(\.item.id))

        // Remove stale luggage nodes
        for (id, entry) in luggageNodes where !activeIDs.contains(id) {
            entry.container.removeFromParent()
            entry.shadow.removeFromParent()
            luggageNodes.removeValue(forKey: id)
        }

        hotspots.removeAll()
        if let halNode {
            hotspots.append(Hotspot(id: "hal", rect: CGRect(x: halHomeX - 24 * s, y: platformSK, width: 48 * s, height: halHeight)))
            _ = halNode
        }
        let flagTexs = PixelArt.flagTextures(dark: dark)
        var didAnimateTransfer = false

        for target in desired {
            let item = target.item
            let scale = 0.68 + CGFloat(item.weight.squareRoot()) * 0.36
            let h = (46 * scale * s).rounded()
            let propKind: DioramaProp = switch target.idx % 3 {
            case 0: .suitcaseCobalt
            case 1: .suitcaseCoral
            default: .parcelTaped
            }

            if var existing = luggageNodes[item.id] {
                // Keep texture, scale & shadow strictly synced as app sizes arrive or slots shift
                if existing.propKind != propKind, let newTex = PixelArt.texture(propKind.rawValue, dark: dark) {
                    existing.sprite.texture = newTex
                    existing.propKind = propKind
                }
                if let tex = existing.sprite.texture {
                    let asp = tex.size().width / max(tex.size().height, 1)
                    let newW = (h * asp).rounded()
                    existing.sprite.size = CGSize(width: newW, height: h)
                    existing.shadow.size = CGSize(width: max(18, (newW * 0.84).rounded()), height: 5)
                }
                existing.container.zPosition = target.onPlatform ? 18 : 12

                let changedPlatform = existing.onPlatform != target.onPlatform
                let destPt = CGPoint(x: target.x, y: target.y)
                if animateTransfers && (changedPlatform || abs(existing.container.position.x - destPt.x) > 4) {
                    didAnimateTransfer = true
                    let dur: TimeInterval = changedPlatform ? 0.34 : 0.22
                    let moveX = SKAction.moveTo(x: destPt.x, duration: dur)
                    moveX.timingMode = .easeInEaseOut
                    let arcY = SKAction.sequence([
                        SKAction.moveTo(y: max(existing.container.position.y, destPt.y) + (changedPlatform ? 18 : 0), duration: dur * 0.45),
                        SKAction.moveTo(y: destPt.y, duration: dur * 0.55),
                    ])
                    existing.container.run(SKAction.sequence([
                        SKAction.group([moveX, arcY]),
                        SKAction.run { [weak self] in
                            guard let self, changedPlatform else { return }
                            self.spawnDustBurst(at: CGPoint(x: destPt.x, y: destPt.y + 2), dark: self.dark, count: 4)
                        },
                    ]), withKey: "luggageMove")
                    existing.shadow.run(SKAction.move(to: CGPoint(x: destPt.x, y: destPt.y - 2), duration: dur), withKey: "luggageMove")
                } else {
                    existing.container.removeAction(forKey: "luggageMove")
                    existing.shadow.removeAction(forKey: "luggageMove")
                    existing.container.position = destPt
                    existing.shadow.position = CGPoint(x: destPt.x, y: destPt.y - 2)
                }

                // Manage fluttering terracotta departure flag
                if target.onPlatform && existing.flag == nil, let fFirst = flagTexs.first {
                    let flag = makeFloorSprite(texture: fFirst, height: 26 * s, zPosition: 2)
                    flag.position = CGPoint(x: 14 * s, y: (h * 0.74).rounded())
                    existing.container.addChild(flag)
                    applyFrameLoop(to: flag, textures: flagTexs, timePerFrame: 0.30)
                    existing.flag = flag
                } else if !target.onPlatform, let oldFlag = existing.flag {
                    oldFlag.removeFromParent()
                    existing.flag = nil
                }

                // If uninstalling (`isMoving`), slide queued luggage toward the golden → arrow!
                if state.isMoving && target.onPlatform {
                    if existing.container.action(forKey: "departSlide") == nil {
                        let slide = SKAction.repeatForever(SKAction.sequence([
                            SKAction.moveBy(x: 12, y: 0, duration: 0.45),
                            SKAction.moveBy(x: -12, y: 0, duration: 0.45),
                        ]))
                        existing.container.run(slide, withKey: "departSlide")
                    }
                } else {
                    existing.container.removeAction(forKey: "departSlide")
                }

                existing.onPlatform = target.onPlatform
                luggageNodes[item.id] = existing
            } else if let tex = PixelArt.texture(propKind.rawValue, dark: dark) {
                let container = SKNode()
                container.position = CGPoint(x: target.x, y: target.y)
                container.zPosition = target.onPlatform ? 18 : 12
                let sprite = makeFloorSprite(texture: tex, height: h, zPosition: 1)
                container.addChild(sprite)

                var flagNode: SKSpriteNode?
                if target.onPlatform, let fFirst = flagTexs.first {
                    let flag = makeFloorSprite(texture: fFirst, height: 26 * s, zPosition: 2)
                    flag.position = CGPoint(x: 14 * s, y: (h * 0.74).rounded())
                    container.addChild(flag)
                    applyFrameLoop(to: flag, textures: flagTexs, timePerFrame: 0.30)
                    flagNode = flag
                }

                let sh = makeFloorShadow(width: sprite.size.width * 0.84, height: 5, dark: dark, zPosition: 6)
                sh.position = CGPoint(x: target.x, y: target.y - 2)
                addChild(sh)
                addChild(container)
                luggageNodes[item.id] = (container: container, sprite: sprite, shadow: sh, flag: flagNode, onPlatform: target.onPlatform, propKind: propKind)
            }

            hotspots.append(Hotspot(id: item.id, rect: CGRect(x: target.x - 36 * s, y: target.y, width: 72 * s, height: h + 14 * s)))
        }

        if didAnimateTransfer {
            transferBoostUntil = lastUpdateTime + 0.55
            setPreferredFPS(15)
            if let roly = rolyNode {
                spawnEmote(.sparkle, at: CGPoint(x: roly.position.x, y: roly.position.y + rolyHeight + 8), dark: dark, throttle: 0.35)
            }
        } else {
            setPreferredFPS(anyLeaving ? 12 : 6)
        }
    }

    override func update(_ currentTime: TimeInterval) {
        lastUpdateTime = currentTime
        if transferBoostUntil > 0 && currentTime >= transferBoostUntil {
            transferBoostUntil = 0
            let anyLeaving = state.isMoving || state.packages.contains { $0.selected > 0 }
            setPreferredFPS(anyLeaving ? 12 : 6)
        }
    }

    private func walkRoly(to targetX: CGFloat, faceRight: Bool) {
        guard let roly = rolyNode else { return }
        let maxWalkX = max(rolyHomeX, halHomeX - 72)
        let clampedX = min(max(targetX, rolyHomeX), maxWalkX).rounded()
        let dist = abs(clampedX - roly.position.x)
        roly.removeAction(forKey: "stationWalk")
        rolyShadow?.removeAction(forKey: "stationWalk")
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
        let dur = TimeInterval(min(0.75, max(0.20, dist / 165.0)))
        let move = SKAction.moveTo(x: clampedX, duration: dur)
        move.timingMode = .easeInEaseOut
        rolyShadow?.run(move, withKey: "stationWalk")
        roly.run(SKAction.sequence([
            move,
            SKAction.run { [weak self] in
                guard let self, let r = self.rolyNode else { return }
                r.xScale = faceRight ? -1 : 1
                let pose = self.lastRolyPose ?? .idle
                let settle = PixelArt.rolyPoseTextures(pose, dark: self.dark)
                if let sf = settle.first {
                    let asp = sf.size().width / max(sf.size().height, 1)
                    r.size = CGSize(width: (self.rolyHeight * asp).rounded(), height: self.rolyHeight)
                    self.applyFrameLoop(to: r, textures: settle, timePerFrame: 0.65, key: "anim")
                }
                let anyLeaving = self.state.isMoving || self.state.packages.contains { $0.selected > 0 }
                self.setPreferredFPS(anyLeaving ? 12 : 6)
            },
        ]), withKey: "stationWalk")
    }

    override func onHoverChanged(_ id: String?) {
        onHoverChange?(id == "hal" ? nil : id)
        if let id, let entry = luggageNodes[id] {
            chevron?.position = CGPoint(x: entry.container.position.x, y: entry.container.position.y + entry.sprite.size.height + 12)
            chevron?.isHidden = false
            if !entry.onPlatform {
                walkRoly(to: entry.container.position.x - 44, faceRight: true)
            }
        } else {
            chevron?.isHidden = true
            walkRoly(to: rolyHomeX, faceRight: true)
        }
    }

    override func onHotspotClicked(_ id: String, commandPressed: Bool) {
        if id == "hal", let hal = halNode {
            pulseGroundedTap(hal)
            let waveTexs = PixelArt.castTextures(.halWaving, dark: dark)
            applyFrameLoop(to: hal, textures: waveTexs, timePerFrame: 0.14)
            spawnEmote(.note, at: CGPoint(x: hal.position.x, y: hal.position.y + halHeight + 8), dark: dark, throttle: 0.25)
            halWasWaving = nil
            transferBoostUntil = lastUpdateTime + 0.9
            setPreferredFPS(15)
            return
        }
        if let entry = luggageNodes[id] {
            pulseGroundedTap(entry.sprite)
        }
        onTap?(id, commandPressed)
    }
}

// MARK: - 4. Disk Usage: Living 16-Bit Archive Warehouse SKScene

/// GPU-accelerated 16-bit Archive Warehouse:
/// - Ottilie the archivist snail smoothly glides along the wooden floor to inspect whichever
///   folder crate or file canister you hover, holding up her sparkling magnifying glass!
/// - Heavy crates & canisters stay grounded with crisp pixel `▼` chevron + 2-frame fluttering flags
/// - Roly walks with real 4-frame stride during disk scan
@MainActor
final class WarehouseSKScene: BaseDioramaSKScene {
    struct State: Equatable {
        var containers: [SceneItem] = []
        var diskPercent: Double = 0
        var isScanning: Bool = false
        var reserve: CGFloat = 0
        var dark: Bool = false
        var quiet: Bool = false
    }

    var state = State()
    var onHoverChange: ((String?) -> Void)?
    var onTap: ((String) -> Void)?

    private var chevron: SKSpriteNode?
    private var ottilieNode: SKSpriteNode?
    private var ottilieShadow: SKSpriteNode?
    private var rolyNode: SKSpriteNode?
    private var rolyShadow: SKSpriteNode?
    private var itemNodes: [String: (sprite: SKSpriteNode, cx: CGFloat, topY: CGFloat)] = [:]

    private var stageLeft: CGFloat = 24
    private var itemsRight: CGFloat = 400
    private var ottilieHomeX: CGFloat = 60
    private var ottilieHeight: CGFloat = 46
    private var rolyHomeX: CGFloat = 400
    private var rolyHeight: CGFloat = 56
    private var lastUpdateTime: TimeInterval = 0
    private var scanTime: TimeInterval = 0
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
        itemNodes.removeAll()

        let W = size.width
        let H = size.height
        let hasTags = !state.quiet && !state.containers.isEmpty
        let floorY = H * (hasTags ? 0.81 : (state.quiet ? 0.84 : 0.885))
        let groundSK = skY(floorY)
        let s = min(1.0, max(0.72, H / 210.0))
        stageLeft = state.reserve > 0 ? state.reserve + 26 : 24
        rolyHomeX = (W - 48).rounded()
        itemsRight = max(stageLeft + 120, rolyHomeX - 60)
        let shown = state.containers.fitting(itemsRight - stageLeft, slot: 88)
        let centers = DioramaLayout.slots(count: shown.count, minX: stageLeft + 52, maxX: itemsRight)

        if !state.quiet {
            let atm = SKNode()
            addChild(atm)
            buildAtmosphere(in: CGRect(x: stageLeft, y: groundSK + 18, width: max(60, W - stageLeft - 24), height: max(40, H - groundSK - 28)), dark: dark, parent: atm)
        }

        let ch = makeInspectChevron(dark: dark)
        addChild(ch)
        chevron = ch

        if shown.isEmpty {
            let count = DioramaLayout.crateStackCount(memoryPercent: state.diskPercent)
            let previewSlots = DioramaLayout.slots(count: max(2, min(4, count)), minX: stageLeft + 52, maxX: itemsRight)
            for (idx, cx) in previewSlots.enumerated() {
                let isCrate = idx != previewSlots.count - 1
                let h = ((isCrate ? (50 + CGFloat(idx % 2) * 14) : 52) * s).rounded()
                if let tex = PixelArt.texture((isCrate ? DioramaProp.warehouseCrate : .fileJar).rawValue, dark: dark) {
                    let sp = makeFloorSprite(texture: tex, height: h, zPosition: 10)
                    sp.position = CGPoint(x: cx.rounded(), y: groundSK)
                    let sh = makeFloorShadow(width: sp.size.width * 0.84, height: 6, dark: dark, zPosition: 6)
                    sh.position = CGPoint(x: cx.rounded(), y: groundSK - 2)
                    addChild(sh)
                    addChild(sp)
                    let previewID = "preview-\(idx)"
                    itemNodes[previewID] = (sprite: sp, cx: cx.rounded(), topY: groundSK + h)
                    hotspots.append(Hotspot(id: previewID, rect: CGRect(x: cx.rounded() - 36, y: groundSK, width: 72, height: h + 12)))
                }
            }
            ottilieHomeX = (stageLeft + 26).rounded()
            ottilieHeight = (52 * s).rounded()
        } else {
            let flagTexs = PixelArt.flagTextures(dark: dark)
            for (item, rawX) in zip(shown, centers) {
                let cx = rawX.rounded()
                let isDir = item.extra > 0.5
                let isSel = item.selected > 0
                let scale = 0.64 + CGFloat(item.weight.squareRoot()) * 0.44
                let h = ((isDir ? 56 : 52) * scale * s).rounded()
                guard let tex = PixelArt.texture((isDir ? DioramaProp.warehouseCrate : .fileJar).rawValue, dark: dark) else { continue }
                let sp = makeFloorSprite(texture: tex, height: h, zPosition: 10)
                sp.position = CGPoint(x: cx, y: groundSK)
                let sh = makeFloorShadow(width: sp.size.width * 0.84, height: 6, dark: dark, zPosition: 6)
                sh.position = CGPoint(x: cx, y: groundSK - 2)
                addChild(sh)
                addChild(sp)

                if isSel, let fFirst = flagTexs.first {
                    let flag = makeFloorSprite(texture: fFirst, height: 28, zPosition: 12)
                    flag.position = CGPoint(x: cx + 16, y: groundSK + (h * 0.74).rounded())
                    addChild(flag)
                    applyFrameLoop(to: flag, textures: flagTexs, timePerFrame: 0.30)
                }

                itemNodes[item.id] = (sprite: sp, cx: cx, topY: groundSK + h)
                hotspots.append(Hotspot(id: item.id, rect: CGRect(x: cx - 38, y: groundSK, width: 76, height: h + 12)))
            }
            ottilieHomeX = max(stageLeft + 24, (centers.first ?? stageLeft + 54) - 50).rounded()
            ottilieHeight = (46 * s).rounded()
        }

        // Ottilie the Archive Snail
        let ottMember: CastMember = state.isScanning ? .ottilieSearching : .ottilieIdle
        let ottTexs = PixelArt.castTextures(ottMember, dark: dark)
        if let first = ottTexs.first {
            let ott = makeFloorSprite(texture: first, height: ottilieHeight, zPosition: 16)
            ott.position = CGPoint(x: ottilieHomeX, y: groundSK - 4)
            let os = makeFloorShadow(width: ott.size.width * 0.84, height: 5, dark: dark, zPosition: 12)
            os.position = CGPoint(x: ottilieHomeX, y: groundSK - 6)
            addChild(os)
            addChild(ott)
            ottilieShadow = os
            ottilieNode = ott
            applyFrameLoop(to: ott, textures: ottTexs, timePerFrame: state.isScanning ? 0.36 : 0.78)
        }

        // Roly supervising on the right (real 4-frame walk when scanning!)
        rolyHeight = (56 * s).rounded()
        let rolyTexs = state.isScanning ? PixelArt.rolyWalkTextures(dark: dark) : PixelArt.rolyPoseTextures(.idle, dark: dark)
        if let first = rolyTexs.first {
            // Native Roly faces LEFT -> xScale = +1 faces left toward the crates!
            let roly = makeFloorSprite(texture: first, height: rolyHeight, facingRightFlip: false, zPosition: 16)
            roly.position = CGPoint(x: rolyHomeX, y: groundSK - 4)
            let rs = makeFloorShadow(width: roly.size.width * 0.82, height: 5, dark: dark, zPosition: 12)
            rs.position = CGPoint(x: rolyHomeX, y: groundSK - 6)
            addChild(rs)
            addChild(roly)
            rolyShadow = rs
            rolyNode = roly
            applyFrameLoop(to: roly, textures: rolyTexs, timePerFrame: state.isScanning ? 0.14 : 0.68)
        }
        setPreferredFPS(state.isScanning ? 15 : 6)
    }

    private func glideOttilie(to targetX: CGFloat, searching: Bool) {
        guard let ott = ottilieNode else { return }
        let clampedX = min(max(targetX, stageLeft + 22), itemsRight - 10).rounded()
        let dist = abs(clampedX - ott.position.x)
        let member: CastMember = searching ? .ottilieSearching : .ottilieIdle
        let texs = PixelArt.castTextures(member, dark: dark)
        if let f = texs.first {
            let asp = f.size().width / max(f.size().height, 1)
            ott.size = CGSize(width: (ottilieHeight * asp).rounded(), height: ottilieHeight)
            applyFrameLoop(to: ott, textures: texs, timePerFrame: searching ? 0.34 : 0.78)
        }
        // Native Ottilie faces RIGHT (`xScale = +1` right, `-1` left)
        if dist > 6 {
            ott.xScale = clampedX >= ott.position.x ? 1 : -1
        } else {
            ott.xScale = 1
        }
        setPreferredFPS(15)
        let dur = TimeInterval(min(0.95, max(0.24, dist / 140.0)))
        let move = SKAction.moveTo(x: clampedX, duration: dur)
        move.timingMode = .easeInEaseOut
        ottilieShadow?.run(move, withKey: "glide")
        ott.run(SKAction.sequence([
            move,
            SKAction.run { [weak self] in
                ott.xScale = 1
                guard let self else { return }
                self.setPreferredFPS(self.state.isScanning ? 15 : 6)
            },
        ]), withKey: "glide")
    }

    override func onHoverChanged(_ id: String?) {
        onHoverChange?(id?.hasPrefix("preview-") == true ? nil : id)
        if let id, let info = itemNodes[id] {
            chevron?.position = CGPoint(x: info.cx, y: info.topY + 10)
            chevron?.isHidden = false
            glideOttilie(to: info.cx - 46, searching: true)
            if id.hasPrefix("preview-") {
                spawnEmote(.sparkle, at: CGPoint(x: info.cx, y: info.topY + 8), dark: dark, throttle: 0.7)
            }
        } else {
            chevron?.isHidden = true
            glideOttilie(to: ottilieHomeX, searching: state.isScanning)
        }
    }

    override func onHotspotClicked(_ id: String, commandPressed: Bool) {
        if let info = itemNodes[id] {
            pulseGroundedTap(info.sprite)
            spawnDustBurst(at: CGPoint(x: info.cx, y: info.sprite.position.y + 6), dark: dark, count: 3)
        }
        if id.hasPrefix("preview-") {
            onTap?("scan")
        } else {
            onTap?(id)
        }
    }

    override func update(_ currentTime: TimeInterval) {
        let dt = lastUpdateTime == 0 ? 0 : min(0.15, currentTime - lastUpdateTime)
        lastUpdateTime = currentTime
        guard dt > 0, state.isScanning, let roly = rolyNode else { return }

        scanTime += dt
        let step = DioramaLayout.patrolStep(time: scanTime, cycleDuration: 4.8)
        let x = (rolyHomeX - 10 + step.offsetFraction * 12).rounded()
        roly.position.x = x
        rolyShadow?.position.x = x
        roly.xScale = step.facingLeft ? 1 : -1
    }
}

// MARK: - 5. Processes: Living 16-Bit Boiler Control Room SKScene

/// GPU-accelerated 16-bit Boiler Control Room:
/// - Rigidly locked live CPU gauge needle + 5-slot flickering pixel furnace embers inside each boiler
/// - Sculpted GPU billowing steam clouds rising straight into the overhead brass manifold pipe
/// - Clicking a boiler drops a warm overhead spotlight cone and sends Volt trotting right beside
///   that boiler to inspect it with his wrench!
@MainActor
final class ControlRoomSKScene: BaseDioramaSKScene {
    struct State: Equatable {
        var machines: [SceneItem] = []
        var activeID: String? = nil
        var dark: Bool = false
        var quiet: Bool = false
    }

    var state = State()
    var onHoverChange: ((String?) -> Void)?
    var onTap: ((String) -> Void)?

    private struct BoilerVisual {
        let item: SceneItem
        let cx: CGFloat
        let node: SKSpriteNode
        let needle: SKSpriteNode
        let embers: [SKSpriteNode]
        let isHot: Bool
        var steamAcc: TimeInterval
    }

    private var chevron: SKSpriteNode?
    private var spotlight: SKSpriteNode?
    private var voltNode: SKSpriteNode?
    private var voltShadow: SKSpriteNode?
    private var rolyNode: SKSpriteNode?
    private var rolyShadow: SKSpriteNode?
    private var boilers: [BoilerVisual] = []
    private var voltWasAlarmed: Bool?

    private var voltHomeX: CGFloat = 54
    private var voltHeight: CGFloat = 60
    private var rolyHeight: CGFloat = 56
    private var lastUpdateTime: TimeInterval = 0
    private var emberClock: Double = 0
    private var sweatTimer: TimeInterval = 4.0
    private var hasBuilt = false

    func apply(_ newState: State, size: CGSize) {
        let machineIDsChanged = newState.machines.prefix(4).map(\.id) != state.machines.prefix(4).map(\.id)
        let hotFlagsChanged = newState.machines.prefix(4).enumerated().map { $0.element.weight >= 0.50 || ($0.offset == 0 && $0.element.weight >= 0.35) }
            != state.machines.prefix(4).enumerated().map { $0.element.weight >= 0.50 || ($0.offset == 0 && $0.element.weight >= 0.35) }
        let activeChanged = newState.activeID != state.activeID
        let fullRebuild = !hasBuilt || newState.dark != state.dark || newState.quiet != state.quiet || size != lastSize || machineIDsChanged || hotFlagsChanged

        state = newState
        dark = newState.dark
        if fullRebuild {
            lastSize = size
            rebuild(size: size)
        } else {
            // Live telemetry update without rebuilding nodes or breaking Volt's walk!
            let shown = Array(state.machines.prefix(4))
            for i in 0..<min(shown.count, boilers.count) {
                let item = shown[i]
                boilers[i] = BoilerVisual(
                    item: item,
                    cx: boilers[i].cx,
                    node: boilers[i].node,
                    needle: boilers[i].needle,
                    embers: boilers[i].embers,
                    isHot: boilers[i].isHot,
                    steamAcc: boilers[i].steamAcc
                )
            }
            if activeChanged {
                updateSpotlightAndVolt(animated: true)
            }
            updateVoltMood()
            updateControlRoomFPS()
        }
    }

    private func updateControlRoomFPS() {
        let activeSteam = boilers.contains { $0.item.weight >= 0.20 }
        let voltMoving = voltNode?.action(forKey: "voltWalk") != nil
        setPreferredFPS((activeSteam || voltMoving) ? 15 : 8)
    }

    private func rebuild(size: CGSize) {
        hasBuilt = true
        voltWasAlarmed = nil
        removeAllChildren()
        hotspots.removeAll()
        boilers.removeAll()

        let W = size.width
        let H = size.height
        let floorY = H * (state.quiet ? 0.84 : 0.81)
        let groundSK = skY(floorY)
        let s = min(1.0, max(0.72, H / 194.0))
        voltHomeX = 54
        let rolyX = (W - 50).rounded()
        let boilersLeft = voltHomeX + 64
        let boilersRight = max(boilersLeft + 140, rolyX - 64)
        let shown = Array(state.machines.prefix(4))
        let centers = DioramaLayout.slots(count: shown.count, minX: boilersLeft, maxX: boilersRight)

        // Overhead warm spotlight cone (batched SKSpriteNode texture, zero SKShapeNode)
        let spot = SKSpriteNode(
            texture: Self.spotlightConeTexture(dark: dark),
            size: CGSize(width: 112, height: max(20, (H - groundSK).rounded()))
        )
        spot.anchorPoint = CGPoint(x: 0.5, y: 0.0)
        spot.position = CGPoint(x: W * 0.5, y: groundSK)
        spot.zPosition = 4
        spot.alpha = 0
        addChild(spot)
        spotlight = spot

        let ch = makeInspectChevron(dark: dark)
        addChild(ch)
        chevron = ch

        // Build top-4 steam boilers
        for (idx, pair) in zip(shown, centers).enumerated() {
            let item = pair.0
            let cx = pair.1.rounded()
            let isHot = item.weight >= 0.50 || (idx == 0 && item.weight >= 0.35)
            let h = ((64 + CGFloat(item.extra.squareRoot()) * 20) * s).rounded()
            guard let tex = PixelArt.texture((isHot ? DioramaProp.boilerHot : .boilerCool).rawValue, dark: dark) else { continue }

            let node = makeFloorSprite(texture: tex, height: h, zPosition: 10)
            node.position = CGPoint(x: cx, y: groundSK)
            let w = node.size.width
            let sh = makeFloorShadow(width: w * 0.84, height: 6, dark: dark, zPosition: 6)
            sh.position = CGPoint(x: cx, y: groundSK - 2)
            addChild(sh)
            addChild(node)

            // Live CPU needle centered inside circular white dial (batched SKSpriteNode)
            let dialX = (-w * 0.5 + w * 0.495).rounded()
            let dialY = (h * 0.540).rounded()
            let needleLen = max(4, (min(w, h) * 0.115).rounded())
            let needle = SKSpriteNode(
                color: item.weight >= 0.65
                    ? NSColor(red: 0.78, green: 0.24, blue: 0.17, alpha: 1)
                    : NSColor(red: 0.165, green: 0.118, blue: 0.102, alpha: 1),
                size: CGSize(width: 2, height: needleLen)
            )
            needle.anchorPoint = CGPoint(x: 0.5, y: 0.0)
            needle.position = CGPoint(x: dialX, y: dialY)
            needle.zPosition = 2
            node.addChild(needle)

            let rivet = SKSpriteNode(color: NSColor(red: 0.165, green: 0.118, blue: 0.102, alpha: 1), size: CGSize(width: 3, height: 3))
            rivet.position = CGPoint(x: dialX, y: dialY)
            rivet.zPosition = 3
            node.addChild(rivet)

            // 5 vertical glowing ember columns tucked cleanly inside the 5 firebox grate openings
            // (top-down y=0.640..0.762 -> SK y=0.238..0.360)
            let slotXs: [CGFloat] = [0.305, 0.400, 0.495, 0.590, 0.685]
            let slotW = max(2, (w * 0.055).rounded())
            let grateBottom = (h * 0.238).rounded()
            var embers: [SKSpriteNode] = []
            for fx in slotXs {
                let ember = SKSpriteNode(
                    color: isHot
                        ? NSColor(red: 0.96, green: 0.80, blue: 0.42, alpha: 0.88)
                        : NSColor(red: 0.48, green: 0.66, blue: 0.88, alpha: 0.62),
                    size: CGSize(width: slotW, height: 4)
                )
                ember.anchorPoint = CGPoint(x: 0.5, y: 0.0)
                ember.position = CGPoint(x: (-w * 0.5 + w * fx).rounded(), y: grateBottom)
                ember.zPosition = 2
                node.addChild(ember)
                embers.append(ember)
            }

            boilers.append(BoilerVisual(
                item: item, cx: cx, node: node, needle: needle, embers: embers, isHot: isHot,
                steamAcc: Double(idx) * 0.19
            ))
            hotspots.append(Hotspot(id: item.id, rect: CGRect(x: cx - max(32, w * 0.6), y: groundSK, width: max(64, w * 1.2), height: h + 8)))
        }

        // Volt the Frog Engineer
        let busiest = shown.first?.weight ?? 0
        let alarmed = busiest >= 0.65
        voltHeight = (60 * s).rounded()
        let voltTexs = PixelArt.castTextures(alarmed ? .voltAlarmed : .voltCalm, dark: dark)
        if let first = voltTexs.first {
            let volt = makeFloorSprite(texture: first, height: voltHeight, zPosition: 18)
            volt.position = CGPoint(x: voltHomeX, y: groundSK - 3)
            let vs = makeFloorShadow(width: volt.size.width * 0.84, height: 5, dark: dark, zPosition: 14)
            vs.position = CGPoint(x: voltHomeX, y: groundSK - 5)
            addChild(vs)
            addChild(volt)
            voltShadow = vs
            voltNode = volt
            applyFrameLoop(to: volt, textures: voltTexs, timePerFrame: alarmed ? 0.28 : 0.65)
            hotspots.append(Hotspot(id: "volt", rect: CGRect(x: voltHomeX - 24, y: groundSK - 4, width: 48, height: voltHeight + 6)))
        }

        // Roly supervising on the right
        rolyHeight = (56 * s).rounded()
        let rolyTexs = PixelArt.rolyPoseTextures(busiest >= 0.85 ? .worried : .idle, dark: dark)
        if let first = rolyTexs.first {
            let roly = makeFloorSprite(texture: first, height: rolyHeight, facingRightFlip: false, zPosition: 16)
            roly.position = CGPoint(x: rolyX, y: groundSK - 3)
            let rs = makeFloorShadow(width: roly.size.width * 0.82, height: 5, dark: dark, zPosition: 12)
            rs.position = CGPoint(x: rolyX, y: groundSK - 5)
            addChild(rs)
            addChild(roly)
            rolyShadow = rs
            rolyNode = roly
            applyFrameLoop(to: roly, textures: rolyTexs, timePerFrame: busiest >= 0.85 ? 0.32 : 0.68)
            hotspots.append(Hotspot(id: "roly", rect: CGRect(x: rolyX - 30, y: groundSK - 4, width: 60, height: rolyHeight + 6)))
        }

        updateSpotlightAndVolt(animated: false)
        updateControlRoomFPS()
    }

    private func updateVoltMood() {
        guard let voltNode else { return }
        let busiest = state.machines.first?.weight ?? 0
        let alarmed = busiest >= 0.65
        guard voltWasAlarmed != alarmed else { return }
        voltWasAlarmed = alarmed
        let texs = PixelArt.castTextures(alarmed ? .voltAlarmed : .voltCalm, dark: dark)
        if let f = texs.first {
            let asp = f.size().width / max(f.size().height, 1)
            voltNode.size = CGSize(width: (voltHeight * asp).rounded(), height: voltHeight)
            applyFrameLoop(to: voltNode, textures: texs, timePerFrame: alarmed ? 0.28 : 0.65)
        }
    }

    private func updateSpotlightAndVolt(animated: Bool) {
        if let active = state.activeID, let target = boilers.first(where: { $0.item.id == active }) {
            let targetX = max(voltHomeX, target.cx - 56).rounded()
            if animated {
                spotlight?.run(SKAction.group([
                    SKAction.moveTo(x: target.cx, duration: 0.24),
                    SKAction.fadeAlpha(to: 1.0, duration: 0.20),
                ]))
                moveVolt(to: targetX, faceRight: true)
            } else {
                spotlight?.position.x = target.cx
                spotlight?.alpha = 1.0
                voltNode?.position.x = targetX
                voltShadow?.position.x = targetX
                voltNode?.xScale = 1
            }
        } else {
            if animated {
                spotlight?.run(SKAction.fadeAlpha(to: 0.0, duration: 0.20))
                moveVolt(to: voltHomeX, faceRight: true)
            } else {
                spotlight?.alpha = 0.0
                voltNode?.position.x = voltHomeX
                voltShadow?.position.x = voltHomeX
                voltNode?.xScale = 1
            }
        }
    }

    private func moveVolt(to targetX: CGFloat, faceRight: Bool) {
        guard let volt = voltNode else { return }
        let dist = abs(targetX - volt.position.x)
        guard dist > 4 else { volt.xScale = faceRight ? 1 : -1; return }
        // Native Volt faces RIGHT (`xScale = +1` right, `-1` left)
        volt.xScale = targetX >= volt.position.x ? 1 : -1
        let dur = TimeInterval(min(0.65, max(0.20, dist / 240.0)))
        let move = SKAction.moveTo(x: targetX, duration: dur)
        move.timingMode = .easeInEaseOut
        let hopCount = max(1, Int((dist / 36.0).rounded()))
        let oneStep = SKAction.sequence([
            SKAction.moveBy(x: 0, y: 4, duration: dur / Double(hopCount * 2)),
            SKAction.moveBy(x: 0, y: -4, duration: dur / Double(hopCount * 2)),
        ])
        setPreferredFPS(15)
        voltShadow?.run(move, withKey: "voltWalk")
        volt.run(SKAction.sequence([
            SKAction.group([move, SKAction.repeat(oneStep, count: hopCount)]),
            SKAction.run { [weak self] in
                volt.xScale = faceRight ? 1 : -1
                self?.updateControlRoomFPS()
            },
        ]), withKey: "voltWalk")
    }

    override func onHoverChanged(_ id: String?) {
        onHoverChange?((id == "volt" || id == "roly") ? nil : id)
        if let id, let b = boilers.first(where: { $0.item.id == id }) {
            chevron?.position = CGPoint(x: b.cx, y: b.node.position.y + b.node.size.height + 12)
            chevron?.isHidden = false
            if let volt = voltNode {
                // Native Volt faces RIGHT (`xScale = +1` right, `-1` left)
                volt.xScale = b.cx >= volt.position.x ? 1 : -1
            }
        } else {
            chevron?.isHidden = true
            voltNode?.xScale = 1
        }
    }

    override func onHotspotClicked(_ id: String, commandPressed: Bool) {
        if id == "volt", let volt = voltNode {
            pulseGroundedTap(volt)
            spawnEmote(.note, at: CGPoint(x: volt.position.x, y: volt.position.y + voltHeight + 8), dark: dark, throttle: 0.25)
            return
        }
        if id == "roly", let roly = rolyNode {
            pulseGroundedTap(roly)
            spawnEmote(.sparkle, at: CGPoint(x: roly.position.x, y: roly.position.y + rolyHeight + 8), dark: dark, throttle: 0.25)
            return
        }
        if let b = boilers.first(where: { $0.item.id == id }) {
            pulseGroundedTap(b.node)
            spawnDustBurst(at: CGPoint(x: b.cx, y: b.node.position.y + b.node.size.height), dark: dark, count: 3)
        }
        onTap?(id)
    }

    override func update(_ currentTime: TimeInterval) {
        let dt = lastUpdateTime == 0 ? 0 : min(0.15, currentTime - lastUpdateTime)
        lastUpdateTime = currentTime
        guard dt > 0 else { return }
        emberClock += dt

        if boilers.contains(where: \.isHot), let volt = voltNode {
            sweatTimer -= dt
            if sweatTimer <= 0 {
                sweatTimer = Double.random(in: 6.0...9.0)
                spawnEmote(.sweat, at: CGPoint(x: volt.position.x, y: volt.position.y + voltHeight + 8), dark: dark, throttle: 2.0)
            }
        }

        for i in boilers.indices {
            let b = boilers[i]
            let cpu = min(max(b.item.weight, 0), 1)
            let mem = min(max(b.item.extra, 0), 1)

            // 1. Live pressure needle (subtle pressure quiver only when >= 55% CPU)
            let quiver = cpu >= 0.55 ? sin(emberClock * 20.0 + Double(i) * 2.1) * (2.5 + cpu * 2.5) : 0
            let deg = DioramaLayout.boilerNeedleDegrees(cpuFraction: cpu) + quiver
            b.needle.zRotation = -CGFloat(deg * .pi / 180.0)

            // 2. Flickering 5-slot furnace firebox embers strictly inside the vertical grate
            let grateH = (b.node.size.height * 0.122).rounded()
            let baseFill = 0.25 + mem * 0.72
            for (slotIdx, ember) in b.embers.enumerated() {
                let flicker = b.isHot
                    ? 0.78 + 0.22 * sin(emberClock * 10.5 + Double(slotIdx * 2 + i) * 1.4)
                    : 0.90 + 0.10 * sin(emberClock * 4.0 + Double(slotIdx + i) * 1.1)
                ember.size.height = max(2, (grateH * CGFloat(baseFill * flicker)).rounded())
            }

            // 3. GPU billowing steam clouds straight out of centered chimney lip toward manifold pipe
            if cpu >= 0.20 {
                boilers[i].steamAcc += dt
                let interval = max(0.30, 0.95 - cpu * 0.60)
                if boilers[i].steamAcc >= interval {
                    boilers[i].steamAcc = 0
                    let origin = CGPoint(x: b.cx, y: b.node.position.y + b.node.size.height - 2)
                    spawnSteamPuff(at: origin, intensity: cpu, dark: dark)
                }
            }
        }
    }
}

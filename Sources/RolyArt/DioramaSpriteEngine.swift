// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SpriteKit
import SwiftUI

// MARK: - Live Stage Environment Toggle (True in App, False in Offline ArtSheet ImageRenderer)

private struct DioramaLiveStageKey: EnvironmentKey {
    static let defaultValue: Bool = true
}

public extension EnvironmentValues {
    /// Set to `false` inside offline `ImageRenderer` snapshots (such as `ArtSheet`) so dioramas
    /// render synchronously without mounting a live GPU `SKView`.
    var dioramaLiveStage: Bool {
        get { self[DioramaLiveStageKey.self] }
        set { self[DioramaLiveStageKey.self] = newValue }
    }
}

// MARK: - Native macOS Interactive SKView (Adaptive-FPS GPU Rendering, Mouse Tracking, Haptics, Auto-Pause)

/// Transparent GPU-accelerated `SKView` configured for crisp 16-bit pixel art with adaptive frame
/// rate (6–8 fps calm, 15 fps during active motion), automatic zero-CPU pause when occluded,
/// inactive, or under Reduce Motion, pointing-hand hover cursors, and subtle Force Touch haptics.
final class InteractiveDioramaSKView: SKView {
    private var tracking: NSTrackingArea?
    private var occlusionObserver: NSObjectProtocol?
    private var activeObserver: NSObjectProtocol?
    private var resignObserver: NSObjectProtocol?
    private var handCursorActive = false
    private var lastLayoutSize: CGSize = .zero
    private var currentFPS: Int = 8
    private var hasRenderedInitialFrame = false
    var onLayoutSizeChange: ((CGSize) -> Void)?
    var reduceMotion: Bool = false {
        didSet { updatePauseState() }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        allowsTransparency = true
        ignoresSiblingOrder = true
        preferredFramesPerSecond = 6
        isPaused = true
        showsFPS = false
        showsNodeCount = false
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func setTargetFPS(_ fps: Int) {
        let clamped = max(4, min(15, fps))
        guard clamped != currentFPS else { return }
        currentFPS = clamped
        preferredFramesPerSecond = clamped
    }

    override func layout() {
        super.layout()
        let s = bounds.size
        guard s.width > 1, s.height > 1 else { return }
        if s != lastLayoutSize {
            lastLayoutSize = s
            onLayoutSizeChange?(s)
        }
        updatePauseState()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        removeObservers()
        if let win = window {
            occlusionObserver = NotificationCenter.default.addObserver(
                forName: NSWindow.didChangeOcclusionStateNotification,
                object: win,
                queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.updatePauseState() }
            }
            activeObserver = NotificationCenter.default.addObserver(
                forName: NSApplication.didBecomeActiveNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.updatePauseState() }
            }
            resignObserver = NotificationCenter.default.addObserver(
                forName: NSApplication.didResignActiveNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.updatePauseState() }
            }
        }
        updatePauseState()
    }

    private func removeObservers() {
        if let obs = occlusionObserver {
            NotificationCenter.default.removeObserver(obs)
            occlusionObserver = nil
        }
        if let obs = activeObserver {
            NotificationCenter.default.removeObserver(obs)
            activeObserver = nil
        }
        if let obs = resignObserver {
            NotificationCenter.default.removeObserver(obs)
            resignObserver = nil
        }
    }

    func markInitialFrameReady() {
        hasRenderedInitialFrame = true
        updatePauseState()
    }

    func updatePauseState() {
        let visible = window?.occlusionState.contains(.visible) ?? false
        let hasLayout = bounds.size.width > 1 && bounds.size.height > 1
        // Allow one frame when first laid out so Reduce Motion & backgrounded launches show a crisp scene.
        let paused = reduceMotion || !visible || !hasLayout || (hasRenderedInitialFrame && !NSApp.isActive)
        if isPaused != paused { isPaused = paused }
        if scene?.isPaused != paused { scene?.isPaused = paused }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let existing = tracking { removeTrackingArea(existing) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        tracking = area
    }

    override func mouseMoved(with event: NSEvent) {
        guard let diorama = scene as? BaseDioramaSKScene else { return }
        let pt = convert(convert(event.locationInWindow, from: nil), to: diorama)
        let interactive = diorama.handleMouseMove(to: pt)
        setHandCursor(interactive)
    }

    override func mouseExited(with event: NSEvent) {
        setHandCursor(false)
        (scene as? BaseDioramaSKScene)?.handleMouseExit()
    }

    override func mouseDown(with event: NSEvent) {
        guard let diorama = scene as? BaseDioramaSKScene else {
            super.mouseDown(with: event)
            return
        }
        let pt = convert(convert(event.locationInWindow, from: nil), to: diorama)
        let cmd = event.modifierFlags.contains(.command)
        if diorama.handleMouseDown(at: pt, commandPressed: cmd) {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
    }

    private func setHandCursor(_ active: Bool) {
        guard active != handCursorActive else { return }
        handCursorActive = active
        if active {
            NSCursor.pointingHand.push()
        } else {
            NSCursor.pop()
        }
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if newWindow == nil {
            setHandCursor(false)
            isPaused = true
            scene?.isPaused = true
            removeObservers()
        }
        super.viewWillMove(toWindow: newWindow)
    }
}

/// Generic SwiftUI bridge that mounts a single persistent `BaseDioramaSKScene` in a transparent
/// GPU `InteractiveDioramaSKView`, deduplicates `Equatable` state updates, and applies initial
/// layout synchronously in `layout()` with zero stale async closure races.
struct DioramaSKHost<SceneType: BaseDioramaSKScene, State: Equatable>: NSViewRepresentable {
    let state: State
    let makeScene: () -> SceneType
    let configureCallbacks: (SceneType) -> Void
    let applyState: (SceneType, State, CGSize) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @MainActor
    final class Coordinator {
        var latestState: State?
        var appliedState: State?
        var appliedSize: CGSize = .zero
        var applyState: ((SceneType, State, CGSize) -> Void)?

        func sync(view: InteractiveDioramaSKView, size: CGSize) {
            guard size.width > 1, size.height > 1,
                  let scene = view.scene as? SceneType,
                  let state = latestState,
                  let apply = applyState else { return }
            guard state != appliedState || size != appliedSize else { return }
            appliedState = state
            appliedSize = size
            if scene.size != size { scene.size = size }
            apply(scene, state, size)
            view.markInitialFrameReady()
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> InteractiveDioramaSKView {
        let view = InteractiveDioramaSKView(frame: .zero)
        let scene = makeScene()
        scene.scaleMode = .resizeFill
        scene.backgroundColor = .clear
        scene.isPaused = true
        configureCallbacks(scene)
        let coord = context.coordinator
        coord.latestState = state
        coord.applyState = applyState
        view.onLayoutSizeChange = { [weak view] newSize in
            guard let view else { return }
            coord.sync(view: view, size: newSize)
        }
        view.reduceMotion = reduceMotion
        view.isPaused = true
        view.presentScene(scene)
        return view
    }

    func updateNSView(_ view: InteractiveDioramaSKView, context: Context) {
        view.reduceMotion = reduceMotion
        guard let scene = view.scene as? SceneType else { return }
        configureCallbacks(scene)
        let coord = context.coordinator
        coord.latestState = state
        coord.applyState = applyState
        coord.sync(view: view, size: view.bounds.size)
        view.updatePauseState()
    }

    static func dismantleNSView(_ view: InteractiveDioramaSKView, coordinator: Coordinator) {
        view.onLayoutSizeChange = nil
        view.isPaused = true
        view.scene?.isPaused = true
        view.presentScene(nil)
    }
}

// MARK: - Shared 16-Bit SpriteKit Scene Base Class & Pre-Baked Pixel Texture Library

/// Base `SKScene` with reusable 16-bit pixel primitives: nearest-neighbor floor-anchored sprites,
/// pre-baked sculpted pixel steam clouds, pixel dust bursts, sunlit motes & starry night skies,
/// pixel inspect chevron (`▼`), and clean mouse hit-testing.
@MainActor
class BaseDioramaSKScene: SKScene {
    var dark: Bool = false
    var lastSize: CGSize = .zero

    /// Converts top-left SwiftUI `y` to SpriteKit's bottom-left `y`.
    func skY(_ topDownY: CGFloat) -> CGFloat {
        (size.height - topDownY).rounded()
    }

    /// Interactive hotspot record stored in scene coordinates (bottom-left origin).
    struct Hotspot {
        let id: String
        let rect: CGRect
    }

    var hotspots: [Hotspot] = []
    var hoveredID: String?
    private var lastEmoteTime: TimeInterval = -10

    /// Compact 16-bit pixel emote bubbles drawn once and cached in `PixelArt.textureCache`.
    enum PixelEmote: String, CaseIterable {
        case heart
        case sparkle
        case alert
        case sweat
        case note
    }

    func handleMouseMove(to point: CGPoint) -> Bool {
        let hit = hotspots.reversed().first { $0.rect.contains(point) }?.id
        if hit != hoveredID {
            hoveredID = hit
            onHoverChanged(hit)
        }
        onPointerMoved(point)
        return hit != nil
    }

    func handleMouseExit() {
        if hoveredID != nil {
            hoveredID = nil
            onHoverChanged(nil)
        }
        onPointerExited()
    }

    func handleMouseDown(at point: CGPoint, commandPressed: Bool) -> Bool {
        guard let hit = hotspots.reversed().first(where: { $0.rect.contains(point) })?.id else {
            return false
        }
        onHotspotClicked(hit, commandPressed: commandPressed)
        return true
    }

    func onHoverChanged(_ id: String?) {}
    func onPointerMoved(_ point: CGPoint) {}
    func onPointerExited() {}
    func onHotspotClicked(_ id: String, commandPressed: Bool) {}

    /// Adjusts the host `InteractiveDioramaSKView`'s frame rate dynamically (calm 6–8 fps, active 15 fps).
    func setPreferredFPS(_ fps: Int) {
        (view as? InteractiveDioramaSKView)?.setTargetFPS(fps)
    }

    // MARK: - Pixel Node Constructors (100% Batched SKSpriteNode, Zero SKShapeNode Overhead)

    static func floorShadowTexture() -> SKTexture {
        PixelArt.proceduralTexture(key: "sk-shadow-oval", width: 16, height: 6) { ctx, _, _ in
            ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
            ctx.fill(CGRect(x: 4, y: 0, width: 8, height: 6))
            ctx.fill(CGRect(x: 2, y: 1, width: 12, height: 4))
            ctx.fill(CGRect(x: 0, y: 2, width: 16, height: 2))
        }
    }

    static func circleDiscTexture(key: String, rgba: (CGFloat, CGFloat, CGFloat, CGFloat)) -> SKTexture {
        PixelArt.proceduralTexture(key: key, width: 16, height: 16) { ctx, w, h in
            ctx.setFillColor(CGColor(red: rgba.0, green: rgba.1, blue: rgba.2, alpha: rgba.3))
            ctx.fillEllipse(in: CGRect(x: 0, y: 0, width: w, height: h))
        }
    }

    static func spotlightConeTexture(dark: Bool) -> SKTexture {
        PixelArt.proceduralTexture(key: "sk-spot-\(dark ? "d" : "l")", width: 32, height: 32) { ctx, w, h in
            ctx.setFillColor(dark
                ? CGColor(red: 1.0, green: 0.86, blue: 0.50, alpha: 0.16)
                : CGColor(red: 1.0, green: 0.90, blue: 0.55, alpha: 0.22))
            ctx.move(to: CGPoint(x: Double(w) * 0.34, y: Double(h)))
            ctx.addLine(to: CGPoint(x: Double(w) * 0.66, y: Double(h)))
            ctx.addLine(to: CGPoint(x: Double(w), y: 0))
            ctx.addLine(to: CGPoint(x: 0, y: 0))
            ctx.closePath()
            ctx.fillPath()
        }
    }

    func makeFloorSprite(texture: SKTexture, height: CGFloat, facingRightFlip: Bool = false, zPosition z: CGFloat = 10) -> SKSpriteNode {
        let texSize = texture.size()
        let aspect = texSize.width / max(texSize.height, 1)
        let h = height.rounded()
        let w = (h * aspect).rounded()
        let node = SKSpriteNode(texture: texture, size: CGSize(width: w, height: h))
        node.anchorPoint = CGPoint(x: 0.5, y: 0.0)
        node.zPosition = z
        if facingRightFlip { node.xScale = -1 }
        return node
    }

    func makeFloorShadow(width: CGFloat, height: CGFloat = 6, dark: Bool, zPosition z: CGFloat = 5) -> SKSpriteNode {
        let shadow = SKSpriteNode(
            texture: Self.floorShadowTexture(),
            size: CGSize(width: max(18, width.rounded()), height: max(5, height.rounded()))
        )
        shadow.alpha = dark ? 0.44 : 0.23
        shadow.zPosition = z
        return shadow
    }

    /// Runs a true zero-mixel multi-frame pixel animation on `node` (cancels if only 1 texture).
    func applyFrameLoop(to node: SKSpriteNode, textures: [SKTexture], timePerFrame: TimeInterval, key: String = "anim") {
        guard !textures.isEmpty else { return }
        node.removeAction(forKey: key)
        node.texture = textures[0]
        guard textures.count > 1 else { return }
        let loop = SKAction.repeatForever(SKAction.animate(with: textures, timePerFrame: timePerFrame, resize: false, restore: false))
        node.run(loop, withKey: key)
    }

    /// Tactile grounded 1-frame squash-settle strictly on click (never used for idle loops!).
    func pulseGroundedTap(_ node: SKSpriteNode) {
        let dir: CGFloat = node.xScale < 0 ? -1 : 1
        node.removeAction(forKey: "tapPulse")
        let down = SKAction.group([
            SKAction.scaleX(to: dir * 1.04, duration: 0.055),
            SKAction.scaleY(to: 0.94, duration: 0.055),
        ])
        let up = SKAction.group([
            SKAction.scaleX(to: dir * 1.0, duration: 0.11),
            SKAction.scaleY(to: 1.0, duration: 0.11),
        ])
        up.timingMode = .easeOut
        node.run(SKAction.sequence([down, up]), withKey: "tapPulse")
    }

    // MARK: - Pre-Baked 16-Bit Particle & UI Pixel Textures (GPU Batched, ~0.1% CPU!)

    static func steamCloudTextures(dark: Bool) -> [SKTexture] {
        let suffix = dark ? "d" : "l"
        let bright: (UInt8, UInt8, UInt8) = dark ? (0xF0, 0xEA, 0xE0) : (0xFD, 0xF9, 0xF0)
        let mid: (UInt8, UInt8, UInt8) = dark ? (0xB9, 0xC0, 0xCE) : (0xDF, 0xD8, 0xC8)
        let shade: (UInt8, UInt8, UInt8) = dark ? (0x6F, 0x78, 0x90) : (0xAD, 0xA4, 0x94)

        func paint(_ ctx: CGContext, _ x: Int, _ y: Int, _ w: Int, _ h: Int, _ rgb: (UInt8, UInt8, UInt8), _ a: CGFloat = 1) {
            ctx.setFillColor(CGColor(red: CGFloat(rgb.0)/255, green: CGFloat(rgb.1)/255, blue: CGFloat(rgb.2)/255, alpha: a))
            ctx.fill(CGRect(x: x, y: y, width: w, height: h))
        }

        // Stage 0: compact puff emerging from chimney (6x5 px)
        let s0 = PixelArt.proceduralTexture(key: "sk-steam0-\(suffix)", width: 8, height: 6) { ctx, _, _ in
            paint(ctx, 2, 3, 4, 2, bright, 0.92)
            paint(ctx, 1, 1, 6, 2, mid, 0.88)
            paint(ctx, 2, 0, 4, 1, shade, 0.72)
        }
        // Stage 1: sculpted rounded 16-bit billow cloud (10x8 px)
        let s1 = PixelArt.proceduralTexture(key: "sk-steam1-\(suffix)", width: 12, height: 9) { ctx, _, _ in
            paint(ctx, 3, 6, 5, 2, bright, 0.90)
            paint(ctx, 1, 3, 9, 3, bright, 0.88)
            paint(ctx, 7, 3, 4, 3, mid, 0.82)
            paint(ctx, 2, 1, 8, 2, mid, 0.78)
            paint(ctx, 3, 0, 5, 1, shade, 0.65)
        }
        // Stage 2: breaking apart into drifting pixel wisps (12x8 px)
        let s2 = PixelArt.proceduralTexture(key: "sk-steam2-\(suffix)", width: 14, height: 9) { ctx, _, _ in
            paint(ctx, 1, 5, 4, 2, bright, 0.72)
            paint(ctx, 8, 6, 3, 2, bright, 0.62)
            paint(ctx, 4, 3, 4, 2, mid, 0.56)
            paint(ctx, 10, 2, 2, 2, mid, 0.46)
            paint(ctx, 1, 1, 2, 1, shade, 0.40)
        }
        return [s0, s1, s2]
    }

    static func inspectChevronTexture(dark: Bool) -> SKTexture {
        PixelArt.proceduralTexture(key: "sk-chevron-\(dark ? "d" : "l")", width: 7, height: 5) { ctx, _, _ in
            let ink = dark ? CGColor(red: 0.08, green: 0.07, blue: 0.06, alpha: 1) : CGColor(red: 0.165, green: 0.118, blue: 0.102, alpha: 1)
            let fill = dark ? CGColor(red: 0.816, green: 0.396, blue: 0.306, alpha: 1) : CGColor(red: 0.722, green: 0.259, blue: 0.173, alpha: 1)
            func dot(_ x: Int, _ y: Int, _ w: Int = 1, _ c: CGColor) {
                // CGContext origin is bottom-left (y=4 is top row!)
                ctx.setFillColor(c)
                ctx.fill(CGRect(x: x, y: 4 - y, width: w, height: 1))
            }
            dot(0, 0, 7, ink)
            dot(0, 1, 1, ink); dot(1, 1, 5, fill); dot(6, 1, 1, ink)
            dot(1, 2, 1, ink); dot(2, 2, 3, fill); dot(5, 2, 1, ink)
            dot(2, 3, 1, ink); dot(3, 3, 1, fill); dot(4, 3, 1, ink)
            dot(3, 4, 1, ink)
        }
    }

    static func dustPixelTexture(dark: Bool) -> SKTexture {
        PixelArt.proceduralTexture(key: "sk-dust-\(dark ? "d" : "l")", width: 4, height: 4) { ctx, _, _ in
            let c = dark
                ? CGColor(red: 0.86, green: 0.82, blue: 0.74, alpha: 0.85)
                : CGColor(red: 0.96, green: 0.93, blue: 0.84, alpha: 0.90)
            let s = dark
                ? CGColor(red: 0.55, green: 0.53, blue: 0.49, alpha: 0.75)
                : CGColor(red: 0.75, green: 0.69, blue: 0.60, alpha: 0.75)
            ctx.setFillColor(c); ctx.fill(CGRect(x: 1, y: 1, width: 2, height: 2))
            ctx.setFillColor(s); ctx.fill(CGRect(x: 0, y: 1, width: 1, height: 1))
            ctx.setFillColor(s); ctx.fill(CGRect(x: 3, y: 2, width: 1, height: 1))
        }
    }

    static func emoteTexture(_ emote: PixelEmote, dark: Bool) -> SKTexture {
        let suffix = dark ? "d" : "l"
        return PixelArt.proceduralTexture(key: "sk-emote-\(emote.rawValue)-\(suffix)", width: 11, height: 11) { ctx, _, _ in
            func dot(_ x: Int, _ topY: Int, _ w: Int = 1, _ h: Int = 1, _ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) {
                ctx.setFillColor(CGColor(red: r, green: g, blue: b, alpha: a))
                ctx.fill(CGRect(x: x, y: 11 - topY - h, width: w, height: h))
            }

            let ink: (CGFloat, CGFloat, CGFloat) = dark ? (0.09, 0.08, 0.07) : (0.16, 0.12, 0.10)
            let bg: (CGFloat, CGFloat, CGFloat) = dark ? (0.95, 0.92, 0.86) : (0.99, 0.97, 0.93)

            // Crisp rounded 11×9 speech plaque + tiny bottom tail pixel
            dot(1, 0, 9, 1, ink.0, ink.1, ink.2)
            dot(0, 1, 1, 7, ink.0, ink.1, ink.2)
            dot(10, 1, 1, 7, ink.0, ink.1, ink.2)
            dot(1, 8, 9, 1, ink.0, ink.1, ink.2)
            dot(1, 1, 9, 7, bg.0, bg.1, bg.2)
            dot(4, 9, 2, 1, ink.0, ink.1, ink.2)
            dot(4, 8, 1, 1, bg.0, bg.1, bg.2)

            switch emote {
            case .heart:
                dot(3, 2, 2, 1, 0.82, 0.28, 0.22)
                dot(6, 2, 2, 1, 0.82, 0.28, 0.22)
                dot(2, 3, 7, 2, 0.82, 0.28, 0.22)
                dot(3, 5, 5, 1, 0.82, 0.28, 0.22)
                dot(4, 6, 3, 1, 0.82, 0.28, 0.22)
                dot(5, 7, 1, 1, 0.82, 0.28, 0.22)
                dot(3, 3, 1, 1, 0.98, 0.72, 0.65)
            case .sparkle:
                dot(5, 2, 1, 5, 0.90, 0.62, 0.16)
                dot(3, 4, 5, 1, 0.90, 0.62, 0.16)
                dot(5, 4, 1, 1, 1.0, 0.95, 0.68)
                dot(2, 2, 1, 1, 0.92, 0.70, 0.28)
                dot(8, 6, 1, 1, 0.92, 0.70, 0.28)
            case .alert:
                dot(5, 2, 1, 3, 0.78, 0.24, 0.17)
                dot(5, 6, 1, 1, 0.78, 0.24, 0.17)
                dot(4, 2, 1, 2, 0.78, 0.24, 0.17, 0.35)
                dot(6, 2, 1, 2, 0.78, 0.24, 0.17, 0.35)
            case .sweat:
                dot(5, 2, 1, 1, 0.25, 0.56, 0.84)
                dot(4, 3, 3, 1, 0.25, 0.56, 0.84)
                dot(4, 4, 3, 2, 0.34, 0.66, 0.92)
                dot(5, 6, 1, 1, 0.25, 0.56, 0.84)
                dot(4, 4, 1, 1, 0.82, 0.95, 1.0)
            case .note:
                dot(4, 2, 4, 1, 0.20, 0.45, 0.62)
                dot(4, 3, 1, 3, 0.20, 0.45, 0.62)
                dot(7, 3, 1, 3, 0.20, 0.45, 0.62)
                dot(3, 5, 2, 2, 0.20, 0.45, 0.62)
                dot(6, 5, 2, 2, 0.20, 0.45, 0.62)
            }
        }
    }

    /// Spawns a crisp floating 16-bit emote bubble above a character (throttled so emotes never stack/spam).
    func spawnEmote(_ emote: PixelEmote, at point: CGPoint, dark: Bool, throttle: TimeInterval = 0.55, zPosition z: CGFloat = 35) {
        let now = CACurrentMediaTime()
        guard now - lastEmoteTime >= throttle else { return }
        lastEmoteTime = now

        let tex = Self.emoteTexture(emote, dark: dark)
        let node = SKSpriteNode(texture: tex, size: CGSize(width: 22, height: 22))
        node.position = CGPoint(x: point.x.rounded(), y: point.y.rounded())
        node.zPosition = z
        node.alpha = 0
        node.setScale(0.72)
        addChild(node)

        let popIn = SKAction.group([
            SKAction.fadeIn(withDuration: 0.12),
            SKAction.scale(to: 1.0, duration: 0.14),
            SKAction.moveBy(x: 0, y: 6, duration: 0.20),
        ])
        popIn.timingMode = .easeOut
        let floatHold = SKAction.wait(forDuration: 0.45)
        let fadeUp = SKAction.group([
            SKAction.moveBy(x: 0, y: 8, duration: 0.28),
            SKAction.fadeOut(withDuration: 0.28),
        ])
        node.run(SKAction.sequence([popIn, floatHold, fadeUp, SKAction.removeFromParent()]))
    }

    /// Spawns one sculpted 16-bit steam puff rising organically from `origin` (GPU-only `SKAction`).
    func spawnSteamPuff(at origin: CGPoint, intensity: Double, dark: Bool, zPosition z: CGFloat = 22) {
        let frames = Self.steamCloudTextures(dark: dark)
        let clamped = min(max(intensity, 0), 1)
        let puff = SKSpriteNode(texture: frames[0], size: CGSize(width: 14, height: 10))
        puff.position = CGPoint(x: origin.x.rounded(), y: origin.y.rounded())
        puff.zPosition = z
        puff.alpha = 0.0
        addChild(puff)

        let dur = 1.15 - clamped * 0.35
        let rise = 28.0 + clamped * 18.0
        let driftX = CGFloat(Double.random(in: 5.0...11.0))

        let appear = SKAction.fadeAlpha(to: dark ? 0.82 : 0.88, duration: dur * 0.15)
        let swell = SKAction.sequence([
            SKAction.wait(forDuration: dur * 0.18),
            SKAction.run { puff.texture = frames[1]; puff.size = CGSize(width: 20, height: 15) },
            SKAction.wait(forDuration: dur * 0.42),
            SKAction.run { puff.texture = frames[2]; puff.size = CGSize(width: 24, height: 15) },
        ])
        let move = SKAction.moveBy(x: driftX, y: rise, duration: dur)
        move.timingMode = .easeOut
        let fadeOut = SKAction.sequence([
            SKAction.wait(forDuration: dur * 0.55),
            SKAction.fadeOut(withDuration: dur * 0.45),
        ])
        puff.run(SKAction.sequence([
            SKAction.group([appear, swell, move, fadeOut]),
            SKAction.removeFromParent(),
        ]))
    }

    /// Spawns a crisp burst of 4 tiny 16-bit dust puffs (used when Roly rolls, luggage lands, or trash sweeps).
    func spawnDustBurst(at origin: CGPoint, dark: Bool, count: Int = 4, zPosition z: CGFloat = 25) {
        let tex = Self.dustPixelTexture(dark: dark)
        for i in 0..<count {
            let dot = SKSpriteNode(texture: tex, size: CGSize(width: 8, height: 8))
            dot.position = CGPoint(x: (origin.x + CGFloat.random(in: -8...8)).rounded(), y: (origin.y + CGFloat.random(in: 0...4)).rounded())
            dot.zPosition = z
            dot.alpha = 0.9
            addChild(dot)
            let dx = CGFloat(i.isMultiple(of: 2) ? -1 : 1) * CGFloat.random(in: 8...18)
            let dy = CGFloat.random(in: 6...16)
            let move = SKAction.moveBy(x: dx, y: dy, duration: 0.36)
            move.timingMode = .easeOut
            dot.run(SKAction.sequence([
                SKAction.group([move, SKAction.fadeOut(withDuration: 0.36)]),
                SKAction.removeFromParent(),
            ]))
        }
    }

    /// Builds a reusable crisp pixel inspect chevron node (`▼`) hovering smoothly above an active prop.
    func makeInspectChevron(dark: Bool) -> SKSpriteNode {
        let tex = Self.inspectChevronTexture(dark: dark)
        let node = SKSpriteNode(texture: tex, size: CGSize(width: 14, height: 10))
        node.zPosition = 40
        node.isHidden = true
        let bob = SKAction.repeatForever(SKAction.sequence([
            SKAction.moveBy(x: 0, y: 3, duration: 0.35),
            SKAction.moveBy(x: 0, y: -3, duration: 0.35),
        ]))
        node.run(bob)
        return node
    }

    /// Populates gentle atmospheric pixel dust motes (Light sunbeams) or twinkling pixel stars (Dark night windows).
    func buildAtmosphere(in rect: CGRect, dark: Bool, parent: SKNode) {
        parent.removeAllChildren()
        guard rect.width > 40, rect.height > 40 else { return }

        if dark {
            // Subtle warm twinkling 2x2 pixel firefly/lamp motes
            let starTex = PixelArt.proceduralTexture(key: "sk-star-d", width: 2, height: 2) { ctx, _, _ in
                ctx.setFillColor(CGColor(red: 0.98, green: 0.89, blue: 0.62, alpha: 1))
                ctx.fill(CGRect(x: 0, y: 0, width: 2, height: 2))
            }
            for i in 0..<6 {
                let star = SKSpriteNode(texture: starTex, size: CGSize(width: 2, height: 2))
                let fx = CGFloat((i * 37 + 19) % 100) / 100.0
                let fy = CGFloat((i * 53 + 29) % 70 + 22) / 100.0
                star.position = CGPoint(x: (rect.minX + rect.width * fx).rounded(), y: (rect.minY + rect.height * fy).rounded())
                star.alpha = 0.25
                star.zPosition = 3
                parent.addChild(star)
                let period = 1.6 + Double(i % 3) * 0.7
                star.run(SKAction.repeatForever(SKAction.sequence([
                    SKAction.wait(forDuration: Double(i) * 0.35),
                    SKAction.fadeAlpha(to: 0.75, duration: period * 0.4),
                    SKAction.fadeAlpha(to: 0.18, duration: period * 0.6),
                ])))
            }
        } else {
            // Gentle sunlit golden pixel dust motes drifting lazily downward through window sunbeams
            let moteTex = PixelArt.proceduralTexture(key: "sk-mote-l", width: 2, height: 2) { ctx, _, _ in
                ctx.setFillColor(CGColor(red: 1.0, green: 0.96, blue: 0.78, alpha: 1))
                ctx.fill(CGRect(x: 0, y: 0, width: 2, height: 2))
            }
            for i in 0..<7 {
                let mote = SKSpriteNode(texture: moteTex, size: CGSize(width: 2, height: 2))
                let startX = (rect.minX + rect.width * CGFloat((i * 29 + 14) % 86 + 7) / 100.0).rounded()
                let startY = (rect.minY + rect.height * CGFloat((i * 41 + 35) % 55 + 38) / 100.0).rounded()
                mote.position = CGPoint(x: startX, y: startY)
                mote.alpha = 0.0
                mote.zPosition = 3
                parent.addChild(mote)
                let dur = 4.2 + Double(i % 4) * 1.1
                let drift = SKAction.repeatForever(SKAction.sequence([
                    SKAction.wait(forDuration: Double(i) * 0.4),
                    SKAction.group([
                        SKAction.sequence([
                            SKAction.fadeAlpha(to: 0.78, duration: dur * 0.25),
                            SKAction.wait(forDuration: dur * 0.45),
                            SKAction.fadeAlpha(to: 0.0, duration: dur * 0.30),
                        ]),
                        SKAction.moveBy(x: 10, y: -18, duration: dur),
                    ]),
                    SKAction.move(to: CGPoint(x: startX, y: startY), duration: 0),
                ]))
                mote.run(drift)
            }
        }
    }
}

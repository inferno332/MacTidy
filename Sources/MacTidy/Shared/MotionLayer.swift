// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import QuartzCore
import SwiftUI

/// A picture that moves on its own. It is drawn once, then Core Animation
/// moves it in the window server, so the app does no work per frame.
struct Mover {
    enum Path: Equatable {
        /// Round an ellipse, facing the way it goes.
        case swim(center: CGPoint, rx: Double, ry: Double)
        /// Left to right across the band, then again.
        case drift(y: Double, from: Double, to: Double)
        /// Up by `height`, fading out.
        case rise(from: CGPoint, height: Double)
        /// Down from `top` to `bottom`, swaying and turning.
        case fall(x: Double, top: Double, bottom: Double, sway: Double, spin: Double)
    }

    let id: String
    /// Names the picture: the same name reuses the drawn image.
    let art: String
    let size: CGSize
    let path: Path
    /// Seconds for one round.
    let period: Double
    /// Where in the round it starts, from 0 to 1.
    var phase = 0.0
    /// How fast it moves: 1 is normal, 0 holds it still. Changes without a jump.
    var rate = 1.0
    /// Draws the picture with its center at the origin, facing right.
    let draw: (GraphicsContext) -> Void
}

/// Shows movers over whatever is behind them. It takes no clicks.
struct MotionLayer: NSViewRepresentable {
    let movers: [Mover]
    @Environment(\.displayScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.controlActiveState) private var activeState

    func makeNSView(context: Context) -> MotionView { MotionView() }

    func updateNSView(_ view: MotionView, context: Context) {
        // Still while the window is in the back or motion is reduced.
        let isStill = reduceMotion || activeState == .inactive
        view.update(movers, scale: scale, isStill: isStill)
    }
}

final class MotionView: NSView {
    private struct Shown { let path: Mover.Path, period: Double, art: String }
    private var layers: [String: CALayer] = [:]
    private var shown: [String: Shown] = [:]
    private var images: [String: CGImage] = [:]

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.isGeometryFlipped = true
    }

    required init?(coder: NSCoder) { nil }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    @MainActor func update(_ movers: [Mover], scale: CGFloat, isStill: Bool) {
        guard let root = layer else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let ids = Set(movers.map(\.id))
        for (id, gone) in layers where !ids.contains(id) {
            gone.removeFromSuperlayer()
            layers[id] = nil
            shown[id] = nil
        }
        for mover in movers {
            let sprite = layers[mover.id] ?? {
                let new = CALayer()
                root.addSublayer(new)
                layers[mover.id] = new
                return new
            }()
            if shown[mover.id]?.art != mover.art {
                sprite.contents = image(for: mover, scale: scale)
                sprite.contentsScale = scale
                sprite.bounds = CGRect(origin: .zero, size: mover.size)
            }
            let now = Shown(path: mover.path, period: mover.period, art: mover.art)
            if shown[mover.id].map({ $0.path != now.path || $0.period != now.period }) ?? true {
                sprite.removeAllAnimations()
                sprite.add(Self.animation(for: mover), forKey: "move")
            }
            shown[mover.id] = now
            Self.setRate(isStill ? 0 : mover.rate, of: sprite)
        }
        CATransaction.commit()
    }

    /// Changes speed while keeping the layer where it is in its round.
    private static func setRate(_ rate: Double, of layer: CALayer) {
        guard Float(rate) != layer.speed else { return }
        let now = CACurrentMediaTime()
        let local = layer.convertTime(now, from: nil)
        layer.beginTime = now
        layer.timeOffset = local
        layer.speed = Float(rate)
    }

    @MainActor private func image(for mover: Mover, scale: CGFloat) -> CGImage? {
        let key = "\(mover.art)@\(scale)"
        if let image = images[key] { return image }
        let renderer = ImageRenderer(content: Canvas { context, size in
            var context = context
            context.translateBy(x: size.width / 2, y: size.height / 2)
            mover.draw(context)
        }.frame(width: mover.size.width, height: mover.size.height))
        renderer.scale = scale
        let image = renderer.cgImage
        images[key] = image
        return image
    }

    private static func animation(for mover: Mover) -> CAAnimation {
        let animation: CAAnimation
        switch mover.path {
        case let .swim(center, rx, ry):
            let move = CAKeyframeAnimation(keyPath: "position")
            move.path = CGPath(ellipseIn: CGRect(x: center.x - rx, y: center.y - ry, width: 2 * rx, height: 2 * ry), transform: nil)
            move.calculationMode = .paced
            move.rotationMode = .rotateAuto
            animation = move
        case let .drift(y, from, to):
            let move = CABasicAnimation(keyPath: "position")
            move.fromValue = CGPoint(x: from, y: y)
            move.toValue = CGPoint(x: to, y: y)
            animation = move
        case let .rise(from, height):
            let move = CABasicAnimation(keyPath: "position")
            move.fromValue = from
            move.toValue = CGPoint(x: from.x + 4, y: from.y - height)
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = 0.9
            fade.toValue = 0
            let group = CAAnimationGroup()
            group.animations = [move, fade]
            animation = group
        case let .fall(x, top, bottom, sway, spin):
            let move = CAKeyframeAnimation(keyPath: "position")
            move.values = (0...6).map { step in
                let t = Double(step) / 6
                return CGPoint(x: x + t * sway * 1.5 + sin(t * .pi * 3) * sway, y: top + t * (bottom - top))
            }
            move.calculationMode = .cubic
            let turn = CABasicAnimation(keyPath: "transform.rotation.z")
            turn.fromValue = 0
            turn.toValue = spin
            let group = CAAnimationGroup()
            group.animations = [move, turn]
            animation = group
        }
        (animation as? CAAnimationGroup)?.animations?.forEach { $0.duration = mover.period }
        animation.duration = mover.period
        animation.repeatCount = .infinity
        animation.timeOffset = mover.phase * mover.period
        animation.isRemovedOnCompletion = false
        return animation
    }
}

import QuartzCore
import SwiftUI

/// The star on its own, at any size, for inside the app. It shows what Friday is doing, like the bar.
public struct LivingStar: View {
    struct Look: Equatable {
        var state: BarState, light: Light, voice: Double, burst: Int, isCalm: Bool
    }
    let state: BarState, light: Light, voice: Double, size: Double, burst: Int
    @Environment(\.accessibilityReduceMotion) private var calm

    /// `burst`: one more, and it flares up once.
    public init(_ state: BarState = .listening(""), light: Light = .ice, voice: Double = 0, size: Double = 120, burst: Int = 0) {
        (self.state, self.light, self.voice, self.size, self.burst) = (state, light, voice, size, burst)
    }

    public var body: some View {
        StarView(look: Look(state: state, light: state.light(light), voice: voice, burst: burst, isCalm: calm)).frame(width: size, height: size).accessibilityHidden(true).allowsHitTesting(false)
    }
}

extension BarState {
    /// A question, an end and a stop have their own colour.
    public func light(_ usual: Light) -> Light {
        switch self {
        case .asking, .needing(_, false): .amber
        case .done: .mint
        case .stopped: .coral
        default: usual
        }
    }
}

private struct StarView { let look: LivingStar.Look }
#if os(macOS)
extension StarView: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { LayerView<StarLayers>() }
    func updateNSView(_ view: NSView, context: Context) { (view as? LayerView<StarLayers>)?.look = look }
}
#else
extension StarView: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView { LayerView<StarLayers>() }
    func updateUIView(_ view: UIView, context: Context) { (view as? LayerView<StarLayers>)?.look = look }
}
#endif

/// The same star as in the bar, but moved by the Mac's graphics, so that a big one costs nothing.
@MainActor
final class StarLayers: Moving {
    let root = CALayer()
    private let halo = CAGradientLayer(), rays = CALayer(), swell = CALayer(), core = CAShapeLayer(), dust = CAEmitterLayer()
    private var last: LivingStar.Look?
    private var size = CGSize.zero

    init() {
        halo.type = .radial
        (halo.startPoint, halo.endPoint) = (CGPoint(x: 0.5, y: 0.5), CGPoint(x: 1, y: 1))
        for _ in StarLight.rays {
            let ray = CAGradientLayer()
            (ray.startPoint, ray.endPoint, ray.anchorPoint) = (CGPoint(x: 0, y: 0.5), CGPoint(x: 1, y: 0.5), CGPoint(x: 0, y: 0.5))
            ray.locations = [0, 0.35, 1]
            rays.addSublayer(ray)
        }
        core.fillColor = CGColor(gray: 1, alpha: 1)
        (core.shadowColor, core.shadowOffset, core.shadowOpacity) = (CGColor(gray: 1, alpha: 1), .zero, 0.8)
        (dust.emitterShape, dust.renderMode) = (.circle, .additive)
        for layer in [halo, dust, rays, core] { swell.addSublayer(layer) }
        root.addSublayer(swell)
    }

    func show(_ look: LivingStar.Look, in size: CGSize) {
        guard size.width > 1, look != last || size != self.size else { return }
        let before = last, isNew = self.size != size
        (last, self.size) = (look, size)
        // The measures of the star in the bar, which is 46 points wide with its light.
        let unit = size.width / 46, middle = CGPoint(x: size.width / 2, y: size.height / 2)
        let energy = switch look.state {
        case .listening, .needing(_, true): 0.32 + 0.68 * min(1, max(0, look.voice)).squareRoot()
        case .thinking: 0.5
        default: 0.42
        }
        CATransaction.begin()
        // Following a voice must be quick; a new state may take its time.
        CATransaction.setAnimationDuration(before == nil || isNew ? 0 : look.voice != before?.voice ? 0.12 : 0.35)
        CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeOut))
        root.frame = CGRect(origin: .zero, size: size)
        swell.frame = root.bounds
        for layer in [halo, rays, core] { layer.position = middle }
        dust.frame = root.bounds
        dust.emitterPosition = middle

        halo.bounds = CGRect(x: 0, y: 0, width: 36 * unit, height: 36 * unit)
        halo.colors = [look.light.cg(0.6), look.light.cg(0.2), look.light.cg(0)]
        halo.locations = [0, 0.4, 1]
        halo.transform = CATransform3DMakeScale(0.5 + 0.5 * energy, 0.5 + 0.5 * energy, 1)
        let reach = (3 + 13 * energy) / 16
        rays.transform = CATransform3DMakeScale(reach, reach, 1)
        core.transform = CATransform3DMakeScale((7 + 4 * energy) / 11, (7 + 4 * energy) / 11, 1)
        for (ray, one) in zip(StarLight.rays, rays.sublayers ?? []) {
            guard let layer = one as? CAGradientLayer else { continue }
            layer.colors = [CGColor(gray: 1, alpha: 1), look.light.whiter(0.45).cg(0.85), look.light.whiter(0.2).cg(0)]
            guard isNew else { continue }
            layer.bounds = CGRect(x: 0, y: 0, width: 21 * ray.size * unit, height: 1.15 * unit)
            layer.position = .zero
            layer.transform = CATransform3DMakeRotation(ray.angle, 0, 0, 1)
        }
        if isNew {
            core.path = Star.path(center: .zero, width: 11 * unit, height: 11 * unit).cgPath
            core.shadowRadius = 1.4 * unit
        }
        dust.birthRate = look.isCalm ? 0 : Float(0.6 + energy)
        CATransaction.commit()

        if isNew || before?.light != look.light { makeDust(look.light, unit) }
        twinkle(!look.isCalm)
        guard !look.isCalm else { return }
        if before?.state.kind != look.state.kind { think(look.state.kind == 2) }
        if let before, before.burst != look.burst || (look.state.kind == 5 && before.state.kind != 5) { flare() }
    }

    /// Each ray gets longer and shorter in its own time.
    private func twinkle(_ on: Bool) {
        for (ray, layer) in zip(StarLight.rays, rays.sublayers ?? []) {
            guard on else { layer.removeAllAnimations(); continue }
            guard layer.animation(forKey: "twinkle") == nil else { continue }
            let move = CAKeyframeAnimation(keyPath: "transform.scale.x")
            move.values = (0...12).map { 0.45 + 0.55 * abs(sin(Double($0) / 12 * .pi + ray.phase)) }
            move.duration = .pi / (3.4 * ray.size)
            (move.repeatCount, move.isRemovedOnCompletion) = (.infinity, false)
            layer.add(move, forKey: "twinkle")
        }
    }

    /// It looks around in quarter turns while it thinks; a star is the same after each.
    private func think(_ on: Bool) {
        guard on else { return core.removeAnimation(forKey: "think") }
        let turn = CASpringAnimation(perceptualDuration: 0.5, bounce: 0.2), both = CAAnimationGroup()
        turn.keyPath = "transform.rotation.z"
        (turn.fromValue, turn.toValue) = (0, Double.pi / 2)
        (turn.fillMode, both.animations, both.duration) = (.forwards, [turn], 0.75)
        (both.repeatCount, both.isRemovedOnCompletion) = (.infinity, false)
        core.add(both, forKey: "think")
    }

    private func flare() {
        let ease = CAMediaTimingFunction(controlPoints: 0.15, 0.7, 0.3, 1)
        func swing(_ layer: CALayer, _ most: Double, _ seconds: Double) {
            let move = CAKeyframeAnimation(keyPath: "transform.scale")
            // It gathers itself a little before it goes off.
            (move.values, move.keyTimes, move.duration) = ([1, 0.9, most, 1], [0, 0.07, 0.2, 1], seconds)
            move.timingFunctions = [CAMediaTimingFunction(name: .easeOut), CAMediaTimingFunction(name: .easeIn), ease]
            layer.add(move, forKey: "flare")
        }
        swing(swell, 1.32, 1.5)
    }

    private func makeDust(_ light: Light, _ unit: Double) {
        let one = CAEmitterCell()
        (one.contents, one.color, one.birthRate) = (Drawn.dot, light.whiter(0.2).cg(0.8), 14)
        (one.velocity, one.velocityRange, one.emissionRange) = (6 * unit, 4 * unit, .pi * 2)
        (one.lifetime, one.lifetimeRange) = (2.4, 0.8)
        (one.scale, one.scaleRange) = (0.012 * unit + 0.012, 0.006 * unit)
        one.alphaSpeed = -0.33
        dust.emitterSize = CGSize(width: 3 * unit, height: 3 * unit)
        dust.emitterCells = [one]
    }
}

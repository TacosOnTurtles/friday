import QuartzCore
import SwiftUI

/// What fills the window behind everything: light from the star, sparks that fly off it and drift through
/// the whole room, and snow. The Mac's graphics do the moving, so the app itself has almost nothing to do.
@MainActor
final class SkyLayers: Moving {
    let root = CALayer()
    private let bloom = CAGradientLayer(), inner = CAGradientLayer(), flares = CALayer(), ring = CAGradientLayer()
    private let sparks = CAEmitterLayer(), blast = CAEmitterLayer()
    private var snow: [CAEmitterLayer] = []
    private var last: Sky?
    private var size = CGSize.zero

    init() {
        for layer in [bloom, inner, ring] {
            layer.type = .radial
            (layer.startPoint, layer.endPoint) = (CGPoint(x: 0.5, y: 0.5), CGPoint(x: 1, y: 1))
        }
        ring.opacity = 0
        // Two long, thin rays of light, as a camera sees a bright star.
        for turn in [0.0, 0.5] {
            let ray = CAGradientLayer()
            ray.type = .radial
            (ray.startPoint, ray.endPoint) = (CGPoint(x: 0.5, y: 0.5), CGPoint(x: 1, y: 1))
            ray.bounds = CGRect(x: 0, y: 0, width: 1, height: 1)
            ray.transform = CATransform3DMakeRotation(turn * .pi, 0, 0, 1)
            flares.addSublayer(ray)
        }
        for layer in [sparks, blast] { (layer.emitterShape, layer.emitterMode) = (.circle, .outline) }
        for layer in [bloom, inner, flares, ring, sparks, blast] { root.addSublayer(layer) }
        root.masksToBounds = true
    }

    func show(_ sky: Sky, in size: CGSize) {
        guard size.width > 1, sky != last || size != self.size else { return }
        let before = last, wasEmpty = self.size == .zero
        (last, self.size) = (sky, size)
        CATransaction.begin()
        // The star glides to its new place; everything else is just there.
        CATransaction.setAnimationDuration(wasEmpty || sky.isCalm ? 0 : 0.42)
        CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(controlPoints: 0.2, 0.8, 0.2, 1))
        root.frame = CGRect(origin: .zero, size: size)

        let light = sky.light, r = sky.starSize, hasStar = sky.center != nil
        let shown: Float = hasStar ? 1 : 0
        if let at = sky.center {
            for layer in [bloom, inner, flares, ring] { layer.position = at }
            (sparks.emitterPosition, blast.emitterPosition) = (at, at)
        }
        let strong = sky.isNight ? 1.0 : 0.75, deep = light.deeper(sky.isNight ? 0.22 : 0)
        bloom.bounds = CGRect(x: 0, y: 0, width: r * 4.2, height: r * 4.2)
        // Falls off like real light, so that no edge can be seen.
        fill(bloom, (0...10).map { place in
            let far = Double(place) / 10
            return (deep.cg(0.42 * strong * (exp(-far * far * 7) - 0.0009 * far)), far)
        })
        inner.bounds = CGRect(x: 0, y: 0, width: r * 1.15, height: r * 1.15)
        fill(inner, [(light.whiter(0.5).cg(sky.isNight ? 0.5 : 0), 0), (light.cg(0.24 * strong), 0.35), (light.cg(0), 1)])
        ring.bounds = CGRect(x: 0, y: 0, width: r, height: r)
        fill(ring, [(light.cg(0), 0), (light.cg(0), 0.6), (light.cg(0.4), 0.88), (light.cg(0), 1)])
        for (place, ray) in (flares.sublayers ?? []).enumerated() {
            guard let ray = ray as? CAGradientLayer else { continue }
            ray.bounds = CGRect(x: 0, y: 0, width: r * (place == 0 ? 2.1 : 1.05), height: 4)
            fill(ray, [(light.whiter(0.6).cg(sky.isNight ? 0.75 : 0), 0), (light.cg(sky.isNight ? 0.24 : 0), 0.35), (light.cg(0), 1)])
        }
        bloom.opacity = shown; inner.opacity = shown; flares.opacity = shown

        if before?.light != light || before?.isNight != sky.isNight || wasEmpty { makeSparks(sky) }
        for layer in [sparks, blast] { layer.emitterSize = CGSize(width: r * 0.1, height: r * 0.1) }
        // More of them while it hears you or works.
        sparks.birthRate = hasStar && sky.flies && !sky.isCalm ? Float((0.8 + 1.6 * sky.energy) * sky.share) : 0
        CATransaction.commit()

        if before?.snows != sky.snows || before?.isNight != sky.isNight || before?.light != light || before?.isCalm != sky.isCalm || wasEmpty { makeSnow(sky) }
        for layer in snow {
            layer.frame = CGRect(origin: .zero, size: size)
            layer.emitterPosition = CGPoint(x: size.width / 2, y: -12)
            layer.emitterSize = CGSize(width: size.width + 120, height: 1)
        }
        breathe(!sky.isCalm && hasStar)
        if let before, before.burst != sky.burst, hasStar, !sky.isCalm { burst(sky) }
    }

    private func fill(_ layer: CAGradientLayer, _ stops: [(CGColor, Double)]) {
        layer.colors = stops.map(\.0)
        layer.locations = stops.map { NSNumber(value: $0.1) }
    }

    /// Slow and uneven, like something alive.
    private func breathe(_ on: Bool) {
        guard on else { return [bloom, inner, flares].forEach { $0.removeAllAnimations() } }
        guard bloom.animation(forKey: "breath") == nil else { return }
        func swing(_ layer: CALayer, _ path: String, _ values: [Double], _ seconds: Double, _ key: String) {
            let move = CAKeyframeAnimation(keyPath: path)
            move.values = values
            move.duration = seconds
            move.calculationMode = .cubic
            move.repeatCount = .infinity
            move.isRemovedOnCompletion = false
            layer.add(move, forKey: key)
        }
        swing(bloom, "transform.scale", [1, 1.12, 1.03, 1.16, 1], 9.1, "breath")
        swing(inner, "transform.scale", [1, 1.1, 0.97, 1.06, 1], 5.3, "breath")
        swing(flares, "transform.scale", [0.9, 1.08, 0.94, 1.14, 0.9], 7.3, "breath")
        swing(flares, "transform.rotation.z", [-0.012, 0.012, -0.012], 23, "turn")
    }

    /// A wave of light, and a cloud of sparks that is blown through the room.
    private func burst(_ sky: Sky) {
        let ease = CAMediaTimingFunction(controlPoints: 0.12, 0.75, 0.25, 1)
        let grow = CABasicAnimation(keyPath: "transform.scale"), fade = CAKeyframeAnimation(keyPath: "opacity"), both = CAAnimationGroup()
        (grow.fromValue, grow.toValue) = (0.25, 5.5)
        (fade.values, fade.keyTimes) = ([0, 0.8, 0.22, 0], [0, 0.1, 0.5, 1])
        both.animations = [grow, fade]
        both.duration = 2
        both.timingFunction = ease
        ring.add(both, forKey: "burst")

        let flash = CAKeyframeAnimation(keyPath: "transform.scale")
        (flash.values, flash.keyTimes, flash.duration) = ([1, 1.45, 1], [0, 0.12, 1], 1.5)
        flash.isAdditive = false
        flash.timingFunctions = [CAMediaTimingFunction(name: .easeOut), ease]
        inner.add(flash, forKey: "flash")

        guard sky.flies else { return }
        let blow = CAKeyframeAnimation(keyPath: "birthRate")
        (blow.values, blow.keyTimes, blow.duration) = ([1 * sky.share, 1 * sky.share, 0], [0, 0.99, 1], 0.22)
        blow.calculationMode = .discrete
        blast.birthRate = 0
        blast.add(blow, forKey: "blow")
    }

    private func makeSparks(_ sky: Sky) {
        let light = sky.light, dot = Drawn.dot, star = Drawn.star
        func cell(_ picture: CGImage?, _ color: CGColor, rate: Float, speed: Double, vary: Double, life: Float, size: Double, sizes: Double) -> CAEmitterCell {
            let one = CAEmitterCell()
            (one.contents, one.color, one.birthRate) = (picture, color, rate)
            (one.velocity, one.velocityRange, one.emissionRange) = (speed, vary, .pi * 2)
            (one.lifetime, one.lifetimeRange) = (life, life * 0.35)
            (one.scale, one.scaleRange, one.scaleSpeed) = (size, sizes, -size * 0.45 / Double(life))
            // It has faded when its time is over.
            one.alphaSpeed = -Float(color.alpha) / (life * 1.05)
            return one
        }
        let bright = sky.isNight ? light.whiter(0.55) : light.deeper(0.35), soft = sky.isNight ? light.whiter(0.15) : light.deeper(0.2)
        let glint = cell(star, bright.cg(0.95), rate: 1.6, speed: 34, vary: 22, life: 10, size: 0.15, sizes: 0.09)
        (glint.spin, glint.spinRange) = (0.2, 0.9)
        sparks.emitterCells = [
            cell(dot, soft.cg(0.75), rate: 16, speed: 30, vary: 24, life: 13, size: 0.06, sizes: 0.04),
            cell(dot, bright.cg(0.95), rate: 7, speed: 58, vary: 34, life: 8, size: 0.075, sizes: 0.045),
            glint,
        ]
        let shard = cell(star, bright.cg(1), rate: 60, speed: 130, vary: 100, life: 4.5, size: 0.17, sizes: 0.12)
        (shard.spin, shard.spinRange) = (0.4, 2)
        blast.emitterCells = [
            cell(dot, bright.cg(1), rate: 420, speed: 150, vary: 130, life: 4.5, size: 0.075, sizes: 0.05),
            cell(dot, soft.cg(0.5), rate: 90, speed: 70, vary: 50, life: 6, size: 0.2, sizes: 0.12),
            shard,
        ]
        blast.birthRate = 0
        for layer in [sparks, blast] { layer.renderMode = sky.isNight ? .additive : .oldestFirst }
    }

    /// Three depths: far is small and slow, near is big, soft and quick.
    private func makeSnow(_ sky: Sky) {
        snow.forEach { $0.removeFromSuperlayer() }
        snow = []
        guard sky.snows, !sky.isCalm else { return }
        let color = sky.isNight ? sky.light.whiter(0.85) : sky.light.deeper(0.25)
        let depths: [(picture: CGImage?, rate: Double, speed: Double, size: Double, alpha: Double, sway: Double, seconds: Double)] = [
            (Drawn.dot, 16, 24, 0.055, 0.5, 7, 9), (Drawn.dot, 7, 38, 0.1, 0.62, 13, 7.4), (Drawn.flake, 1.3, 46, 0.3, 0.6, 20, 8.3), (Drawn.dot, 1, 66, 0.34, 0.16, 30, 6.1),
        ]
        for one in depths {
            let layer = CAEmitterLayer(), cell = CAEmitterCell()
            (cell.contents, cell.color) = (one.picture, color.cg(one.alpha * (sky.isNight ? 1 : 0.9)))
            cell.birthRate = Float(one.rate * sky.share)
            (cell.velocity, cell.velocityRange) = (one.speed, one.speed * 0.3)
            (cell.emissionLongitude, cell.emissionRange) = (.pi / 2, 0.25)
            (cell.lifetime, cell.lifetimeRange) = (Float(900 / one.speed), 2)
            (cell.scale, cell.scaleRange) = (one.size, one.size * 0.5)
            (cell.spin, cell.spinRange) = (0, 0.8)
            // Fainter towards the ground, where the words and the buttons are.
            cell.alphaSpeed = -Float(one.alpha * one.speed / 1000)
            (layer.emitterShape, layer.emitterMode, layer.emitterCells) = (.line, .surface, [cell])
            // As if it had been snowing for a while.
            layer.beginTime = root.convertTime(CACurrentMediaTime(), from: nil) - 24
            // The wind.
            let wind = CAKeyframeAnimation(keyPath: "transform.translation.x")
            (wind.values, wind.duration, wind.calculationMode) = ([0, one.sway, -one.sway * 0.6, one.sway * 0.4, 0], one.seconds * 1.7, .cubic)
            (wind.repeatCount, wind.isRemovedOnCompletion) = (.infinity, false)
            layer.add(wind, forKey: "wind")
            root.addSublayer(layer)
            snow.append(layer)
        }
    }
}

/// The small pictures that fly around.
enum Drawn {
    static let side = 64
    private static func draw(_ work: (CGContext) -> Void) -> CGImage? {
        guard let page = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        page.translateBy(x: 32, y: 32)
        work(page)
        return page.makeImage()
    }
    private static func glow(_ page: CGContext, _ stops: [(Double, Double)]) {
        let colors = stops.map { CGColor(red: 1, green: 1, blue: 1, alpha: $0.0) } as CFArray
        guard let shade = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: stops.map { CGFloat($0.1) }) else { return }
        page.drawRadialGradient(shade, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 32, options: [])
    }
    static let dot = draw { glow($0, [(1, 0), (0.95, 0.3), (0.3, 0.55), (0, 1)]) }
    static let star = draw { page in
        glow(page, [(0.5, 0), (0.12, 0.45), (0, 1)])
        page.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        page.addPath(Star.path(center: .zero, width: 60, height: 60).cgPath)
        page.fillPath()
    }
    static let flake = draw { page in
        page.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        page.setLineCap(.round)
        page.setLineWidth(3.4)
        for _ in 0..<6 {
            page.rotate(by: .pi / 3)
            page.move(to: .zero)
            page.addLine(to: CGPoint(x: 0, y: 28))
            for side in [-1.0, 1] {
                page.move(to: CGPoint(x: 0, y: 14))
                page.addLine(to: CGPoint(x: side * 8, y: 22))
            }
            page.strokePath()
        }
    }
}

extension Light {
    func cg(_ alpha: Double) -> CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: alpha) }
    /// Darker and stronger in colour.
    func deeper(_ part: Double) -> Light {
        let top = max(r, g, b, 0.001)
        func one(_ value: Double) -> Double { value * pow(value / top, part * 2.4) * (1 - part * 0.35) }
        return Light(r: one(r), g: one(g), b: one(b))
    }
    func whiter(_ part: Double) -> Light { Light(r: r + (1 - r) * part, g: g + (1 - g) * part, b: b + (1 - b) * part) }
}

/// For pictures and measuring: a window outside the screen counts as seen.
@MainActor public enum Watched { public static var always = false }

public struct Sky: Equatable {
    /// Where the star is, from the top left. `nil`: there is none on this page.
    public var center: CGPoint?
    public var starSize: Double
    public var light: Light
    public var isNight: Bool
    /// 0 to 1: how much is going on.
    public var energy = 0.0
    /// One more is one burst.
    public var burst = 0
    public var flies = true
    public var snows = false
    /// The Mac's Reduce Motion: only the glow is left.
    public var isCalm = false
    /// Less of everything while the Mac saves power.
    public var share = ProcessInfo.processInfo.isLowPowerModeEnabled ? 0.5 : 1

    public init(center: CGPoint?, starSize: Double, light: Light, isNight: Bool) { (self.center, self.starSize, self.light, self.isNight) = (center, starSize, light, isNight) }

    /// Snow by itself from December to February.
    public static func isWinter(_ day: Date = .now) -> Bool { [12, 1, 2].contains(Calendar(identifier: .gregorian).component(.month, from: day)) }
}

public struct SkyView {
    let sky: Sky
    public init(_ sky: Sky) { self.sky = sky }
}

/// Things that the Mac's graphics move by themselves.
@MainActor
protocol Moving<Look>: AnyObject {
    associatedtype Look: Equatable
    var root: CALayer { get }
    init()
    func show(_ look: Look, in size: CGSize)
}

extension CALayer {
    /// Nothing moves in a window that can't be seen. It goes on from where it was.
    func run(_ on: Bool) {
        guard on != (speed > 0) else { return }
        let now = CACurrentMediaTime()
        if on {
            let stood = timeOffset
            (speed, timeOffset, beginTime) = (1, 0, 0)
            beginTime = convertTime(now, from: nil) - stood
        } else {
            let time = convertTime(now, from: nil)
            (speed, timeOffset) = (0, time)
        }
    }
}

#if os(macOS)
extension SkyView: NSViewRepresentable {
    public func makeNSView(context: Context) -> NSView { LayerView<SkyLayers>() }
    public func updateNSView(_ view: NSView, context: Context) { (view as? LayerView<SkyLayers>)?.look = sky }
}

final class LayerView<Layers: Moving>: NSView {
    private let layers = Layers()
    var look: Layers.Look? { didSet { if look != oldValue { needsLayout = true } } }

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.addSublayer(layers.root)
    }
    required init?(coder: NSCoder) { nil }

    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func layout() {
        super.layout()
        if let look { layers.show(look, in: bounds.size) }
    }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        NotificationCenter.default.removeObserver(self)
        if let window { NotificationCenter.default.addObserver(self, selector: #selector(watch), name: NSWindow.didChangeOcclusionStateNotification, object: window) }
        watch()
    }
    @objc private func watch() { layers.root.run(Watched.always || window?.occlusionState.contains(.visible) == true) }
}
#else
extension SkyView: UIViewRepresentable {
    public func makeUIView(context: Context) -> UIView { LayerView<SkyLayers>() }
    public func updateUIView(_ view: UIView, context: Context) { (view as? LayerView<SkyLayers>)?.look = sky }
}

final class LayerView<Layers: Moving>: UIView {
    private let layers = Layers()
    var look: Layers.Look? { didSet { if look != oldValue { setNeedsLayout() } } }

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        layer.addSublayer(layers.root)
    }
    required init?(coder: NSCoder) { nil }
    override func layoutSubviews() {
        super.layoutSubviews()
        if let look { layers.show(look, in: bounds.size) }
    }
}
#endif

import QuartzCore
import SwiftUI

/// What the air in the window is doing.
public enum Weather: String, Codable, CaseIterable, Sendable {
    case snow, blossom, autumn, rain, sun, eerie

    /// Countries where it is summer in January.
    private static let south: Set = ["AR", "AU", "BO", "BW", "CL", "LS", "MG", "MU", "MZ", "NA", "NZ", "PE", "PY", "SZ", "UY", "ZA", "ZM", "ZW"]

    /// Three months each, from December, March, June and September. Half a year later in the south.
    public static func season(_ day: Date = .now, region: String? = Locale.current.region?.identifier) -> Weather {
        let month = Calendar(identifier: .gregorian).component(.month, from: day), shift = region.map(south.contains) == true ? 6 : 0
        return [.snow, .blossom, .sun, .autumn][(month + shift) % 12 / 3]
    }
}

/// The weather, in a layer behind the star's light and one before it.
@MainActor
final class WeatherLayers {
    let back = CALayer(), front = CALayer()
    /// Falls from the top edge, all over the width.
    private var falling: [CAEmitterLayer] = []
    /// Hangs in the air, anywhere.
    private var floating: [CAEmitterLayer] = []
    private var splash: CAEmitterLayer?
    private var rays: [CAGradientLayer] = []
    private var haze: CAGradientLayer?
    private var puffs: [(layer: CALayer, x: Double, y: Double, wide: Double)] = []
    private var edge: CAGradientLayer?

    /// One depth of things that fall. Speeds in points a second.
    private struct Depth {
        var picture: CGImage?, color: CGColor
        var rate: Double, speed: Double, size: Double
        var sway = 0.0, seconds = 8.0, spin = 0.0, lean = 0.0, spread = 0.25
        /// How different one is from the next: red, green and blue.
        var tones: (Float, Float, Float) = (0, 0, 0)
    }

    func make(_ sky: Sky) {
        for layer in [back, front] { layer.sublayers?.forEach { $0.removeFromSuperlayer() } }
        (falling, floating, rays, puffs, splash, haze, edge) = ([], [], [], [], nil, nil, nil)
        guard let weather = sky.weather else { return }
        let night = sky.isNight, light = sky.light
        switch weather {
        case .snow:
            let color = night ? light.whiter(0.85) : light.deeper(0.25), part = night ? 1 : 0.9
            fall([
                Depth(picture: Drawn.dot, color: color.cg(0.5 * part), rate: 16, speed: 24, size: 0.055, sway: 7, seconds: 9, spin: 0.8),
                Depth(picture: Drawn.dot, color: color.cg(0.62 * part), rate: 7, speed: 38, size: 0.1, sway: 13, seconds: 7.4, spin: 0.8),
                Depth(picture: Drawn.flake, color: color.cg(0.6 * part), rate: 1.3, speed: 46, size: 0.3, sway: 20, seconds: 8.3, spin: 0.8),
                Depth(picture: Drawn.dot, color: color.cg(0.16 * part), rate: 1, speed: 66, size: 0.34, sway: 30, seconds: 6.1),
            ], sky)
        case .blossom:
            let pink = night ? Light(r: 1, g: 0.74, b: 0.83) : Light(r: 0.96, g: 0.52, b: 0.67), tones: (Float, Float, Float) = (0, 0.12, 0.08)
            fall([
                Depth(picture: Drawn.petalSide, color: pink.cg(0.5), rate: 3.2, speed: 26, size: 0.13, sway: 16, seconds: 9, spin: 1.1, lean: 0.42, spread: 0.3, tones: tones),
                Depth(picture: Drawn.petal, color: pink.cg(0.8), rate: 1.9, speed: 36, size: 0.22, sway: 26, seconds: 7.7, spin: 1.3, lean: 0.36, spread: 0.35, tones: tones),
                Depth(picture: Drawn.petalSide, color: pink.cg(0.85), rate: 1.3, speed: 42, size: 0.26, sway: 34, seconds: 8.9, spin: 1.6, lean: 0.4, spread: 0.35, tones: tones),
                Depth(picture: Drawn.petalSoft, color: pink.cg(0.3), rate: 0.35, speed: 62, size: 0.62, sway: 44, seconds: 6.5, spin: 0.9, lean: 0.45, tones: tones),
            ], sky)
        case .autumn:
            let orange = Light(r: 0.93, g: 0.47, b: 0.13), brown = Light(r: 0.66, g: 0.31, b: 0.14), gold = Light(r: 0.95, g: 0.68, b: 0.2)
            fall([
                Depth(picture: Drawn.leaf, color: brown.cg(night ? 0.65 : 0.55), rate: 2.6, speed: 28, size: 0.18, sway: 26, seconds: 8, spin: 1, lean: 0.2, spread: 0.5, tones: (0.15, 0.1, 0.05)),
                Depth(picture: Drawn.maple, color: orange.cg(0.85), rate: 1.3, speed: 38, size: 0.33, sway: 44, seconds: 6.8, spin: 1.2, lean: 0.24, spread: 0.5, tones: (0.1, 0.22, 0.06)),
                Depth(picture: Drawn.leaf, color: gold.cg(0.85), rate: 1.2, speed: 44, size: 0.33, sway: 52, seconds: 7.7, spin: 1.5, lean: 0.2, spread: 0.55, tones: (0.1, 0.25, 0.06)),
                Depth(picture: Drawn.mapleSoft, color: orange.cg(0.34), rate: 0.2, speed: 66, size: 0.85, sway: 66, seconds: 6.1, spin: 0.8, lean: 0.26, tones: (0.1, 0.15, 0.05)),
            ], sky)
        case .rain:
            let drop = night ? light.whiter(0.7) : light.deeper(0.55)
            fall([
                Depth(picture: Drawn.streak, color: drop.cg(night ? 0.42 : 0.4), rate: 170, speed: 430, size: 0.34, lean: Drawn.slant, spread: 0),
                Depth(picture: Drawn.streak, color: drop.cg(night ? 0.6 : 0.55), rate: 95, speed: 620, size: 0.55, lean: Drawn.slant, spread: 0),
                Depth(picture: Drawn.streak, color: drop.cg(night ? 0.7 : 0.55), rate: 26, speed: 860, size: 0.95, lean: Drawn.slant, spread: 0),
            ], sky)
            if !sky.isCalm {
                let layer = CAEmitterLayer(), cell = CAEmitterCell()
                (cell.contents, cell.color, cell.birthRate) = (Drawn.dot, drop.cg(0.5), Float(46 * sky.share))
                (cell.velocity, cell.velocityRange, cell.emissionLongitude, cell.emissionRange) = (46 * sky.scale, 30 * sky.scale, 0, 1.5)
                (cell.yAcceleration, cell.lifetime, cell.lifetimeRange) = (190 * sky.scale, 0.42, 0.15)
                (cell.scale, cell.scaleRange, cell.alphaSpeed) = (0.045 * sky.scale, 0.02 * sky.scale, -1.1)
                (layer.emitterShape, layer.emitterMode, layer.emitterCells) = (.line, .surface, [cell])
                front.addSublayer(layer)
                splash = layer
            }
            mist(drop.cg(night ? 0.17 : 0.14))
        case .sun:
            let gold = night ? Light(r: 1, g: 0.76, b: 0.4) : Light(r: 1, g: 0.72, b: 0.22)
            shine(gold, night ? 0.6 : 0.7, sky)
            float(gold.whiter(night ? 0.45 : 0), night ? 0.85 : 0.9, rate: 9, speed: 7, size: 0.14, life: 9, sky)
        case .eerie:
            let fog = night ? light.whiter(0.35) : light.deeper(0.3), wisp = night ? Light(r: 0.56, g: 1, b: 0.72) : Light(r: 0.16, g: 0.62, b: 0.42)
            shade(night ? 0.42 : 0.1)
            for (place, one) in [(0.08, 0.93, 0.7), (0.4, 1.0, 0.85), (0.75, 0.94, 0.75), (1.0, 0.86, 0.6), (0.25, 0.76, 0.6), (0.62, 0.72, 0.55)].enumerated() {
                puff(fog.cg(place < 4 ? (night ? 0.46 : 0.38) : (night ? 0.24 : 0.2)), one, place, sky)
            }
            float(wisp, 0.9, rate: 5.5, speed: 10, size: 0.45, life: 8, sky)
        }
        let come = CABasicAnimation(keyPath: "opacity")
        (come.fromValue, come.duration) = (0, sky.isCalm ? 0.01 : 0.7)
        for layer in [back, front] { layer.add(come, forKey: "come") }
    }

    func place(_ size: CGSize, _ sky: Sky) {
        let whole = CGRect(origin: .zero, size: size), wide = size.width, tall = size.height
        for layer in [back, front] { layer.frame = whole }
        // Quieter behind pages full of words.
        front.opacity = sky.isQuiet ? 0.32 : sky.center == nil && sky.scale == 1 ? 0.6 : 1
        back.opacity = sky.isQuiet ? 0.6 : 1
        // A wide window gets more of them, so that it doesn't look empty.
        let isSparse = sky.weather == .blossom || sky.weather == .autumn
        let more = Float(sky.scale < 1 ? (isSparse ? 1.7 : 0.55) : min(2.2, max(0.8, wide / 800)))
        for layer in falling {
            layer.frame = whole
            // What leans to the right must start further to the left.
            layer.emitterPosition = CGPoint(x: wide / 2 - (sky.weather == .snow ? 0 : tall * 0.16), y: -14 * sky.scale)
            layer.emitterSize = CGSize(width: wide + 120 * sky.scale + (sky.weather == .snow ? 0 : tall * 0.32), height: 1)
            layer.birthRate = more
        }
        for layer in floating {
            layer.frame = whole
            (layer.emitterPosition, layer.emitterSize) = (CGPoint(x: wide / 2, y: tall / 2), size)
            layer.birthRate = more
        }
        if let splash {
            splash.frame = whole
            (splash.emitterPosition, splash.emitterSize) = (CGPoint(x: wide / 2, y: tall), CGSize(width: wide, height: 1))
            splash.birthRate = more
        }
        haze?.frame = CGRect(x: 0, y: tall * 0.62, width: wide, height: tall * 0.38)
        edge?.frame = whole
        let reach = 2 * hypot(wide, tall)
        for ray in rays {
            ray.bounds = CGRect(x: 0, y: 0, width: reach, height: reach)
            ray.position = CGPoint(x: wide * 0.9, y: -tall * 0.1)
            ray.mask?.frame = ray.bounds
        }
        for one in puffs {
            one.layer.bounds = CGRect(x: 0, y: 0, width: wide * one.wide, height: max(tall * 0.42, wide * one.wide * 0.3))
            one.layer.position = CGPoint(x: wide * one.x, y: tall * one.y)
        }
    }

    // MARK: What it is made of

    private func fall(_ depths: [Depth], _ sky: Sky) {
        guard !sky.isCalm else { return }
        for one in depths {
            let layer = CAEmitterLayer(), cell = CAEmitterCell(), speed = one.speed * sky.scale, way = 900 * sky.scale * sky.scale
            (cell.contents, cell.color, cell.birthRate) = (one.picture, one.color, Float(one.rate * sky.share))
            (cell.redRange, cell.greenRange, cell.blueRange) = one.tones
            (cell.velocity, cell.velocityRange) = (speed, speed * 0.3)
            // From a line, 0 is up and half a turn is down.
            (cell.emissionLongitude, cell.emissionRange) = (.pi - one.lean, one.spread)
            let life = max(way, sky.scale < 1 ? 130 : 0) / speed
            (cell.lifetime, cell.lifetimeRange) = (Float(life), Float(life * 0.05))
            (cell.scale, cell.scaleRange) = (one.size * sky.scale, one.size * sky.scale * 0.45)
            (cell.spin, cell.spinRange) = (0, one.spin)
            // Fainter towards the ground, where the words and the buttons are.
            cell.alphaSpeed = -Float(one.color.alpha * 0.9 / life)
            (layer.emitterShape, layer.emitterMode, layer.emitterCells) = (.line, .surface, [cell])
            // Without a time to begin, the Mac shows it as if it had been going on for a while.
            if one.sway > 0 { swing(layer, "transform.translation.x", [0, one.sway, -one.sway * 0.6, one.sway * 0.4, 0].map { $0 * sky.scale }, one.seconds * 1.7, "wind") }
            front.addSublayer(layer)
            falling.append(layer)
        }
    }

    /// Each one grows out of nothing and fades away again.
    private func float(_ color: Light, _ alpha: Double, rate: Double, speed: Double, size: Double, life: Double, _ sky: Sky) {
        guard !sky.isCalm else { return }
        let layer = CAEmitterLayer(), cell = CAEmitterCell()
        (cell.contents, cell.color, cell.birthRate) = (Drawn.dot, color.cg(alpha), Float(rate * sky.share))
        (cell.velocity, cell.velocityRange, cell.emissionRange, cell.yAcceleration) = (speed * sky.scale, speed * sky.scale, .pi * 2, -0.6 * sky.scale)
        (cell.lifetime, cell.lifetimeRange) = (Float(life), Float(life * 0.3))
        (cell.scale, cell.scaleSpeed) = (0.02 * sky.scale, size * sky.scale / life)
        cell.alphaSpeed = -Float(alpha / life)
        (layer.emitterShape, layer.emitterMode, layer.emitterCells) = (.rectangle, .surface, [cell])
        layer.renderMode = sky.isNight ? .additive : .oldestFirst
        swing(layer, "transform.translation.x", [0, 16, -10, 8, 0].map { $0 * sky.scale }, 19, "wind")
        front.addSublayer(layer)
        floating.append(layer)
    }

    /// Rays from a sun outside the window, top right. Two fans turn against each other, so the light plays.
    private func shine(_ gold: Light, _ strong: Double, _ sky: Sky) {
        let widths: [[Double]] = [[0.2, 0.9, 0.1, 0.5, 0.15, 1, 0.3, 0.05, 0.7, 0.2, 0.55, 0.1], [0.6, 0.1, 0.35, 0.8, 0.05, 0.4, 0.9, 0.2, 0.1, 0.65, 0.3, 0.15, 0.5]]
        for (place, fan) in widths.enumerated() {
            let ray = CAGradientLayer(), fade = CAGradientLayer()
            ray.type = .conic
            (ray.startPoint, ray.endPoint) = (CGPoint(x: 0.5, y: 0.5), CGPoint(x: 1, y: 0.5))
            // The same fan three times around, ending as it began.
            let all = fan + fan + fan + [fan[0]]
            ray.colors = all.map { gold.cg(strong * 0.62 * $0) }
            fade.type = .radial
            (fade.startPoint, fade.endPoint) = (CGPoint(x: 0.5, y: 0.5), CGPoint(x: 1, y: 1))
            fade.colors = [1, 0.5, 0.16, 0].map { CGColor(gray: 0, alpha: $0) }
            fade.locations = [0, 0.22, 0.55, 0.95]
            ray.mask = fade
            if !sky.isCalm {
                let turn = place == 0 ? 0.09 : -0.07
                swing(ray, "transform.rotation.z", [0, turn, -turn * 0.7, 0], place == 0 ? 31 : 23, "turn")
                swing(ray, "opacity", [1, 0.62, 0.95, 0.7, 1], place == 0 ? 11 : 8.3, "play")
            }
            back.addSublayer(ray)
            rays.append(ray)
        }
    }

    private func puff(_ color: CGColor, _ at: (Double, Double, Double), _ place: Int, _ sky: Sky) {
        let layer = CALayer(), shape = CALayer()
        // Coloured through its shape, because the picture itself is white.
        layer.backgroundColor = color
        shape.contents = Drawn.cloud
        shape.contentsGravity = .resize
        layer.mask = shape
        shape.frame = CGRect(x: 0, y: 0, width: 1, height: 1)
        layer.delegate = Still.shared
        if !sky.isCalm {
            let far = (50 + Double(place) * 9) * sky.scale * (place % 2 == 0 ? 1 : -1)
            swing(layer, "transform.translation.x", [0, far, -far * 0.8, 0], 27 + Double(place) * 5, "drift")
            swing(layer, "opacity", [0.75, 1, 0.6, 0.9, 0.75], 13 + Double(place) * 2.3, "breath")
        }
        back.addSublayer(layer)
        puffs.append((layer, at.0, at.1, at.2))
    }

    private func mist(_ color: CGColor) {
        let layer = CAGradientLayer()
        layer.colors = [color.copy(alpha: 0) ?? color, color.copy(alpha: color.alpha * 0.35) ?? color, color]
        layer.locations = [0, 0.5, 1]
        back.addSublayer(layer)
        haze = layer
    }

    /// Darker towards the edges.
    private func shade(_ strong: Double) {
        let layer = CAGradientLayer()
        layer.type = .radial
        (layer.startPoint, layer.endPoint) = (CGPoint(x: 0.5, y: 0.4), CGPoint(x: 1.15, y: 1.2))
        layer.colors = [0, 0.25, 1].map { CGColor(gray: 0, alpha: strong * $0) }
        layer.locations = [0, 0.5, 1]
        back.addSublayer(layer)
        edge = layer
    }

    private func swing(_ layer: CALayer, _ path: String, _ values: [Double], _ seconds: Double, _ key: String) {
        let move = CAKeyframeAnimation(keyPath: path)
        (move.values, move.duration, move.calculationMode) = (values, seconds, .cubic)
        (move.repeatCount, move.isRemovedOnCompletion) = (.infinity, false)
        layer.add(move, forKey: key)
    }
}

/// Keeps a mask as big as its layer, without sliding there.
private final class Still: NSObject, CALayerDelegate {
    @MainActor static let shared = Still()
    nonisolated func layoutSublayers(of layer: CALayer) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.mask?.frame = layer.bounds
        CATransaction.commit()
    }
}

extension Drawn {
    /// How far rain leans, in the picture and in its way down.
    static let slant = 0.16

    private static func shaded(_ page: CGContext, _ path: CGPath, from: CGPoint, to: CGPoint, _ tones: [Double]) {
        page.saveGState()
        page.addPath(path)
        page.clip()
        if let shade = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: tones.map { CGColor(red: $0, green: $0, blue: $0, alpha: 1) } as CFArray, locations: nil) {
            page.drawLinearGradient(shade, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }
        page.restoreGState()
    }

    /// Round, with the small notch that cherry petals have.
    private static func petalPath(_ narrow: Double) -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: -27))
        path.addCurve(to: CGPoint(x: 7 * narrow, y: 27), control1: CGPoint(x: 27 * narrow, y: -12), control2: CGPoint(x: 27 * narrow, y: 20))
        path.addLine(to: CGPoint(x: 0, y: 19))
        path.addLine(to: CGPoint(x: -7 * narrow, y: 27))
        path.addCurve(to: CGPoint(x: 0, y: -27), control1: CGPoint(x: -27 * narrow, y: 20), control2: CGPoint(x: -27 * narrow, y: -12))
        path.closeSubpath()
        return path
    }
    static let petal = draw { shaded($0, petalPath(1), from: CGPoint(x: 0, y: -27), to: CGPoint(x: 0, y: 24), [0.8, 0.95, 1]) }
    /// The same one, seen from the side.
    static let petalSide = draw { shaded($0, petalPath(0.52), from: CGPoint(x: -12, y: 0), to: CGPoint(x: 12, y: 0), [0.78, 1, 0.92]) }
    static let petalSoft = draw { page in soft(page) { shaded($0, petalPath(0.8), from: CGPoint(x: 0, y: -27), to: CGPoint(x: 0, y: 24), [0.9, 1]) } }

    private static var leafPath: CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: 29))
        path.addCurve(to: CGPoint(x: 0, y: -20), control1: CGPoint(x: 19, y: 14), control2: CGPoint(x: 17, y: -10))
        path.addCurve(to: CGPoint(x: 0, y: 29), control1: CGPoint(x: -17, y: -10), control2: CGPoint(x: -19, y: 14))
        return path
    }
    static let leaf = draw { page in
        shaded(page, leafPath, from: CGPoint(x: -14, y: 0), to: CGPoint(x: 14, y: 0), [0.72, 0.8, 1])
        veins(page, [(0, -30, 0, 24), (0, -8, 9, 2), (0, -8, -9, 2), (0, 4, 8, 13), (0, 4, -8, 13)])
    }

    private static var maplePath: CGPath {
        // Half of it, from the stem to the tip. The other half is its mirror.
        let half: [(Double, Double)] = [(1.5, -14), (11, -19), (10, -13), (22, -11), (18, -5), (29, 5), (22, 6), (22, 12), (12, 7), (14, 20), (8, 18), (0, 30)]
        let path = CGMutablePath()
        path.addLines(between: half.map { CGPoint(x: $0.0, y: $0.1) } + half.reversed().dropFirst().map { CGPoint(x: -$0.0, y: $0.1) })
        path.closeSubpath()
        return path
    }
    static let maple = draw { page in
        shaded(page, maplePath, from: CGPoint(x: -20, y: -10), to: CGPoint(x: 18, y: 18), [0.74, 0.9, 1])
        veins(page, [(0, -31, 0, 22), (0, -13, 22, 4), (0, -13, -22, 4), (0, -13, 12, -15), (0, -13, -12, -15)])
    }
    static let mapleSoft = draw { page in soft(page) { shaded($0, maplePath, from: .zero, to: CGPoint(x: 0, y: 20), [0.9, 1]) } }

    private static func veins(_ page: CGContext, _ lines: [(Double, Double, Double, Double)]) {
        page.setStrokeColor(CGColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 0.8))
        page.setLineCap(.round)
        page.setLineWidth(1.8)
        for (x, y, toX, toY) in lines { page.move(to: CGPoint(x: x, y: y)); page.addLine(to: CGPoint(x: toX, y: toY)) }
        page.strokePath()
    }

    /// Out of focus, because it is so near.
    private static func soft(_ page: CGContext, _ work: (CGContext) -> Void) {
        for ring in 0..<3 {
            for step in 0..<12 {
                page.saveGState()
                let turn = Double(step) / 12 * 2 * .pi, far = Double(ring) * 2.4
                page.translateBy(x: cos(turn) * far, y: sin(turn) * far)
                page.scaleBy(x: 0.78, y: 0.78)
                page.setAlpha(0.07)
                work(page)
                page.restoreGState()
            }
        }
    }

    static let streak = draw { page in
        guard let shade = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [0, 0.35, 1].map { CGColor(red: 1, green: 1, blue: 1, alpha: $0) } as CFArray, locations: [0, 0.4, 1]) else { return }
        // Its bright end goes first.
        page.rotate(by: slant)
        page.clip(to: CGRect(x: -1.4, y: -31, width: 2.8, height: 62))
        page.drawLinearGradient(shade, start: CGPoint(x: 0, y: 31), end: CGPoint(x: 0, y: -31), options: [])
    }

    /// Fog: many soft spots together.
    static let cloud = draw { page in
        for (x, y, size, alpha) in [(-15.0, -3.0, 0.5, 0.5), (0, 3, 0.62, 0.6), (15, -2, 0.5, 0.5), (-6, -7, 0.42, 0.4), (8, 7, 0.42, 0.4), (-20, 4, 0.34, 0.3), (21, 4, 0.32, 0.3)] {
            page.saveGState()
            page.translateBy(x: x, y: y * 0.7)
            page.scaleBy(x: size, y: size * 0.8)
            page.setAlpha(alpha)
            glow(page, [(1, 0), (0.6, 0.35), (0.18, 0.7), (0, 1)])
            page.restoreGState()
        }
    }
}

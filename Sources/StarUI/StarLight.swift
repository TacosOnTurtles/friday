import SwiftUI
#if os(macOS)
import AppKit
#endif

/// The star: light scattered in every direction, with sparks flying off.
///
/// The rays reach further the louder the voice. This is the star of our own
/// Freefall bar, around Friday's four-pointed core.
struct StarLight: View {
    let model: BarModel
    let center: CGPoint
    var scale = 0.95

    struct Ray { var angle, phase, size: Double }
    struct Spark { var angle, offset, speed: Double }

    static let rays: [Ray] = (0..<34).map { i in
        let d = Double(i)
        return Ray(angle: d / 34 * 2 * .pi + sin(d * 7.3) * 0.12, phase: d * 2.39, size: 0.5 + 0.5 * abs(sin(d * 3.1)))
    }
    static let sparks: [Spark] = (0..<30).map { i in
        let d = Double(i)
        return Spark(angle: d * 2.399, offset: (d * 0.618).truncatingRemainder(dividingBy: 1),
            speed: 0.5 + (d * 0.37).truncatingRemainder(dividingBy: 1) * 0.7)
    }

    var body: some View {
        Canvas { all, _ in
            let there = model.star.value, light = model.light, e = model.energy.value
            guard there > 0.01 else { return }
            // One flare when it is done, then calm.
            let flare = model.state.kind == 5 ? exp(-model.age * 5.5) * min(1, model.age * 14) : 0
            let time = model.calm ? 0 : model.time
            // Alone, the light runs along the bar. Next to words it keeps to itself.
            let alone = model.alone.value
            let wide = 1.12 + 1.5 * alone, tall = 0.95 - 0.13 * alone
            all.opacity = min(1, there * 1.3)
            all.blendMode = .plusLighter
            all.translateBy(x: center.x, y: center.y)
            all.scaleBy(x: scale * (0.5 + 0.5 * there), y: scale * (0.5 + 0.5 * there))

            var halo = all
            halo.scaleBy(x: 1 + 1.1 * alone, y: 1)
            let r = 9 + 9 * e + 5 * flare
            halo.fill(Path(ellipseIn: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r)), with: .radialGradient(
                Gradient(stops: [.init(color: light.color(0.55), location: 0), .init(color: light.color(0.18), location: 0.4), .init(color: light.color(0), location: 1)]),
                center: .zero, startRadius: 0, endRadius: r))

            for ray in Self.rays {
                let twinkle = 0.45 + 0.55 * abs(sin(time * 3.4 * ray.size + ray.phase))
                let length = (3 + 13 * e + 9 * flare) * ray.size * twinkle
                let end = CGPoint(x: cos(ray.angle) * length * wide, y: sin(ray.angle) * length * tall)
                var path = Path()
                path.move(to: .zero)
                path.addLine(to: end)
                all.stroke(path, with: .linearGradient(
                    Gradient(stops: [.init(color: .white.opacity(0.9), location: 0), .init(color: light.color(0.6), location: 0.35), .init(color: light.color(0), location: 1)]),
                    startPoint: .zero, endPoint: end), style: StrokeStyle(lineWidth: 0.55, lineCap: .round))
            }
            if !model.calm {
                for spark in Self.sparks {
                    let far = (model.flown * spark.speed + spark.offset).truncatingRemainder(dividingBy: 1)
                    let d = 3 + far * (8 + 15 * e + 12 * flare), size = 0.9 * (1 - far * 0.5)
                    let at = CGPoint(x: cos(spark.angle) * d * wide * 0.92, y: sin(spark.angle) * d * tall)
                    all.fill(Path(ellipseIn: CGRect(x: at.x - size / 2, y: at.y - size / 2, width: size, height: size)),
                        with: .color(light.color((1 - far) * (0.35 + 0.65 * e))))
                }
            }
            all.blendMode = .normal
            all.rotate(by: .degrees(90 * model.turn.value))
            let core = 7 + 4 * e + 4 * flare
            all.fill(Star.path(center: .zero, width: core, height: core), with: .color(.white))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The star on its own, at any size, for inside the app. It shows what Friday is doing, like the bar.
public struct LivingStar: View {
    let state: BarState
    let light: Light
    let voice: Double
    let size: Double
    @State private var model = BarModel()
    @State private var isSeen = true
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.controlActiveState) private var window

    public init(_ state: BarState = .listening(""), light: Light = .ice, voice: Double = 0, size: Double = 120) {
        (self.state, self.light, self.voice, self.size) = (state, light, voice, size)
    }

    public var body: some View {
        // At rest it needs few pictures a second, and none at all in a window you aren't using.
        TimelineView(.animation(minimumInterval: busy ? 1 / 60 : 1 / 24, paused: calm || !isSeen || (window == .inactive && !busy))) { time in
            StarLight(model: model, center: CGPoint(x: size / 2, y: size / 2), scale: size / 46)
                .onChange(of: time.date) { old, new in model.step(min(0.05, max(0, new.timeIntervalSince(old)))) }
        }
        .frame(width: size, height: size)
        #if os(macOS)
        .background { Seen { isSeen = $0 } }
        #endif
        .onAppear { update(); model.warmUp() }
        .onChange(of: state) { update() }
        .onChange(of: light) { update() }
        .onChange(of: voice) { model.voice = voice }
        .accessibilityHidden(true)
    }

    private var busy: Bool { state.kind != 1 || voice > 0 }

    private func update() {
        model.usual = light
        model.calm = calm
        model.voice = voice
        // With words the star stays round; alone in the bar it stretches.
        model.show(state.words.isEmpty ? .listening(" ") : state)
    }
}

#if os(macOS)
/// Says whether anything of the window can be seen. A closed or covered window goes on drawing otherwise.
private struct Seen: NSViewRepresentable {
    let tell: (Bool) -> Void

    func makeNSView(context: Context) -> Watcher { Watcher() }
    func updateNSView(_ view: Watcher, context: Context) { view.tell = tell }

    final class Watcher: NSView {
        var tell: (Bool) -> Void = { _ in }
        private var last: Bool?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            NotificationCenter.default.removeObserver(self)
            if let window { NotificationCenter.default.addObserver(self, selector: #selector(look), name: NSWindow.didChangeOcclusionStateNotification, object: window) }
            look()
        }

        @objc private func look() {
            let now = window?.occlusionState.contains(.visible) == true
            guard now != last else { return }
            last = now
            // Not in the middle of drawing the view that asks.
            DispatchQueue.main.async { [weak self] in self?.tell(now) }
        }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}
#endif

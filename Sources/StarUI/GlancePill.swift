import SwiftUI

/// The star and its words in a slim pill, for every place outside of Friday's own window: over other apps and on the Lock Screen. The Dynamic Island takes its parts.
///
/// It is made of plain shapes, because iOS moves only those from one state to the next there.
public struct GlancePill: View {
    public enum Form: Sendable {
        /// iOS's own card, which can't be hidden or made narrower. So the card itself is the pill.
        case card
        /// Its own shape, as wide as it is told.
        case pill
        /// Fills a window that has its own round corners.
        case window

        /// iOS makes its card never lower than 63 points.
        var least: Double { switch self { case .card: 63; case .pill: 50; case .window: 0 } }
    }

    let glance: StarGlance, words: String?, turns: Int, form: Form
    /// A smooth turn, where Friday draws every picture itself. Else one quarter with each step.
    let angle: Double?

    public init(_ glance: StarGlance, words: String? = nil, turns: Int = 0, form: Form, angle: Double? = nil) {
        (self.glance, self.words, self.turns, self.form, self.angle) = (glance, words, turns, form, angle)
    }

    private static let star = 25.0, lead = 17.0
    /// The middle of the star, from the left edge.
    private static let center = lead + star * 0.75

    public var body: some View {
        HStack(spacing: 9) {
            GlanceStar(glance: glance, turns: turns, size: Self.star, angle: angle)
            GlanceWords(glance: glance, words: words)
            Spacer(minLength: 0)
            GlanceMark(glance: glance, turns: turns)
        }
        .padding(.leading, Self.lead - 6).padding(.trailing, 13).padding(.vertical, 6)
        .frame(maxWidth: .infinity, minHeight: form.least, maxHeight: form == .window ? .infinity : nil).fixedSize(horizontal: false, vertical: form == .pill)
        .background { ground }
        .animation(.spring(duration: 0.5, bounce: 0.12), value: glance)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var ground: some View {
        if form == .card { GlanceGlass(light: glance.light, isAwake: glance.isAwake, turns: turns, center: Self.center, shape: ContainerRelativeShape()) } else if form == .window { GlanceGlass(light: glance.light, isAwake: glance.isAwake, turns: turns, center: Self.center, shape: Rectangle()) } else { GlanceGlass(light: glance.light, isAwake: glance.isAwake, turns: turns, center: Self.center, shape: Capsule()) }
    }

    /// Midnight, like the pill on the Mac.
    public static let night = Color(.sRGB, red: 0.028, green: 0.042, blue: 0.078)
}

/// What it does now, or what came of it.
public struct GlanceWords: View {
    let glance: StarGlance, words: String?, isCentered: Bool
    public init(glance: StarGlance, words: String?, isCentered: Bool = false) { (self.glance, self.words, self.isCentered) = (glance, words, isCentered) }

    private var title: String {
        switch glance {
        case .done, .failed, .asking, .offering, .listening: words ?? glance.title
        default: glance.title
        }
    }
    private var hint: String? {
        switch glance {
        case .thinking, .working: words
        case .deaf, .ready: glance.hint
        case .done, .failed, .asking: words == nil ? glance.hint : nil
        // The question stays while it listens to your answer.
        case .listening: words == nil ? nil : glance.title
        case .starting, .offering: nil
        }
    }

    public var body: some View {
        VStack(alignment: isCentered ? .center : .leading, spacing: 1) {
            Text(title).font(title.count > 40 ? .footnote.weight(.medium) : .callout.weight(.semibold)).foregroundStyle(.white.opacity(glance == .deaf ? 0.8 : 0.97)).lineLimit(hint == nil ? 3 : glance == .listening ? 2 : 1)
            if let hint { Text(hint).font(.footnote).foregroundStyle(.white.opacity(0.58)).lineLimit(1) }
        }
        .multilineTextAlignment(isCentered ? .center : .leading).minimumScaleFactor(0.86).id(title).transition(.push(from: .bottom).combined(with: .opacity))
    }
}

/// Dark glass that the star lights from the left: a glow, a long thin beam, a few sparks, and an edge that catches it.
private struct GlanceGlass<Edge: InsettableShape>: View {
    let light: Light, isAwake: Bool, turns: Int, center: Double, shape: Edge
    /// Where the sparks are, how big, and which of them shine together.
    private static var sparks: [(x: Double, y: Double, size: Double, isEven: Bool)] { [(0.05, 0.3, 3, false), (0.21, 0.16, 4.5, true), (0.32, 0.86, 3.5, false), (0.43, 0.13, 3, true), (0.55, 0.87, 4, true), (0.66, 0.15, 3.5, false), (0.78, 0.86, 3, true)] }

    var body: some View {
        GeometryReader { space in
            let star = UnitPoint(x: center / max(1, space.size.width), y: 0.5), wide = space.size.width
            ZStack {
                LinearGradient(colors: [Color(.sRGB, red: 0.075, green: 0.1, blue: 0.16), GlancePill.night, Color(.sRGB, red: 0.018, green: 0.026, blue: 0.05)], startPoint: .top, endPoint: .bottom)
                RadialGradient(stops: [.init(color: light.color(0.44), location: 0), .init(color: light.color(0.2), location: 0.25), .init(color: light.color(0.06), location: 0.58), .init(color: light.color(0), location: 1)], center: star, startRadius: 0, endRadius: isAwake ? 200 : 150)
                    .blendMode(.plusLighter)
                beam(star).frame(height: 5).blur(radius: 3).opacity(0.55)
                beam(star).frame(height: 1)
                ForEach(Self.sparks, id: \.x) { spark in
                    Star().fill(.white).frame(width: spark.size, height: spark.size)
                        .opacity(isAwake ? (spark.isEven == turns.isMultiple(of: 2) ? 0.75 : 0.12) : 0.22)
                        .position(x: spark.x * wide, y: spark.y * space.size.height)
                }
            }
            .clipShape(shape)
            .overlay { shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.32), .white.opacity(0.05), .white.opacity(0.14)], startPoint: .top, endPoint: .bottom), lineWidth: 1) }
            .overlay { shape.strokeBorder(RadialGradient(colors: [light.color(0.95), light.color(0.3), light.color(0)], center: star, startRadius: 8, endRadius: isAwake ? 170 : 110), lineWidth: 1.2).blendMode(.plusLighter) }
        }
        .animation(.easeInOut(duration: isAwake ? 1 : 0.5), value: turns)
        .accessibilityHidden(true)
    }

    /// Only as far as the words: behind them it would look crossed out.
    private func beam(_ star: UnitPoint) -> some View {
        LinearGradient(stops: [.init(color: light.color(0), location: 0), .init(color: .white.opacity(0.85), location: star.x), .init(color: light.color(0), location: star.x * 1.72)], startPoint: .leading, endPoint: .trailing)
    }
}

/// The star with its light. iOS moves it from one state to the next, and lets nothing move in between.
public struct GlanceStar: View {
    let glance: StarGlance, turns: Int, size: Double, angle: Double?
    public init(glance: StarGlance, turns: Int, size: Double, angle: Double? = nil) { (self.glance, self.turns, self.size, self.angle) = (glance, turns, size, angle) }
    /// In and out with each turn, like a breath.
    private var breath: Double { glance.isAwake ? (turns.isMultiple(of: 2) ? 1.12 : 0.88) : 0.82 }

    public var body: some View {
        ZStack {
            RadialGradient(colors: [glance.light.color(glance == .deaf ? 0.3 : 0.9), glance.light.color(0.28), glance.light.color(0)], center: .center, startRadius: 0, endRadius: size * 0.74).scaleEffect(breath)
            Star().fill(glance.light.color(0.55)).frame(width: size * 1.1, height: size * 1.1).blur(radius: 2.5)
            Star().fill(.white.opacity(glance == .deaf ? 0.55 : 1)).frame(width: size, height: size)
        }
        .rotationEffect(.degrees(angle ?? 90 * Double(turns))).scaleEffect(glance.isAwake ? 1.06 : 0.92)
        // iOS cuts off what is outside.
        .frame(width: size * 1.5, height: size * 1.5)
        .animation(glance.isAwake ? .easeInOut(duration: 1) : .spring(duration: 0.6, bounce: 0.2), value: turns)
        .accessibilityHidden(true)
    }
}

/// The right side of the small Dynamic Island: a tiny sign, and only when there is something to know. Words would stretch the island.
public struct GlanceSign: View {
    let glance: StarGlance, turns: Int
    public init(glance: StarGlance, turns: Int) { (self.glance, self.turns) = (glance, turns) }

    private var name: String? {
        switch glance {
        case .deaf: "mic.slash.fill"
        case .asking: "mic.fill"
        case .offering: "arrow.up.right"
        case .done: "checkmark"
        case .failed: "exclamationmark"
        case .starting, .ready, .listening, .thinking, .working: nil
        }
    }

    public var body: some View {
        Group {
            if let name { Image(systemName: name).font(.system(size: 11, weight: .bold)).foregroundStyle(glance.light.color(glance == .deaf ? 0.6 : 1)) } else if glance == .listening { GlanceBars(light: glance.light, turns: turns, count: 4, width: 2, least: 4, most: 9) }
        }
        .frame(width: glance == .ready || glance == .starting ? 0 : 18, height: 18)
        .accessibilityLabel(glance.title)
    }
}

/// Like a voice: other heights with each turn.
private struct GlanceBars: View {
    let light: Light, turns: Int, count: Int, width: Double, least: Double, most: Double

    var body: some View {
        HStack(spacing: width) {
            ForEach(0..<count, id: \.self) { place in
                Capsule().fill(light.color(0.95)).frame(width: width, height: least + most * abs(sin(Double(turns) * 1.9 + Double(place) * 1.3)))
            }
        }
        .animation(.easeInOut(duration: 1), value: turns)
    }
}

/// At the right end: what it does, or what a tap does.
public struct GlanceMark: View {
    let glance: StarGlance, turns: Int
    public init(glance: StarGlance, turns: Int) { (self.glance, self.turns) = (glance, turns) }

    public var body: some View {
        Group {
            switch glance {
            case .listening: GlanceBars(light: glance.light, turns: turns, count: 5, width: 3, least: 7, most: 17).frame(width: 32, height: 32)
            case .offering: disc("arrow.up.right", isFull: true)
            case .done: disc("checkmark", isFull: false)
            case .failed: disc("exclamationmark", isFull: false)
            case .asking: disc("mic.fill", isFull: true)
            case .ready: disc("mic.fill", isFull: false)
            case .deaf: disc("arrow.up.right", isFull: false)
            case .starting, .thinking, .working: EmptyView()
            }
        }
        .transition(.scale(scale: 0.6).combined(with: .opacity))
        .accessibilityHidden(true)
    }

    private func disc(_ name: String, isFull: Bool) -> some View {
        Image(systemName: name).font(.system(size: 13, weight: .bold)).foregroundStyle(isFull ? AnyShapeStyle(GlancePill.night) : AnyShapeStyle(glance.light.color(1)))
            .frame(width: 32, height: 32)
            .background(isFull ? glance.light.color(1) : glance.light.color(0.16), in: .circle)
            .overlay { Circle().strokeBorder(isFull ? .white.opacity(0.45) : glance.light.color(0.35), lineWidth: 1) }
    }
}

import SwiftUI

/// Friday's look, on the Mac and on the iPhone: a colour, by night or by day, solid or of glass. The star is the light in the room.
public struct Theme: Equatable, Sendable {
    public var palette: Palette
    public var isNight: Bool
    /// What is behind the window shows through.
    public var isGlass: Bool

    public init(_ palette: Palette = .midnight, isNight: Bool = true, isGlass: Bool = false) { (self.palette, self.isNight, self.isGlass) = (palette, isNight, isGlass) }

    public var light: Light { palette.light }

    // MARK: Colours

    package var ground: Color { (isNight ? palette.night : palette.day).color(1) }
    /// The ground on glass. The desktop shines through, but the theme decides the colour: a brown desktop must not make Midnight brown.
    package var glassGround: Color { glass.tint.color(glass.cover) }
    /// The colour on the glass, and how much of the desktop it covers.
    package var glass: (tint: Light, cover: Double) {
        let base = isNight ? palette.night : palette.day, part = isNight ? 0.2 : 0.14
        // Midnight's star is icy, which turns green over a warm desktop. Its night is navy.
        let own = isNight && palette == .midnight ? Light(r: 0.16, g: 0.36, b: 0.86) : deepened(light, 0.27)
        return (Light(r: base.r + (own.r - base.r) * part, g: base.g + (own.g - base.g) * part, b: base.b + (own.b - base.b) * part), isNight ? 0.84 : 0.82)
    }
    /// The colour of the ground, a little nearer to you.
    package func raised(_ by: Double) -> Color {
        let base = isNight ? palette.night : palette.day
        func up(_ value: Double) -> Double { value + (1 - value) * by }
        return Light(r: up(base.r), g: up(base.g), b: up(base.b)).color(1)
    }
    package var card: Color { isNight ? .white.opacity(isGlass ? 0.075 : 0.05) : .white.opacity(isGlass ? 0.55 : 0.9) }
    package var well: Color { isNight ? .black.opacity(0.22) : .black.opacity(0.055) }

    // The three places where a theme shows its colour: the sidebar, what you point at, and what is picked.
    // The page itself stays calm, so that words are easy to read.

    /// Midnight by night keeps its original sidebar.
    package var side: Color { isNight ? (hasLitEdges ? raised(0.045) : mixed(palette == .carbon ? 0.09 : 0.17)) : mixed(palette == .carbon ? 0.12 : 0.2) }
    /// Under the pointer.
    package var hover: Color { tint(isNight ? 0.12 : 0.11) }
    /// The place you are in.
    package var picked: Color { hasLitEdges ? light.color(0.2) : fill.opacity(isNight ? 0.85 : 1) }
    package var onPicked: Color { hasLitEdges ? words : .white }
    package var pickedIcon: Color { hasLitEdges ? glow : .white }
    /// A quiet button, and how it answers the pointer.
    package func soft(over: Bool = false, down: Bool = false) -> Color { tint((isNight ? 0.12 : 0.1) + (down ? 0.13 : over ? 0.07 : 0)) }
    private func tint(_ amount: Double) -> Color { isNight ? light.color(amount) : fill.opacity(amount) }

    /// The ground with some of the theme's own colour in it.
    private func mixed(_ part: Double) -> Color {
        let base = isNight ? palette.night : palette.day
        // By day the star's light is too pale to colour anything.
        let most = max(light.r, light.g, light.b), least = min(light.r, light.g, light.b)
        func full(_ value: Double) -> Double { isNight || most == least ? value * (isNight ? 1 : 0.6) : 0.25 + 0.7 * (value - least) / (most - least) }
        func mix(_ a: Double, _ b: Double) -> Double { a + (full(b) - a) * part }
        return Light(r: mix(base.r, light.r), g: mix(base.g, light.g), b: mix(base.b, light.b)).color(1)
    }
    package var line: Color { isNight ? .white.opacity(isGlass ? 0.11 : 0.075) : .black.opacity(0.075) }
    private var ink: Color { Color(.sRGB, red: palette.night.r * 0.9, green: palette.night.g * 0.9, blue: palette.night.b * 0.9) }
    package var words: Color { isNight ? .white.opacity(0.95) : ink }
    package var quiet: Color { isNight ? .white.opacity(isGlass ? 0.74 : 0.62) : ink.opacity(isGlass ? 0.76 : 0.66) }
    /// For small labels only.
    package var faint: Color { isNight ? .white.opacity(isGlass ? 0.6 : 0.48) : ink.opacity(isGlass ? 0.64 : 0.55) }

    /// The star's colour, strong enough to read on this ground.
    package var glow: Color { tone(light) }
    package var good: Color { tone(.mint) }
    package var warn: Color { tone(.amber) }
    package var bad: Color { tone(.coral) }

    /// The orb the star lives in by day: bright in the middle, deep at its edge.
    package var orb: [Color] { [deep(light, 0.36), deep(light, 0.2), deep(light, 0.075)] }

    /// Midnight by night is the original look: its edges catch the star's light.
    package var hasLitEdges: Bool { palette == .midnight && isNight }

    /// Behind a white knob: the same hue, deep enough for white.
    package var fill: Color { deep(light, 0.27) }

    package func tone(_ light: Light) -> Color { isNight ? light.color(1) : deep(light, 0.17) }

    private func deep(_ light: Light, _ limit: Double) -> Color {
        let one = deepened(light, limit)
        return Color(.sRGB, red: one.r, green: one.g, blue: one.b)
    }

    private func deepened(_ light: Light, _ limit: Double) -> Light {
        // By day the same hue, full and dark enough to read on white.
        let most = max(light.r, light.g, light.b), least = min(light.r, light.g, light.b)
        let fade = most == least ? 0 : max(0.26, least / most - (1 - least / most) * 0.8)
        func part(_ value: Double) -> Double { most == least ? 0.9 : fade + (value - least) / (most - least) * (1 - fade) }
        var (r, g, b) = (part(light.r), part(light.g), part(light.b))
        while 0.2126 * pow(r, 2.2) + 0.7152 * pow(g, 2.2) + 0.0722 * pow(b, 2.2) > limit { r *= 0.97; g *= 0.97; b *= 0.97 }
        return Light(r: r, g: g, b: b)
    }

    package var edge: LinearGradient {
        LinearGradient(stops: [.init(color: hasLitEdges ? light.color(0.34) : line, location: 0), .init(color: line, location: 0.28), .init(color: line, location: 1)], startPoint: .top, endPoint: .bottom)
    }

    /// Words on a button filled with the star's colour.
    package var onGlow: Color { isNight ? Color(.sRGB, red: 0.02, green: 0.04, blue: 0.08) : .white }
}

/// The colour themes. Amber, green and red are left out, because there they mean something.
public enum Palette: String, Codable, CaseIterable, Identifiable, Sendable {
    case midnight, carbon, lavender, purple, indigo, ocean, rose, sand
    public var id: Self { self }
    package var name: String { rawValue.capitalized }

    public var light: Light {
        switch self {
        case .midnight: .ice
        case .carbon: .silver
        case .lavender: Light(r: 0.80, g: 0.74, b: 1.00)
        case .purple: Light(r: 0.78, g: 0.52, b: 1.00)
        case .indigo: Light(r: 0.54, g: 0.60, b: 1.00)
        case .ocean: Light(r: 0.42, g: 0.87, b: 0.93)
        case .rose: .rose
        case .sand: Light(r: 0.95, g: 0.86, b: 0.73)
        }
    }

    /// The ground by night.
    package var night: Light {
        switch self {
        case .midnight: Light(r: 0.031, g: 0.043, b: 0.074)
        case .carbon: Light(r: 0.066, g: 0.066, b: 0.070)
        case .lavender: Light(r: 0.105, g: 0.095, b: 0.155)
        case .purple: Light(r: 0.080, g: 0.036, b: 0.135)
        case .indigo: Light(r: 0.038, g: 0.042, b: 0.135)
        case .ocean: Light(r: 0.018, g: 0.066, b: 0.086)
        case .rose: Light(r: 0.102, g: 0.046, b: 0.072)
        case .sand: Light(r: 0.088, g: 0.076, b: 0.062)
        }
    }

    /// And by day.
    package var day: Light {
        switch self {
        case .midnight: Light(r: 0.945, g: 0.957, b: 0.976)
        case .carbon: Light(r: 0.945, g: 0.945, b: 0.950)
        case .lavender: Light(r: 0.918, g: 0.896, b: 0.985)
        case .purple: Light(r: 0.936, g: 0.882, b: 0.988)
        case .indigo: Light(r: 0.886, g: 0.900, b: 0.992)
        case .ocean: Light(r: 0.868, g: 0.945, b: 0.960)
        case .rose: Light(r: 0.985, g: 0.902, b: 0.930)
        case .sand: Light(r: 0.960, g: 0.930, b: 0.884)
        }
    }
}

// Written out, because the short form needs Xcode.
private struct ThemeKey: EnvironmentKey { static let defaultValue = Theme() }

extension EnvironmentValues {
    package var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

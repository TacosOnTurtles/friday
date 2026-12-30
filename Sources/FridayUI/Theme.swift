import StarUI
import SwiftUI

/// Friday's look: a colour, by night or by day, solid or of glass. The star is the light in the room.
public struct Theme: Equatable, Sendable {
    public var palette: Palette
    public var isNight: Bool
    /// What is behind the window shows through.
    public var isGlass: Bool

    public init(_ palette: Palette = .midnight, isNight: Bool = true, isGlass: Bool = false) { (self.palette, self.isNight, self.isGlass) = (palette, isNight, isGlass) }

    public var light: Light { palette.light }

    // MARK: Colours

    var ground: Color { (isNight ? palette.night : palette.day).color(1) }
    /// The ground on glass. The desktop shines through, but the theme decides the colour: a brown desktop must not make Midnight brown.
    var glassGround: Color { glass.tint.color(glass.cover) }
    /// The colour on the glass, and how much of the desktop it covers.
    var glass: (tint: Light, cover: Double) {
        let base = isNight ? palette.night : palette.day, part = isNight ? 0.2 : 0.14
        // Midnight's star is icy, which turns green over a warm desktop. Its night is navy.
        let own = isNight && palette == .midnight ? Light(r: 0.16, g: 0.36, b: 0.86) : deepened(light, 0.27)
        return (Light(r: base.r + (own.r - base.r) * part, g: base.g + (own.g - base.g) * part, b: base.b + (own.b - base.b) * part), isNight ? 0.84 : 0.82)
    }
    /// The colour of the ground, a little nearer to you.
    func raised(_ by: Double) -> Color {
        let base = isNight ? palette.night : palette.day
        func up(_ value: Double) -> Double { value + (1 - value) * by }
        return Light(r: up(base.r), g: up(base.g), b: up(base.b)).color(1)
    }
    var card: Color { isNight ? .white.opacity(isGlass ? 0.075 : 0.05) : .white.opacity(isGlass ? 0.55 : 0.9) }
    var well: Color { isNight ? .black.opacity(0.22) : .black.opacity(0.055) }

    // The three places where a theme shows its colour: the sidebar, what you point at, and what is picked.
    // The page itself stays calm, so that words are easy to read.

    /// Midnight by night keeps its original sidebar.
    var side: Color { isNight ? (hasLitEdges ? raised(0.045) : mixed(palette == .carbon ? 0.09 : 0.17)) : mixed(palette == .carbon ? 0.12 : 0.2) }
    /// Under the pointer.
    var hover: Color { tint(isNight ? 0.12 : 0.11) }
    /// The place you are in.
    var picked: Color { hasLitEdges ? light.color(0.2) : fill.opacity(isNight ? 0.85 : 1) }
    var onPicked: Color { hasLitEdges ? words : .white }
    var pickedIcon: Color { hasLitEdges ? glow : .white }
    /// A quiet button, and how it answers the pointer.
    func soft(over: Bool = false, down: Bool = false) -> Color { tint((isNight ? 0.12 : 0.1) + (down ? 0.13 : over ? 0.07 : 0)) }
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
    var line: Color { isNight ? .white.opacity(isGlass ? 0.11 : 0.075) : .black.opacity(0.075) }
    private var ink: Color { Color(.sRGB, red: palette.night.r * 0.9, green: palette.night.g * 0.9, blue: palette.night.b * 0.9) }
    var words: Color { isNight ? .white.opacity(0.95) : ink }
    var quiet: Color { isNight ? .white.opacity(isGlass ? 0.74 : 0.62) : ink.opacity(isGlass ? 0.76 : 0.66) }
    /// For small labels only.
    var faint: Color { isNight ? .white.opacity(isGlass ? 0.6 : 0.48) : ink.opacity(isGlass ? 0.64 : 0.55) }

    /// The star's colour, strong enough to read on this ground.
    var glow: Color { tone(light) }
    var good: Color { tone(.mint) }
    var warn: Color { tone(.amber) }
    var bad: Color { tone(.coral) }

    /// The orb the star lives in by day: bright in the middle, deep at its edge.
    var orb: [Color] { [deep(light, 0.36), deep(light, 0.2), deep(light, 0.075)] }

    /// Midnight by night is the original look: its edges catch the star's light.
    var hasLitEdges: Bool { palette == .midnight && isNight }

    /// Behind a white knob: the same hue, deep enough for white.
    var fill: Color { deep(light, 0.27) }

    func tone(_ light: Light) -> Color { isNight ? light.color(1) : deep(light, 0.17) }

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

    var edge: LinearGradient {
        LinearGradient(stops: [.init(color: hasLitEdges ? light.color(0.34) : line, location: 0), .init(color: line, location: 0.28), .init(color: line, location: 1)], startPoint: .top, endPoint: .bottom)
    }

    /// Words on a button filled with the star's colour.
    var onGlow: Color { isNight ? Color(.sRGB, red: 0.02, green: 0.04, blue: 0.08) : .white }
}

/// The colour themes. Amber, green and red are left out, because there they mean something.
public enum Palette: String, Codable, CaseIterable, Identifiable, Sendable {
    case midnight, carbon, lavender, purple, indigo, ocean, rose, sand
    public var id: Self { self }
    var name: String { rawValue.capitalized }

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
    var night: Light {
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
    var day: Light {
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
    var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

// MARK: Type

extension EnvironmentValues {
    /// A big window or the whole screen: things may be bigger and stand side by side.
    var isWide: Bool {
        get { self[WideKey.self] }
        set { self[WideKey.self] = newValue }
    }
}
private struct WideKey: EnvironmentKey { static let defaultValue = false }

extension Font {
    static let display = Font.system(size: 24, weight: .semibold)
    static let pageTitle = Font.system(size: 19, weight: .semibold)
    static let rowTitle = Font.system(size: 13, weight: .medium)
    static let note = Font.system(size: 11.5)
    static let label = Font.system(size: 11, weight: .semibold)
}

// MARK: The room

/// The ground of every window, with the star's light falling on it from above.
struct Room: View {
    @Environment(\.theme) private var theme
    /// Where the light comes from, and how much of it there is.
    var from = UnitPoint(x: 0.5, y: 0)
    var strength = 1.0

    var body: some View {
        (theme.isGlass ? theme.glassGround : theme.ground)
            .overlay {
                GeometryReader { space in
                    let reach = max(space.size.width, space.size.height)
                    RadialGradient(
                        stops: [
                            .init(color: theme.light.color((theme.isNight ? 0.20 : 0.30) * strength), location: 0),
                            .init(color: theme.light.color((theme.isNight ? 0.065 : 0.12) * strength), location: 0.35),
                            .init(color: theme.light.color(0), location: 1),
                        ], center: from, startRadius: 0, endRadius: reach * 0.8)
                }
            }
            .ignoresSafeArea()
    }
}

/// For pictures of a window outside the screen: there the Mac shows no desktop through it, so this stands in.
@MainActor public enum Desktop { public static var standIn: Color? }

/// The desktop behind the window, blurred by the Mac itself.
struct Behind: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .underWindowBackground
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }
    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

/// Something that floats above the page: the sidebar, the box you type in.
private struct Floating: ViewModifier {
    @Environment(\.theme) private var theme
    let radius: Double
    var isSide = false

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        if theme.isGlass, #available(macOS 26, *) {
            // The Mac takes the tint out of glass in a window you aren't using, so the sidebar has its colour on top.
            content.background { if isSide { shape.fill(theme.side.opacity(theme.isNight ? 0.78 : 0.72)) } }
                .glassEffect(.regular.tint(theme.ground.opacity(theme.isNight ? 0.5 : 0.2)), in: shape)
        } else {
            content
                .background { if theme.isGlass { shape.fill(.ultraThinMaterial); if isSide { shape.fill(theme.side.opacity(0.7)) } } else { shape.fill(isSide ? theme.side : theme.isNight ? theme.raised(0.045) : theme.raised(0.75)) } }
                .overlay { shape.strokeBorder(theme.edge, lineWidth: theme.isNight ? 1 : 0.5) }
                .shadow(color: .black.opacity(theme.isNight ? 0.28 : 0.08), radius: 14, y: 5)
        }
    }
}

extension View {
    func floating(_ radius: Double, isSide: Bool = false) -> some View { modifier(Floating(radius: radius, isSide: isSide)) }

    /// A quiet sheet that carries rows.
    func sheet(_ theme: Theme, _ radius: Double = 13) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(theme.card, in: shape).overlay { shape.strokeBorder(theme.edge, lineWidth: theme.hasLitEdges ? 1 : 0.5) }
    }
}

struct Card<Content: View>: View {
    @Environment(\.theme) private var theme
    var padding = 0.0
    @ViewBuilder var content: Content

    var body: some View { content.padding(padding).frame(maxWidth: .infinity, alignment: .leading).sheet(theme) }
}

/// A named group of rows in one card.
struct Part<Content: View>: View {
    @Environment(\.theme) private var theme
    let name: String
    var note: String?
    @ViewBuilder var content: Content

    init(_ name: String, note: String? = nil, @ViewBuilder content: () -> Content) {
        (self.name, self.note, self.content) = (name, note, content())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(name).font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.quiet).padding(.leading, 4).accessibilityAddTraits(.isHeader)
            Card {
                VStack(spacing: 0) {
                    Group(subviews: content) { rows in
                        ForEach(rows) { row in
                            row
                            if row.id != rows.last?.id { Hairline() }
                        }
                    }
                }
            }
            if let note { Text(note).font(.note).foregroundStyle(theme.faint).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4) }
        }
        .layoutValue(key: Columns.IsCard.self, value: true)
    }
}

struct Hairline: View {
    @Environment(\.theme) private var theme
    var body: some View { theme.line.frame(height: 0.5).padding(.horizontal, 14) }
}

/// What it is on the left, how it is set on the right.
struct Row<Control: View>: View {
    @Environment(\.theme) private var theme
    let title: String
    var note: String?
    @ViewBuilder var control: Control

    init(_ title: String, _ note: String? = nil, @ViewBuilder control: () -> Control) {
        (self.title, self.note, self.control) = (title, note, control())
    }

    var body: some View {
        HStack(alignment: .center, spacing: 20) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.rowTitle).foregroundStyle(theme.words)
                if let note { Text(note).font(.note).foregroundStyle(theme.quiet).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 0)
            control
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .frame(minHeight: 40)
    }
}

struct SwitchRow: View {
    @Environment(\.theme) private var theme
    let title: String
    var note: String?
    @Binding var isOn: Bool

    init(_ title: String, _ note: String? = nil, isOn: Binding<Bool>) { (self.title, self.note, _isOn) = (title, note, isOn) }

    var body: some View {
        Row(title, note) {
            Toggle(title, isOn: $isOn).labelsHidden().toggleStyle(StarSwitch())
        }
    }
}

/// The Mac's own switch, in the theme's colour.
struct StarSwitch: ToggleStyle {
    @Environment(\.theme) private var theme
    func makeBody(configuration: Configuration) -> some View {
        Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.switch).tint(theme.fill)
    }
}

// MARK: Buttons

/// The one main button of a screen.
struct GlowButton: ButtonStyle {
    @Environment(\.theme) private var theme
    @Environment(\.isEnabled) private var isEnabled
    var tone: Color?
    var small = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: small ? 12 : 13, weight: .semibold))
            .foregroundStyle(theme.onGlow)
            .padding(.horizontal, small ? 12 : 17)
            .frame(height: small ? 24 : 31)
            .background((tone ?? theme.glow).opacity(configuration.isPressed ? 0.82 : 1), in: .capsule)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .opacity(isEnabled ? 1 : 0.4)
            .contentShape(.capsule)
    }
}

struct SoftButton: ButtonStyle {
    @Environment(\.theme) private var theme
    @Environment(\.isEnabled) private var isEnabled
    var small = true
    var tone: Color?
    @State private var over = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: small ? 12 : 13, weight: .medium))
            .foregroundStyle(tone ?? theme.words)
            .padding(.horizontal, small ? 11 : 17)
            .frame(height: small ? 24 : 31)
            .background(theme.soft(over: over, down: configuration.isPressed), in: .capsule)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .opacity(isEnabled ? 1 : 0.4)
            .contentShape(.capsule)
            .onHover { over = $0 }
    }
}

/// A few choices side by side.
struct Choice<Value: Hashable>: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var calm
    let options: [(Value, String)]
    @Binding var value: Value
    @Namespace private var space

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.0) { option, name in
                Button { value = option } label: {
                    Text(name).font(.system(size: 12, weight: .medium)).foregroundStyle(value == option ? theme.words : theme.quiet)
                        .padding(.horizontal, 10).frame(height: 21)
                        .background {
                            if value == option {
                                Capsule().fill(theme.isNight ? theme.light.color(0.24) : .white).shadow(color: .black.opacity(0.14), radius: 2, y: 1).matchedGeometryEffect(id: "it", in: space)
                            }
                        }
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(value == option ? .isSelected : [])
            }
        }
        .padding(2)
        .background(theme.well, in: .capsule)
        .animation(calm ? nil : .spring(duration: 0.28, bounce: 0), value: value)
    }
}

/// A menu that looks like the rest.
struct Pick<Value: Hashable>: View {
    @Environment(\.theme) private var theme
    let options: [(Value, String)]
    @Binding var value: Value
    @State private var over = false

    var body: some View {
        Menu {
            Picker("", selection: $value) { ForEach(options, id: \.0) { Text($0.1).tag($0.0) } }.pickerStyle(.inline).labelsHidden()
        } label: {
            HStack(spacing: 7) {
                Text(options.first { $0.0 == value }?.1 ?? "Choose")
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .semibold)).foregroundStyle(theme.faint)
            }
            .font(.system(size: 12, weight: .medium)).foregroundStyle(theme.words)
            .padding(.horizontal, 10).frame(height: 24)
            .background(theme.soft(over: over), in: .capsule)
            .onHover { over = $0 }
        }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
    }
}

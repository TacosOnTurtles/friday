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
    /// The colour of the ground, a little nearer to you.
    func raised(_ by: Double) -> Color {
        let base = isNight ? palette.night : palette.day
        func up(_ value: Double) -> Double { value + (1 - value) * by }
        return Light(r: up(base.r), g: up(base.g), b: up(base.b)).color(1)
    }
    var card: Color { isNight ? .white.opacity(isGlass ? 0.075 : 0.05) : .white.opacity(isGlass ? 0.55 : 0.9) }
    var well: Color { isNight ? .black.opacity(0.22) : .black.opacity(0.055) }
    var hover: Color { isNight ? .white.opacity(0.06) : .black.opacity(0.04) }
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
    var hasLitEdges: Bool { palette == .midnight && isNight && !isGlass }

    /// Behind a white knob: the same hue, deep enough for white.
    var fill: Color { deep(light, 0.27) }

    func tone(_ light: Light) -> Color { isNight ? light.color(1) : deep(light, 0.17) }

    private func deep(_ light: Light, _ limit: Double) -> Color {
        // By day the same hue, full and dark enough to read on white.
        let most = max(light.r, light.g, light.b), least = min(light.r, light.g, light.b)
        let fade = most == least ? 0 : max(0, least / most - (1 - least / most) * 0.8)
        func part(_ value: Double) -> Double { most == least ? 0.9 : fade + (value - least) / (most - least) * (1 - fade) }
        var (r, g, b) = (part(light.r), part(light.g), part(light.b))
        while 0.2126 * pow(r, 2.2) + 0.7152 * pow(g, 2.2) + 0.0722 * pow(b, 2.2) > limit { r *= 0.97; g *= 0.97; b *= 0.97 }
        return Color(.sRGB, red: r, green: g, blue: b)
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
        case .lavender: Light(r: 0.938, g: 0.922, b: 0.985)
        case .purple: Light(r: 0.948, g: 0.912, b: 0.988)
        case .indigo: Light(r: 0.918, g: 0.926, b: 0.990)
        case .ocean: Light(r: 0.905, g: 0.957, b: 0.968)
        case .rose: Light(r: 0.985, g: 0.930, b: 0.950)
        case .sand: Light(r: 0.966, g: 0.948, b: 0.920)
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

extension Font {
    static let display = Font.system(size: 30, weight: .semibold)
    static let pageTitle = Font.system(size: 24, weight: .semibold)
    static let rowTitle = Font.system(size: 13.5, weight: .medium)
    static let note = Font.system(size: 12)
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
        theme.ground.opacity(theme.isGlass ? (theme.isNight ? 0.45 : 0.5) : 1)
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

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        if theme.isGlass, #available(macOS 26, *) {
            content.glassEffect(.regular.tint(theme.ground.opacity(theme.isNight ? 0.5 : 0.2)), in: shape)
        } else {
            content
                .background { if theme.isGlass { shape.fill(.ultraThinMaterial) } else { shape.fill(theme.isNight ? theme.raised(0.045) : theme.raised(0.75)) } }
                .overlay { shape.strokeBorder(theme.edge, lineWidth: theme.isNight ? 1 : 0.5) }
                .shadow(color: .black.opacity(theme.isNight ? 0.28 : 0.08), radius: 14, y: 5)
        }
    }
}

extension View {
    func floating(_ radius: Double) -> some View { modifier(Floating(radius: radius)) }

    /// A quiet sheet that carries rows.
    func sheet(_ theme: Theme, _ radius: Double = 16) -> some View {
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
        VStack(alignment: .leading, spacing: 9) {
            Text(name).font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.quiet).padding(.leading, 4).accessibilityAddTraits(.isHeader)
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
    }
}

struct Hairline: View {
    @Environment(\.theme) private var theme
    var body: some View { theme.line.frame(height: 0.5).padding(.horizontal, 16) }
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
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(minHeight: 48)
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
            .font(.system(size: small ? 12.5 : 13.5, weight: .semibold))
            .foregroundStyle(theme.onGlow)
            .padding(.horizontal, small ? 14 : 20)
            .frame(height: small ? 28 : 36)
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
            .font(.system(size: small ? 12.5 : 13.5, weight: .medium))
            .foregroundStyle(tone ?? theme.words)
            .padding(.horizontal, small ? 13 : 20)
            .frame(height: small ? 28 : 36)
            .background(theme.isNight ? .white.opacity(configuration.isPressed ? 0.17 : over ? 0.13 : 0.085) : .black.opacity(configuration.isPressed ? 0.12 : over ? 0.085 : 0.055), in: .capsule)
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
                    Text(name).font(.system(size: 12.5, weight: .medium)).foregroundStyle(value == option ? theme.words : theme.quiet)
                        .padding(.horizontal, 12).frame(height: 24)
                        .background {
                            if value == option {
                                Capsule().fill(theme.isNight ? .white.opacity(0.14) : .white).shadow(color: .black.opacity(0.14), radius: 2, y: 1).matchedGeometryEffect(id: "it", in: space)
                            }
                        }
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(value == option ? .isSelected : [])
            }
        }
        .padding(3)
        .background(theme.well, in: .capsule)
        .animation(calm ? nil : .spring(duration: 0.28, bounce: 0), value: value)
    }
}

/// A menu that looks like the rest.
struct Pick<Value: Hashable>: View {
    @Environment(\.theme) private var theme
    let options: [(Value, String)]
    @Binding var value: Value

    var body: some View {
        Menu {
            Picker("", selection: $value) { ForEach(options, id: \.0) { Text($0.1).tag($0.0) } }.pickerStyle(.inline).labelsHidden()
        } label: {
            HStack(spacing: 7) {
                Text(options.first { $0.0 == value }?.1 ?? "Choose")
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .semibold)).foregroundStyle(theme.faint)
            }
            .font(.system(size: 12.5, weight: .medium)).foregroundStyle(theme.words)
            .padding(.horizontal, 12).frame(height: 28)
            .background(theme.isNight ? .white.opacity(0.085) : .black.opacity(0.055), in: .capsule)
        }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
    }
}

import StarUI
import SwiftUI

/// Friday's look. The star is the only light in the room: everything else is dark glass or paper that catches it.
public struct Theme: Equatable, Sendable {
    public var light: Light
    public var isNight: Bool

    public init(light: Light = .ice, isNight: Bool = true) { (self.light, self.isNight) = (light, isNight) }

    // MARK: Colours

    var ground: Color { isNight ? Color(.sRGB, red: 0.031, green: 0.043, blue: 0.074) : Color(.sRGB, red: 0.945, green: 0.957, blue: 0.976) }
    var side: Color { isNight ? Color(.sRGB, red: 0.043, green: 0.058, blue: 0.096).opacity(0.72) : .white.opacity(0.5) }
    var card: Color { isNight ? .white.opacity(0.045) : .white.opacity(0.86) }
    var well: Color { isNight ? .black.opacity(0.24) : Color(.sRGB, red: 0.90, green: 0.92, blue: 0.95) }
    var box: Color { isNight ? Color(.sRGB, red: 0.082, green: 0.104, blue: 0.150) : .white }
    var hover: Color { isNight ? .white.opacity(0.06) : .black.opacity(0.045) }
    var line: Color { isNight ? .white.opacity(0.07) : .black.opacity(0.07) }
    var words: Color { isNight ? .white.opacity(0.95) : Color(.sRGB, red: 0.06, green: 0.08, blue: 0.13) }
    var quiet: Color { isNight ? .white.opacity(0.62) : Color(.sRGB, red: 0.06, green: 0.08, blue: 0.13).opacity(0.64) }
    /// For small labels only.
    var faint: Color { isNight ? .white.opacity(0.46) : Color(.sRGB, red: 0.06, green: 0.08, blue: 0.13).opacity(0.52) }

    /// The star's colour, strong enough to read on this ground.
    var glow: Color { tone(light) }
    var good: Color { tone(.mint) }
    var warn: Color { tone(.amber) }
    var bad: Color { tone(.coral) }

    func tone(_ light: Light) -> Color {
        guard !isNight else { return light.color(1) }
        // By day the same hue, full and dark enough to read on white.
        let most = max(light.r, light.g, light.b), least = min(light.r, light.g, light.b)
        let fade = most == least ? 0 : max(0, least / most - (1 - least / most) * 0.8)
        func part(_ value: Double) -> Double { most == least ? 0.9 : fade + (value - least) / (most - least) * (1 - fade) }
        var (r, g, b) = (part(light.r), part(light.g), part(light.b))
        while 0.2126 * pow(r, 2.2) + 0.7152 * pow(g, 2.2) + 0.0722 * pow(b, 2.2) > 0.17 { r *= 0.97; g *= 0.97; b *= 0.97 }
        return Color(.sRGB, red: r, green: g, blue: b)
    }

    /// Words on a button filled with the star's colour.
    var onGlow: Color { isNight ? Color(.sRGB, red: 0.02, green: 0.04, blue: 0.08) : .white }
}

/// The colours the star can have.
public enum StarColor: String, Codable, CaseIterable, Identifiable, Sendable {
    case ice, violet, rose, silver
    public var id: Self { self }
    public var light: Light {
        switch self {
        case .ice: .ice
        case .violet: .violet
        case .rose: .rose
        case .silver: .silver
        }
    }
    var name: String { rawValue.capitalized }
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
        theme.ground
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

/// A card. Its upper edge catches the star's light.
struct Card<Content: View>: View {
    @Environment(\.theme) private var theme
    var padding = 0.0
    @ViewBuilder var content: Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.card, in: shape)
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        stops: [
                            .init(color: theme.isNight ? theme.light.color(0.34) : .white, location: 0),
                            .init(color: theme.line, location: 0.28), .init(color: theme.line, location: 1),
                        ], startPoint: .top, endPoint: .bottom), lineWidth: 1)
            }
            .shadow(color: .black.opacity(theme.isNight ? 0.22 : 0.06), radius: theme.isNight ? 14 : 10, y: 5)
    }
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
    var body: some View { theme.line.frame(height: 1).padding(.leading, 16) }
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

/// A switch whose knob lights up.
struct StarSwitch: ToggleStyle {
    @Environment(\.theme) private var theme
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var calm

    func makeBody(configuration: Configuration) -> some View {
        let on = configuration.isOn
        Button { configuration.isOn.toggle() } label: {
            Capsule()
                .fill(on ? AnyShapeStyle(theme.glow.opacity(theme.isNight ? 0.9 : 1)) : AnyShapeStyle(theme.isNight ? .white.opacity(0.14) : .black.opacity(0.14)))
                .frame(width: 38, height: 22)
                .overlay(alignment: on ? .trailing : .leading) {
                    Circle().fill(on && theme.isNight ? theme.onGlow : .white)
                        .shadow(color: .black.opacity(0.25), radius: 1.5, y: 1)
                        .overlay { if on { Star().fill(theme.isNight ? theme.glow : theme.glow).padding(4) } }
                        .padding(2.5)
                }
                .shadow(color: on && theme.isNight ? theme.light.color(0.4) : .clear, radius: 6)
                .contentShape(Capsule().inset(by: -5))
        }
        .buttonStyle(.plain)
        .animation(calm ? nil : .spring(duration: 0.26, bounce: 0), value: on)
        .opacity(isEnabled ? 1 : 0.4)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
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
            .overlay { RoundedRectangle(cornerRadius: small ? 14 : 18).strokeBorder(.white.opacity(theme.isNight ? 0.35 : 0.2), lineWidth: 0.5) }
            .shadow(color: (tone ?? theme.glow).opacity(theme.isNight ? 0.35 : 0.22), radius: 10, y: 3)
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

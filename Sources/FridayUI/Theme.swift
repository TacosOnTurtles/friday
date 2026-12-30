import StarUI
import SwiftUI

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

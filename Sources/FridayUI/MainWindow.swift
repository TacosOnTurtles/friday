import StarUI
import SwiftUI

/// Friday's one window: places on the left, and what you picked on the right.
public struct MainWindow: View {
    @Bindable var model: AppModel
    @State private var isWide = false
    @Environment(\.colorScheme) private var system
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.accessibilityReduceTransparency) private var solid

    public init(_ model: AppModel) { self.model = model }

    public var body: some View {
        let theme = model.theme(system, solid: solid)
        ZStack {
            if model.isSetUp {
                Room(from: model.page == .home ? UnitPoint(x: 0.61, y: 0.2) : UnitPoint(x: 0.61, y: -0.1), strength: model.page == .home ? 1.15 : 0.7)
                SkyView(sky(theme)).allowsHitTesting(false).accessibilityHidden(true)
                HStack(spacing: 0) {
                    Sidebar(model: model)
                    ZStack { page.id(model.page).transition(.opacity) }.frame(maxWidth: .infinity, maxHeight: .infinity)
                        .animation(calm ? nil : .easeOut(duration: 0.18), value: model.page)
                }
            } else {
                Welcome(model: model).transition(.opacity)
            }
        }
        .coordinateSpace(.named("window"))
        .animation(calm ? nil : .easeOut(duration: 0.3), value: model.isSetUp)
        .frame(minWidth: 720, minHeight: 500)
        .background { if theme.isGlass { if let desktop = Desktop.standIn { desktop } else { Behind() } } else { theme.ground } }
        .onGeometryChange(for: Bool.self) { $0.size.width >= 1180 } action: { isWide = $0 }
        .environment(\.isWide, isWide)
        .environment(\.theme, theme)
        .environment(\.colorScheme, theme.isNight ? .dark : .light)
        .foregroundStyle(theme.words)
        .tint(theme.glow)
        .ignoresSafeArea()
    }

    private func sky(_ theme: Theme) -> Sky {
        var sky = Sky(center: model.page == .home ? model.starPlace : nil, starSize: model.starSize, light: model.bar.light(theme.light), isNight: theme.isNight)
        sky.energy = model.voice > 0.05 ? 1 : model.isBusy ? 0.5 : 0
        sky.burst = model.burst
        sky.flies = model.settings.sparks
        sky.weather = model.settings.weather.weather
        sky.isCalm = calm
        return sky
    }

    @ViewBuilder private var page: some View {
        switch model.page {
        case .home: Home(model: model)
        case .learned: LearnedPage(model: model)
        case .activity: ActivityPage(model: model)
        case .usage: UsagePage(model: model)
        case .general: GeneralPage(model: model)
        case .voice: VoicePage(model: model)
        case .brain: BrainPage(model: model)
        case .iPhone: PhonePage(model: model)
        case .safety: SafetyPage(model: model)
        case .privacy: PrivacyPage(model: model)
        case .shortcuts: ShortcutsPage(model: model)
        case .about: AboutPage(model: model)
        }
    }
}

private struct Sidebar: View {
    @Environment(\.theme) private var theme
    @Environment(\.isWide) private var isWide
    let model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach([Page.home, .learned, .activity, .usage]) { place($0) }
            Text("Settings").font(.label).foregroundStyle(theme.faint).padding(.leading, 10).padding(.top, 14).padding(.bottom, 3).accessibilityAddTraits(.isHeader)
            ForEach([Page.general, .voice, .brain, .iPhone, .safety, .privacy, .shortcuts, .about]) { place($0) }
            Spacer()
            status
        }
        .padding(.horizontal, 8)
        // Room for the window's three buttons.
        .padding(.top, model.isFullScreen ? 14 : 44)
        .padding(.bottom, 11)
        .frame(width: isWide ? 224 : 180)
        .floating(16, isSide: true)
        .padding(8)
    }

    private func place(_ page: Page) -> some View {
        SidebarItem(page: page, isHere: model.page == page, needsYou: page == .safety && model.permissions[.accessibility] == false) { model.page = page }
    }

    /// Always answers: is it listening to me?
    private var status: some View {
        let listens = model.settings.heyFriday && model.permissions[.microphone] == true
        return HStack(spacing: 6) {
            Star().fill(listens ? theme.glow : theme.faint).frame(width: 10, height: 10)
            Text(listens ? "Listening for \u{201C}Hey Friday\u{201D}" : "Not listening").font(.system(size: isWide ? 12 : 10.5)).foregroundStyle(theme.quiet).lineLimit(1)
        }
        .padding(.leading, 9)
        .accessibilityElement(children: .combine)
    }
}

private struct SidebarItem: View {
    @Environment(\.theme) private var theme
    @Environment(\.isWide) private var isWide
    let page: Page
    let isHere: Bool
    let needsYou: Bool
    let go: () -> Void
    @State private var over = false

    var body: some View {
        Button(action: go) {
            HStack(spacing: 8) {
                Group {
                    if page == .home { Star().frame(width: isWide ? 15 : 13, height: isWide ? 15 : 13) } else { Image(systemName: page.icon).font(.system(size: isWide ? 14 : 12, weight: .medium)) }
                }
                .frame(width: 18)
                .foregroundStyle(isHere ? theme.pickedIcon : over ? theme.glow : theme.quiet)
                Text(page.name).font(.system(size: isWide ? 14 : 12.5, weight: isHere ? .semibold : .medium)).foregroundStyle(isHere ? theme.onPicked : theme.words.opacity(over ? 1 : 0.85))
                Spacer(minLength: 0)
                if needsYou { Circle().fill(theme.warn).frame(width: 7, height: 7).accessibilityLabel("Needs you") }
            }
            .padding(.horizontal, 8)
            .frame(height: isWide ? 32 : 26)
            .background(isHere ? theme.picked : over ? theme.hover : .clear, in: .rect(cornerRadius: 8, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { over = $0 }
        .animation(.easeOut(duration: 0.12), value: over)
        .accessibilityAddTraits(isHere ? .isSelected : [])
    }
}

/// A page with a name and rows of cards. Its name fades away as you scroll.
struct Scroller<Content: View>: View {
    @Environment(\.theme) private var theme
    @Environment(\.isWide) private var isWide
    let name: String
    var about: String?
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(name).font(isWide ? .system(size: 28, weight: .semibold) : .pageTitle).tracking(-0.4).accessibilityAddTraits(.isHeader)
                    if let about { Text(about).font(.system(size: isWide ? 14 : 12.5)).foregroundStyle(theme.quiet).fixedSize(horizontal: false, vertical: true) }
                }
                .padding(.leading, 4)
                Columns(count: isWide ? 2 : 1) { content }
            }
            .frame(maxWidth: isWide ? 1060 : 560)
            .padding(.horizontal, 26)
            .padding(.top, 38)
            .padding(.bottom, 30)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.automatic)
        .mask {
            VStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 34)
                Color.black
            }
        }
    }
}

/// Shown where there is nothing yet, so no screen is ever blank.
struct Nothing: View {
    @Environment(\.theme) private var theme
    let title: String, about: String

    var body: some View {
        VStack(spacing: 10) {
            LivingStar(light: theme.light, size: 88).background { if !theme.isNight { NightPatch(size: 74) } }
            Text(title).font(.system(size: 14.5, weight: .semibold))
            Text(about).font(.system(size: 12.5)).foregroundStyle(theme.quiet).multilineTextAlignment(.center).frame(maxWidth: 340)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}

/// A star can't shine by day, so there it lives in a small glass orb.
struct NightPatch: View {
    @Environment(\.theme) private var theme
    let size: Double

    var body: some View {
        Circle()
            .fill(RadialGradient(colors: theme.orb, center: UnitPoint(x: 0.5, y: 0.46), startRadius: 0, endRadius: size * 0.54))
            // The daylight on top of the glass.
            .overlay(alignment: .top) {
                Ellipse().fill(LinearGradient(colors: [.white.opacity(0.42), .white.opacity(0)], startPoint: .top, endPoint: .bottom)).frame(width: size * 0.72, height: size * 0.4).padding(.top, size * 0.025).blur(radius: size * 0.018)
            }
            .overlay { Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.75), .white.opacity(0.08), .white.opacity(0.4)], startPoint: .top, endPoint: .bottom), lineWidth: 1) }
            .frame(width: size, height: size)
            .shadow(color: theme.glow.opacity(0.35), radius: size * 0.15, y: size * 0.09)
    }
}

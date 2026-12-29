import StarUI
import SwiftUI

/// Friday's one window: places on the left, and what you picked on the right.
public struct MainWindow: View {
    @Bindable var model: AppModel
    @Environment(\.colorScheme) private var system
    @Environment(\.accessibilityReduceMotion) private var calm

    public init(_ model: AppModel) { self.model = model }

    public var body: some View {
        let theme = model.theme(system)
        ZStack {
            if model.isSetUp {
                HStack(spacing: 0) {
                    Sidebar(model: model)
                    ZStack {
                        Room(from: model.page == .home ? UnitPoint(x: 0.5, y: 0.2) : UnitPoint(x: 0.5, y: -0.1), strength: model.page == .home ? 1.15 : 0.7)
                        page.id(model.page).transition(.opacity)
                    }
                    .animation(calm ? nil : .easeOut(duration: 0.18), value: model.page)
                }
            } else {
                Welcome(model: model).transition(.opacity)
            }
        }
        .animation(calm ? nil : .easeOut(duration: 0.3), value: model.isSetUp)
        .frame(minWidth: 860, minHeight: 600)
        .background(theme.ground)
        .environment(\.theme, theme)
        .environment(\.colorScheme, theme.isNight ? .dark : .light)
        .foregroundStyle(theme.words)
        .tint(theme.glow)
        .ignoresSafeArea()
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
        case .safety: SafetyPage(model: model)
        case .privacy: PrivacyPage(model: model)
        case .shortcuts: ShortcutsPage(model: model)
        case .about: AboutPage(model: model)
        }
    }
}

private struct Sidebar: View {
    @Environment(\.theme) private var theme
    let model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach([Page.home, .learned, .activity, .usage]) { place($0) }
            Text("Settings").font(.label).foregroundStyle(theme.faint).padding(.leading, 12).padding(.top, 20).padding(.bottom, 4).accessibilityAddTraits(.isHeader)
            ForEach([Page.general, .voice, .brain, .safety, .privacy, .shortcuts, .about]) { place($0) }
            Spacer()
            status
        }
        .padding(.horizontal, 10)
        // Room for the window's three buttons.
        .padding(.top, 52)
        .padding(.bottom, 12)
        .frame(width: 208)
        .background { theme.side.background(.ultraThinMaterial) }
        .overlay(alignment: .trailing) { theme.line.frame(width: 1) }
    }

    private func place(_ page: Page) -> some View {
        SidebarItem(page: page, isHere: model.page == page, needsYou: page == .safety && model.permissions[.accessibility] == false) { model.page = page }
    }

    /// Always answers: is it listening to me?
    private var status: some View {
        let listens = model.settings.heyFriday && model.permissions[.microphone] == true
        return HStack(spacing: 8) {
            Star().fill(listens ? theme.glow : theme.faint).frame(width: 11, height: 11)
            Text(listens ? "Listening for \u{201C}Hey Friday\u{201D}" : "Not listening").font(.system(size: 11.5)).foregroundStyle(theme.quiet)
        }
        .padding(.leading, 12)
        .accessibilityElement(children: .combine)
    }
}

private struct SidebarItem: View {
    @Environment(\.theme) private var theme
    let page: Page
    let isHere: Bool
    let needsYou: Bool
    let go: () -> Void
    @State private var over = false

    var body: some View {
        Button(action: go) {
            HStack(spacing: 10) {
                Group {
                    if page == .home { Star().frame(width: 15, height: 15) } else { Image(systemName: page.icon).font(.system(size: 13, weight: .medium)) }
                }
                .frame(width: 18)
                .foregroundStyle(isHere ? theme.glow : theme.quiet)
                Text(page.name).font(.system(size: 13, weight: isHere ? .semibold : .medium)).foregroundStyle(isHere ? theme.words : theme.words.opacity(0.8))
                Spacer(minLength: 0)
                if needsYou { Circle().fill(theme.warn).frame(width: 7, height: 7).accessibilityLabel("Needs you") }
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(isHere ? AnyShapeStyle(theme.isNight ? .white.opacity(0.09) : .white.opacity(0.95)) : AnyShapeStyle(over ? theme.hover : .clear), in: .rect(cornerRadius: 9, style: .continuous))
            .shadow(color: isHere && !theme.isNight ? .black.opacity(0.07) : .clear, radius: 3, y: 1)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { over = $0 }
        .accessibilityAddTraits(isHere ? .isSelected : [])
    }
}

/// A page with a name and rows of cards. Its name fades away as you scroll.
struct Scroller<Content: View>: View {
    @Environment(\.theme) private var theme
    let name: String
    var about: String?
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(name).font(.pageTitle).tracking(-0.4).accessibilityAddTraits(.isHeader)
                    if let about { Text(about).font(.system(size: 13.5)).foregroundStyle(theme.quiet).fixedSize(horizontal: false, vertical: true) }
                }
                .padding(.leading, 4)
                content
            }
            .frame(maxWidth: 620)
            .padding(.horizontal, 32)
            .padding(.top, 48)
            .padding(.bottom, 40)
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
            LivingStar(light: theme.light, size: 110).background { if !theme.isNight { NightPatch(size: 110) } }
            Text(title).font(.system(size: 16, weight: .semibold))
            Text(about).font(.system(size: 13)).foregroundStyle(theme.quiet).multilineTextAlignment(.center).frame(maxWidth: 340)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}

/// A star can't shine by day, so there it gets a small round window into the night.
struct NightPatch: View {
    @Environment(\.theme) private var theme
    let size: Double

    var body: some View {
        Circle()
            .fill(RadialGradient(
                colors: [Color(.sRGB, red: 0.13, green: 0.20, blue: 0.36), Color(.sRGB, red: 0.045, green: 0.07, blue: 0.14)], center: .center, startRadius: 0, endRadius: size / 2))
            .overlay { Circle().strokeBorder(.white.opacity(0.7), lineWidth: 1) }
            .shadow(color: theme.glow.opacity(0.28), radius: size * 0.16, y: size * 0.07)
    }
}

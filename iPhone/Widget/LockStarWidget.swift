import ActivityKit
import StarUI
import SwiftUI
import WidgetKit

/// The star on the Lock Screen while Friday listens, and in the Dynamic Island of iPhones that have one.
struct LockStarWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: StarActivity.self) { context in
            Pill(glance: Self.now(context), turns: context.state.turns)
                .padding(.horizontal, 18).padding(.vertical, 14)
                .activityBackgroundTint(Color(red: 0.035, green: 0.05, blue: 0.085).opacity(0.72))
                .activitySystemActionForegroundColor(.white)
                .widgetURL(Self.link(Self.now(context)))
        } dynamicIsland: { context in
            let glance = Self.now(context), turns = context.state.turns
            return DynamicIsland {
                DynamicIslandExpandedRegion(.center) { Pill(glance: glance, turns: turns) }
            } compactLeading: { SmallStar(glance: glance, turns: turns, size: 15) } compactTrailing: { Text(glance.short).font(.caption2.weight(.semibold)).foregroundStyle(glance.light.color(1)).lineLimit(1) } minimal: { SmallStar(glance: glance, turns: turns, size: 15) }
                .widgetURL(Self.link(glance)).keylineTint(glance.light.color(1))
        }
    }

    /// Friday says that it is alive once a minute. If that stops, it can't hear you.
    private static func now(_ context: ActivityViewContext<StarActivity>) -> StarGlance { context.isStale ? .deaf : context.state.glance }
    /// At rest a tap starts to listen. Otherwise it only opens Friday.
    private static func link(_ glance: StarGlance) -> URL? { URL(string: glance == .ready ? "friday://listen" : "friday://open") }
}

private struct Pill: View {
    let glance: StarGlance, turns: Int

    var body: some View {
        HStack(spacing: 14) {
            SmallStar(glance: glance, turns: turns, size: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(glance.title).font(.headline).foregroundStyle(.white)
                Text(glance.hint).font(.subheadline).foregroundStyle(.white.opacity(0.72))
            }
            .lineLimit(1).minimumScaleFactor(0.8).id(glance).transition(.push(from: .bottom).combined(with: .opacity))
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The star with its light. iOS moves it from one state to the next, and lets nothing move in between.
private struct SmallStar: View {
    let glance: StarGlance, turns: Int, size: Double
    private var isAwake: Bool { [.listening, .thinking, .working].contains(glance) }

    var body: some View {
        Star().fill(.white.opacity(glance == .deaf ? 0.5 : 1)).frame(width: size, height: size)
            .rotationEffect(.degrees(90 * Double(turns))).scaleEffect(isAwake ? 1.12 : 0.92)
            .background { RadialGradient(colors: [glance.light.color(glance == .deaf ? 0.25 : 0.85), glance.light.color(0)], center: .center, startRadius: 0, endRadius: size * 0.72).frame(width: size * 1.5, height: size * 1.5).scaleEffect(isAwake ? 1 : 0.85) }
            // iOS cuts off what is outside.
            .frame(width: size * 1.5, height: size * 1.5)
            .animation(.spring(duration: 0.6, bounce: 0.2), value: turns)
            .accessibilityHidden(true)
    }
}

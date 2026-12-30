import ActivityKit
import StarUI
import SwiftUI
import WidgetKit

/// The star on the Lock Screen while Friday listens, over other apps while it works, and in the Dynamic Island of iPhones that have one.
struct LockStarWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: StarActivity.self) { context in
            let glance = Self.now(context)
            GlancePill(glance, words: Self.words(context), turns: context.state.turns, form: .card)
                .activityBackgroundTint(GlancePill.night)
                .activitySystemActionForegroundColor(.white)
                .widgetURL(Self.link(glance))
        } dynamicIsland: { context in
            let glance = Self.now(context), turns = context.state.turns
            return DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) { GlancePill(glance, words: Self.words(context), turns: turns, form: .island) }
            } compactLeading: { GlanceStar(glance: glance, turns: turns, size: 15) } compactTrailing: { Text(glance.short).font(.caption2.weight(.semibold)).foregroundStyle(glance.light.color(1)).lineLimit(1) } minimal: { GlanceStar(glance: glance, turns: turns, size: 15) }
                .widgetURL(Self.link(glance)).keylineTint(glance.light.color(1))
        }
        .contentMarginsDisabled()
    }

    /// Friday says that it is alive once a minute. If that stops, it can't hear you.
    private static func now(_ context: ActivityViewContext<StarActivity>) -> StarGlance { context.isStale ? .deaf : context.state.glance }
    private static func words(_ context: ActivityViewContext<StarActivity>) -> String? { context.isStale ? nil : context.state.words }
    /// At rest a tap starts to listen. Otherwise it only opens Friday.
    private static func link(_ glance: StarGlance) -> URL? { URL(string: glance == .ready ? "friday://listen" : "friday://open") }
}

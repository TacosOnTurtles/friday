import SwiftUI

/// A star can't shine by day, so there it lives in a small glass orb.
package struct NightPatch: View {
    @Environment(\.theme) private var theme
    let size: Double

    package init(size: Double) { self.size = size }

    package var body: some View {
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

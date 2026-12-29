import StarUI
import SwiftUI

/// Friday's icon: its star in a small piece of night, on the grid of Mac icons.
public struct IconArt: View {
    public init() {}

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: 185, style: .continuous)
        ZStack {
            shape.fill(LinearGradient(colors: [Color(.sRGB, red: 0.12, green: 0.19, blue: 0.36), Color(.sRGB, red: 0.03, green: 0.045, blue: 0.095)], startPoint: .top, endPoint: .bottom))
            shape.fill(RadialGradient(
                stops: [.init(color: Light.ice.color(0.62), location: 0), .init(color: Light.ice.color(0.2), location: 0.42), .init(color: .clear, location: 1)], center: .center, startRadius: 0, endRadius: 400))
            // Even here, unlike the living star: an icon is seen small.
            Canvas { all, size in
                all.translateBy(x: size.width / 2, y: size.height / 2)
                all.blendMode = .plusLighter
                for place in 0..<32 {
                    let angle = (Double(place) + 0.5) / 32 * 2 * .pi
                    // Longest between the star's points, where there is room.
                    let length = 215 + 120 * pow(abs(sin(2 * angle)), 1.5) + (place.isMultiple(of: 2) ? 26 : 0)
                    let end = CGPoint(x: cos(angle) * length, y: sin(angle) * length)
                    let side = CGPoint(x: -sin(angle) * 7, y: cos(angle) * 7)
                    var ray = Path()
                    ray.move(to: CGPoint(x: side.x, y: side.y))
                    ray.addLine(to: end)
                    ray.addLine(to: CGPoint(x: -side.x, y: -side.y))
                    ray.closeSubpath()
                    all.fill(ray, with: .linearGradient(Gradient(colors: [.white.opacity(0.95), Light.ice.color(0.65), Light.ice.color(0.05)]), startPoint: .zero, endPoint: end))
                }
            }
            Star().fill(.white).frame(width: 440, height: 440).shadow(color: Light.ice.color(0.9), radius: 44)
        }
        .frame(width: 824, height: 824)
        .clipShape(shape)
        .overlay { shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.42), .white.opacity(0.05), .white.opacity(0.1)], startPoint: .top, endPoint: .bottom), lineWidth: 5) }
        .shadow(color: .black.opacity(0.32), radius: 18, y: 12)
        .frame(width: 1024, height: 1024)
    }
}

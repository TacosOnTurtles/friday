import SwiftUI

/// Friday's star: four points, with sides that curve in.
public struct Star: Shape {
    public init() {}

    public func path(in rect: CGRect) -> Path {
        func at(_ x: Double, _ y: Double) -> CGPoint {
            CGPoint(x: rect.minX + x / 34 * rect.width, y: rect.minY + y / 34 * rect.height)
        }
        var path = Path()
        path.move(to: at(0, 17))
        path.addQuadCurve(to: at(17, 1), control: at(15.4, 15.6))
        path.addQuadCurve(to: at(34, 17), control: at(18.6, 15.6))
        path.addQuadCurve(to: at(17, 33), control: at(18.6, 18.4))
        path.addQuadCurve(to: at(0, 17), control: at(15.4, 18.4))
        path.closeSubpath()
        return path
    }

    static func path(center: CGPoint, width: Double, height: Double) -> Path {
        Star().path(in: CGRect(x: center.x - width / 2, y: center.y - height / 2, width: width, height: height))
    }
}

/// The colour of the star's light.
public struct Light: Equatable, Sendable {
    public var r, g, b: Double

    public init(r: Double, g: Double, b: Double) { (self.r, self.g, self.b) = (r, g, b) }

    public static let ice = Light(r: 0.55, g: 0.80, b: 1.00)
    public static let amber = Light(r: 1.00, g: 0.76, b: 0.38)
    public static let mint = Light(r: 0.42, g: 0.95, b: 0.70)
    public static let coral = Light(r: 1.00, g: 0.47, b: 0.42)

    public static let violet = Light(r: 0.72, g: 0.66, b: 1.00)
    public static let rose = Light(r: 1.00, g: 0.62, b: 0.78)
    public static let silver = Light(r: 0.86, g: 0.89, b: 0.95)

    public func color(_ alpha: Double) -> Color { Color(.sRGB, red: r, green: g, blue: b, opacity: min(1, max(0, alpha))) }
}

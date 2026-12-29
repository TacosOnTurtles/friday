import CoreImage
import StarUI
import SwiftUI

/// A made-up desktop to put behind the bar in pictures and videos.
struct Backdrop: View {
    var light = false
    static let size = CGSize(width: 960, height: 540)

    var body: some View {
        ZStack {
            LinearGradient(
                colors: light
                    ? [Color(red: 0.80, green: 0.87, blue: 0.91), Color(red: 0.95, green: 0.90, blue: 0.84)]
                    : [Color(red: 0.07, green: 0.13, blue: 0.20), Color(red: 0.20, green: 0.25, blue: 0.31), Color(red: 0.58, green: 0.40, blue: 0.31)],
                startPoint: .top, endPoint: .bottom)
            page.offset(x: -190, y: 34)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .clipped()
    }

    /// Half of the bar lies over a window, the other half over the wallpaper.
    private var page: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 7) {
                ForEach([Color.red, .yellow, .green], id: \.self) { Circle().fill($0.opacity(0.75)).frame(width: 11, height: 11) }
            }
            .padding(.bottom, 14)
            ForEach(0..<17, id: \.self) { i in
                RoundedRectangle(cornerRadius: 3)
                    .fill((light ? Color.black : .white).opacity(i % 6 == 0 ? 0.42 : 0.17))
                    .frame(width: i % 6 == 0 ? 160 : 300 + 80 * abs(sin(Double(i) * 2.7)), height: i % 6 == 0 ? 11 : 8)
            }
        }
        .padding(18)
        .frame(width: 440, height: 440, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 13).fill(light ? Color.white : Color(red: 0.11, green: 0.12, blue: 0.14)))
        .shadow(color: .black.opacity(0.3), radius: 22, y: 10)
    }
}

/// The bar where it will be: at the bottom, in the middle.
struct Scene: View {
    let model: BarModel
    var light = false
    var glass = BarGlass.drawn
    /// The bottom edge of the bar, from the bottom of the screen.
    static let up = 34.0

    private static let softDark = soft(false), softLight = soft(true)

    /// Blurred once, ahead of time: a picture made off the screen doesn't blur it by itself.
    private static func soft(_ light: Bool) -> CGImage {
        let sharp = CIImage(cgImage: Film.picture(Backdrop(light: light), scale: 1)!)
        return CIContext().createCGImage(sharp.clampedToExtent().applyingGaussianBlur(sigma: 16), from: sharp.extent)!
    }

    private func middle(_ y: Double) -> CGPoint { CGPoint(x: Backdrop.size.width / 2, y: y) }

    var body: some View {
        let y = Backdrop.size.height - Self.up + BarView<EmptyView>.below - BarView<EmptyView>.space.height / 2
        ZStack {
            Backdrop(light: light)
            BarView(model, glass: glass, behind: {
                // The part of the desktop that is behind the bar.
                Image(decorative: light ? Self.softLight : Self.softDark, scale: 1).offset(y: -(Backdrop.size.height / 2 - Self.up - model.size.height / 2))
            })
            .position(middle(y))
        }
        .frame(width: Backdrop.size.width, height: Backdrop.size.height)
    }
}

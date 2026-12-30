import StarUI
import Testing
@testable import FridayUI

/// What you see: the theme's colour on glass, with some of the desktop shining through.
private func seen(_ theme: Theme, over desktop: Light) -> Light {
    let (tint, cover) = theme.glass
    func mix(_ a: Double, _ b: Double) -> Double { a * cover + b * (1 - cover) }
    return Light(r: mix(tint.r, desktop.r), g: mix(tint.g, desktop.g), b: mix(tint.b, desktop.b))
}

/// A brown desktop as the Mac blurs it, measured in a real screenshot in which Midnight had turned brown.
private let brown = Light(r: 70 / 255, g: 55 / 255, b: 34 / 255)

@Test func aBrownDesktopDoesNotMakeTheThemesBrown() {
    for palette in [Palette.midnight, .lavender, .purple, .indigo] {
        let page = seen(Theme(palette, isGlass: true), over: brown)
        #expect(page.b > page.r + 0.03 && page.b > page.g + 0.03, "\(palette) isn't blue enough: \(page)")
    }
    let ocean = seen(Theme(.ocean, isGlass: true), over: brown)
    #expect(ocean.g > ocean.r + 0.03 && ocean.b > ocean.r + 0.03)
    let rose = seen(Theme(.rose, isGlass: true), over: brown)
    #expect(rose.r > rose.g + 0.03 && rose.b > rose.g)
}

@Test func theDesktopStillShinesThrough() {
    for palette in Palette.allCases { for night in [true, false] {
        #expect((0.7...0.9).contains(Theme(palette, isNight: night, isGlass: true).glass.cover))
    } }
}

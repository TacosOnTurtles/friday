import CoreGraphics
import Testing

@testable import FridayUI

@Test func cardsFillTheShortestColumn() {
    let high: [Double] = [100, 30, 40, 20]
    let two = Columns.arrange([true, true, true, true], count: 2, gap: 10, width: 210) { place, _ in high[place] }
    #expect(two.spots.map(\.minX) == [0, 110, 110, 110])
    #expect(two.spots.map(\.minY) == [0, 0, 40, 90] && two.spots[0].width == 100 && two.height == 110)
}

@Test func whatIsNoCardGoesAcross() {
    let two = Columns.arrange([true, true, false, true], count: 2, gap: 10, width: 210) { _, _ in 50 }
    #expect(two.spots[2] == CGRect(x: 0, y: 60, width: 210, height: 50))
    #expect(two.spots[3].minX == 0 && two.spots[3].minY == 120)
}

@Test func oneColumnIsAPlainList() {
    let one = Columns.arrange([true, false, true], count: 1, gap: 20, width: 560) { _, _ in 10 }
    #expect(one.spots.map(\.minY) == [0, 30, 60] && one.height == 70)
    #expect(Columns.arrange([], count: 2, gap: 20, width: 560) { _, _ in 10 }.height == 0)
}

import SwiftUI

/// Puts cards side by side where there is room: each goes to the column that is shortest so far.
/// Anything that isn't a card goes across all columns.
struct Columns: Layout {
    var count = 1, gap = 20.0

    struct IsCard: LayoutValueKey { static let defaultValue = false }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 560
        return CGSize(width: width, height: places(subviews, width).height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, spot) in zip(subviews, places(subviews, bounds.width).spots) {
            view.place(at: CGPoint(x: bounds.minX + spot.minX, y: bounds.minY + spot.minY), proposal: ProposedViewSize(width: spot.width, height: nil))
        }
    }

    private func places(_ subviews: Subviews, _ width: Double) -> (spots: [CGRect], height: Double) {
        let cards = subviews.map { $0[IsCard.self] }
        return Self.arrange(cards, count: count, gap: gap, width: width) { subviews[$0].sizeThatFits(ProposedViewSize(width: $1, height: nil)).height }
    }

    /// `height`: how high one is at a width.
    static func arrange(_ cards: [Bool], count: Int, gap: Double, width: Double, height: (Int, Double) -> Double) -> (spots: [CGRect], height: Double) {
        let count = max(1, count), each = (width - gap * Double(count - 1)) / Double(count)
        var ends = [Double](repeating: 0, count: count), spots: [CGRect] = []
        for (place, isCard) in cards.enumerated() {
            let column = isCard ? ends.indices.min { ends[$0] < ends[$1] } ?? 0 : 0
            let y = isCard ? ends[column] : ends.max() ?? 0, wide = isCard ? each : width, high = height(place, wide)
            spots.append(CGRect(x: Double(column) * (each + gap), y: y, width: wide, height: high))
            if isCard { ends[column] = y + high + gap } else { ends = ends.map { _ in y + high + gap } }
        }
        return (spots, max(0, (ends.max() ?? 0) - gap))
    }
}

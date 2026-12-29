import Foundation

/// A value that glides to its target and never overshoots.
///
/// It can be given a new target at any moment and carries on from where it is,
/// at the speed it has. The answer is exact, so slow and fast screens agree.
struct Glide: Equatable {
    var value: Double
    var target: Double
    var speed = 0.0
    /// About how long it takes, in seconds.
    var response: Double

    init(_ value: Double, response: Double = 0.36) {
        self.value = value
        target = value
        self.response = response
    }

    mutating func step(_ time: Double) {
        let w = 2 * Double.pi / response
        let far = value - target
        let push = speed + w * far
        let fade = exp(-w * time)
        value = target + (far + push * time) * fade
        speed = (push - w * (far + push * time)) * fade
        if abs(value - target) < 0.0005, abs(speed) < 0.005 { jump() }
    }

    mutating func jump() {
        value = target
        speed = 0
    }

    mutating func jump(to new: Double) {
        target = new
        jump()
    }
}

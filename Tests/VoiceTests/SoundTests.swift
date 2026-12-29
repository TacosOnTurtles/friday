import Testing

@testable import Voice

@Test func soundSurvivesTheWayThere() {
    let samples: [Float] = [0, 0.5, -0.5, 1, -1, 2]
    let back = floats(pcm(samples))
    #expect(pcm(samples).count == 12 && back.count == 6)
    for (a, b) in zip([0, 0.5, -0.5, 1, -1, 1] as [Float], back) { #expect(abs(a - b) < 0.001) }
    #expect(floats(pcm([]) + [7]).isEmpty)
}

import AppKit
import Testing
import Vision

@testable import MacHands

private func words(in image: CGImage) throws -> String {
    let request = VNRecognizeTextRequest()
    try VNImageRequestHandler(cgImage: image).perform([request])
    return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: " | ")
}

/// A name the app never told us about is still found in the picture, and covered.
@MainActor @Test func privateWordsAreCoveredInThePicture() throws {
    let size = CGSize(width: 400, height: 200)
    let image = NSImage(size: size, flipped: true) { _ in
        NSColor.white.setFill()
        NSRect(origin: .zero, size: size).fill()
        for (text, y) in [("Settings", 20.0), ("Priya Sharma", 70.0), ("Doctor visit", 120.0)] {
            (text as NSString).draw(at: NSPoint(x: 30, y: y), withAttributes: [.font: NSFont.systemFont(ofSize: 24), .foregroundColor: NSColor.black])
        }
        return true
    }
    var rect = NSRect(origin: .zero, size: size)
    let plain = try #require(image.cgImage(forProposedRect: &rect, context: nil, hints: nil))
    #expect(try words(in: plain).contains("Priya"))
    let data = try Picture.cover(plain, size: size, covering: [CGRect(x: 20, y: 115, width: 200, height: 40)], numbering: [1: CGRect(x: 330, y: 20, width: 24, height: 24)]) { $0 == "Settings" }
    let covered = try #require(NSBitmapImageRep(data: data)?.cgImage)
    let left = try words(in: covered)
    #expect(left.contains("Settings") && !left.contains("Priya") && !left.contains("Doctor"), "\(left)")
}

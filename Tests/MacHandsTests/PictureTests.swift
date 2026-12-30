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

/// When you ask her to look, the words stay, but card numbers and password boxes don't.
@MainActor @Test func whatYouAskedAboutStaysAndCardNumbersAreCovered() throws {
    let size = CGSize(width: 600, height: 260)
    let image = NSImage(size: size, flipped: true) { _ in
        NSColor.white.setFill()
        NSRect(origin: .zero, size: size).fill()
        for (text, y) in [("Work email", 20.0), ("4242 4242 4242 4242", 80.0), ("hunter two", 140.0), ("Priya Sharma", 200.0)] {
            (text as NSString).draw(at: NSPoint(x: 30, y: y), withAttributes: [.font: NSFont.systemFont(ofSize: 24), .foregroundColor: NSColor.black])
        }
        return true
    }
    var rect = NSRect(origin: .zero, size: size)
    let plain = try #require(image.cgImage(forProposedRect: &rect, context: nil, hints: nil))
    #expect(try words(in: plain).contains("4242"))
    let data = try Picture.seen(plain, size: size, covering: [CGRect(x: 20, y: 135, width: 250, height: 40)], cursor: CGRect(x: 300, y: 20, width: 200, height: 30), mouse: CGPoint(x: 400, y: 100))
    let left = try words(in: try #require(NSBitmapImageRep(data: data)?.cgImage))
    #expect(left.contains("Work email") && left.contains("Priya") && !left.contains("4242") && !left.contains("hunter"), "\(left)")
    #expect(data.count <= Picture.most)
}

@Test func theWindowInUseIsPickedNotItsBar() {
    let bar = CGRect(x: 0, y: 0, width: 1512, height: 81), page = CGRect(x: 0, y: 0, width: 1512, height: 982), small = CGRect(x: 300, y: 200, width: 500, height: 400)
    #expect(FrontWindow.pick([bar, page], used: page) == 1)
    #expect(FrontWindow.pick([bar, page], used: nil) == 1)
    #expect(FrontWindow.pick([small, page], used: nil) == 0)
    #expect(FrontWindow.pick([small, page], used: page) == 1)
    #expect(FrontWindow.pick([bar], used: nil) == 0 && FrontWindow.pick([], used: nil) == nil)
}

import AppKit
import ScreenCaptureKit
import Vision

extension Node<Element> {
    /// Where photos and drawings are. Small ones are icons.
    func pictures() -> [CGRect] {
        var found: [CGRect] = []
        if role == "AXImage", let frame = try? handle.frame(), frame.width > 48 || frame.height > 48 { found.append(frame) }
        return found + children.flatMap { $0.pictures() }
    }
}

/// One picture of one window, made safe to show to an AI. It is never written to disk.
enum Picture {
    static func take(
        pid: pid_t, frame: CGRect, covering covers: [CGRect], numbering marks: [Int: CGRect], mayShow: @escaping @Sendable (String) -> Bool
    ) async throws -> Data {
        guard CGPreflightScreenCaptureAccess() else {
            throw NothingFound("Some buttons here have no name. I could look at one picture of the window, but the Mac doesn't let me yet: turn on Friday in System Settings > Privacy & Security > Screen Recording")
        }
        let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
        // The window that sits where the app says its window is.
        guard let window = content.windows.first(where: { $0.owningApplication?.processID == pid && abs($0.frame.minX - frame.minX) < 3 && abs($0.frame.width - frame.width) < 3 }) else {
            throw NothingFound("I couldn't take a picture of the window")
        }
        let how = SCStreamConfiguration()
        (how.width, how.height, how.showsCursor) = (Int(frame.width * 2), Int(frame.height * 2), false)
        let image = try await SCScreenshotManager.captureImage(contentFilter: SCContentFilter(desktopIndependentWindow: window), configuration: how)
        let inside = { (rect: CGRect) in rect.offsetBy(dx: -frame.minX, dy: -frame.minY) }
        return try cover(image, size: frame.size, covering: covers.map(inside), numbering: marks.mapValues(inside), mayShow: mayShow)
    }

    struct NothingFound: Error, CustomStringConvertible {
        let description: String
        init(_ description: String) { self.description = description }
    }

    /// Covers what may be private, twice over: what the app says is there, and all words the Mac itself can
    /// read in the picture. Places are in points from the top left.
    static func cover(_ image: CGImage, size: CGSize, covering covers: [CGRect], numbering marks: [Int: CGRect], longest: Double = 1400, cursor: CGRect? = nil, mouse: CGPoint? = nil, mayShow: (String) -> Bool) throws -> Data {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        // If the words can't be found, they can't be covered, so then there is no picture.
        try VNImageRequestHandler(cgImage: image).perform([request])
        var all = covers
        for found in request.results ?? [] where !mayShow(found.topCandidates(1).first?.string ?? "") {
            let box = found.boundingBox
            all.append(CGRect(x: box.minX * size.width, y: (1 - box.maxY) * size.height, width: box.width * size.width, height: box.height * size.height).insetBy(dx: -3, dy: -2))
        }
        let scale = min(1, longest / max(size.width, size.height, 1)) * 2
        guard let context = CGContext(
            data: nil, width: Int(size.width * scale), height: Int(size.height * scale), bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw NothingFound("I couldn't cover the picture") }
        context.scaleBy(x: scale, y: scale)
        context.draw(image, in: CGRect(origin: .zero, size: size))
        func flipped(_ rect: CGRect) -> CGRect { CGRect(x: rect.minX, y: size.height - rect.maxY, width: rect.width, height: rect.height) }
        context.setFillColor(CGColor(gray: 0.5, alpha: 1))
        for rect in all { context.fill(flipped(rect)) }
        for (number, rect) in marks {
            let place = flipped(rect)
            context.setStrokeColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
            context.setLineWidth(1.5)
            context.stroke(place.insetBy(dx: -2, dy: -2))
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: "\(number)", attributes: [.font: NSFont.boldSystemFont(ofSize: 11), .foregroundColor: NSColor.red]))
            context.textPosition = CGPoint(x: place.minX, y: place.maxY + 4)
            CTLineDraw(line, context)
        }
        if let cursor {
            context.setStrokeColor(CGColor(red: 0.1, green: 0.4, blue: 1, alpha: 1))
            context.setLineWidth(3)
            context.stroke(flipped(cursor).insetBy(dx: -4, dy: -4))
        }
        if let mouse {
            context.setStrokeColor(CGColor(red: 1, green: 0.1, blue: 0.6, alpha: 1))
            context.setLineWidth(3)
            context.strokeEllipse(in: flipped(CGRect(x: mouse.x - 13, y: mouse.y - 13, width: 26, height: 26)))
        }
        guard let done = context.makeImage(), let png = NSBitmapImageRep(cgImage: done).representation(using: .png, properties: [:]) else { throw NothingFound("I couldn't cover the picture") }
        return png
    }
}

import AppKit
import StarUI
import SwiftUI

/// Pictures and video, made without showing anything on the screen.
@MainActor
enum Film {
    static func picture(_ view: some View, scale: Double = 2) -> CGImage? {
        let renderer = ImageRenderer(content: view)
        renderer.scale = scale
        return renderer.cgImage
    }

    static func save(_ image: CGImage, to path: String) throws {
        try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    }

    /// Pictures of these moments in the story.
    static func pictures(_ times: [Double], to folder: String, light: Bool, calm: Bool = false, glass: BarGlass = .drawn) throws {
        let model = BarModel()
        model.calm = calm
        var now = 0.0
        for time in times {
            while now < time {
                Story.play(.full, at: now, on: model)
                model.step(1 / 60)
                now += 1 / 60
            }
            guard let image = picture(Scene(model: model, light: light, glass: glass)) else { continue }
            try save(image, to: "\(folder)/\(light ? "light" : "dark")\(calm ? "-calm" : "")-\(String(format: "%05.2f", time)).png")
        }
    }

    /// A picture of the bar as it goes through these states, one second each.
    static func picture(of states: [BarState], voice: Double = 0.4, to path: String, light: Bool) throws {
        let model = BarModel()
        for state in states {
            model.show(state)
            model.voice = voice
            for _ in 0..<60 { model.step(1 / 60) }
        }
        if let image = picture(Scene(model: model, light: light, glass: .drawn)) { try save(image, to: path) }
    }

    /// Writes one part of the video as raw pictures, for ffmpeg to read.
    static func frames(part: Int, of parts: Int, light: Bool) {
        let all = Int(Story.full.length * 60)
        let from = all * part / parts, to = all * (part + 1) / parts
        let model = BarModel()
        let w = Int(Backdrop.size.width) * 2, h = Int(Backdrop.size.height) * 2
        for i in 0..<to {
            Story.play(.full, at: Double(i) / 60, on: model)
            model.step(1 / 60)
            guard i >= from else { continue }
            autoreleasepool {
                guard let image = picture(Scene(model: model, light: light)),
                    let page = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
                else { return }
                page.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
                FileHandle.standardOutput.write(Data(bytes: page.data!, count: w * h * 4))
            }
        }
    }
}

import AppKit
import FridayUI
import StarUI

/// Runs the real app by itself and takes pictures of its own window, for testing while nobody is there.
/// It says yes only to a message in the chat with yourself.
extension FridayApp {
    func tryOut(_ requests: [String], pictures: URL) {
        Task {
            model.isSetUp = true
            @MainActor func snap(_ name: String) {
                // Exactly what is on the screen. A program may look at its own windows without a permission.
                typealias Take = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
                guard let window, let place = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage") else { return }
                guard let image = unsafeBitCast(place, to: Take.self)(.null, 8, UInt32(window.windowNumber), 1)?.takeRetainedValue() else { return }
                try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: pictures.appending(path: "real-\(name).png"))
            }
            try? await Task.sleep(for: .seconds(1.5))
            snap("start")
            for (place, words) in requests.enumerated() where words != "unseen" {
                if words == "phone" {
                    // Waits for an iPhone, or one in the simulator, for a minute and a half.
                    print(phone.tryOut() ?? "no line")
                    let end = Date.now.addingTimeInterval(90)
                    var count = model.history.count
                    while Date.now < end {
                        if model.history.count > count, let last = model.history.last { count = model.history.count; print("\(last.ending): \(last.said) → \(last.words)") }
                        try? await Task.sleep(for: .milliseconds(200))
                    }
                    continue
                }
                if words == "say" {
                    let began = Date()
                    model.act.testVoice(model.settings.voice)
                    while model.playing != nil { try? await Task.sleep(for: .milliseconds(100)) }
                    print("spoke in \(Date().timeIntervalSince(began)) s, trouble: \(model.speechTrouble ?? "none")")
                    continue
                }
                if words == "speech" {
                    let began = Date()
                    model.act.getSpeech()
                    while let part = model.speechReady, part < 1 { try? await Task.sleep(for: .milliseconds(200)) }
                    print("ears and voice \(String(describing: model.speechReady)) in \(Int(Date().timeIntervalSince(began))) s, trouble: \(model.speechTrouble ?? "none")")
                    continue
                }
                if let page = Page(rawValue: words) {
                    model.page = page
                    try? await Task.sleep(for: .seconds(0.8))
                    snap(words)
                    continue
                }
                let count = model.history.count
                model.act.ask(words)
                var seen = BarState.hidden, isAsked = false
                while isWorking {
                    if model.bar != seen {
                        seen = model.bar
                        print("  \(seen)")
                        snap("\(place)-working")
                    }
                    if let question = model.question, !isAsked {
                        isAsked = true
                        try? await Task.sleep(for: .seconds(1))
                        snap("\(place)-asking")
                        let isMine = question.who?.hasSuffix("(You)") == true
                        print("  asked: \(question.who ?? "") | \(question.what ?? question.description) → \(isMine ? "yes" : "no")")
                        model.act.answer(isMine)
                    }
                    if let missing = model.missing {
                        print("  missing: \(missing)")
                        model.act.stop()
                    }
                    try? await Task.sleep(for: .milliseconds(60))
                }
                try? await Task.sleep(for: .seconds(0.7))
                snap("\(place)-end")
                if model.history.count > count, let last = model.history.last { print("\(last.ending) in \(last.seconds.formatted(.number.precision(.fractionLength(1)))) s\(last.usedAI ? "" : ", no AI"): \(last.said) → \(last.words)") } else { print("nothing happened: \(model.bar)") }
                try? await Task.sleep(for: .seconds(1))
            }
            NSApp.terminate(nil)
        }
    }
}

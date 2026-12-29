import AppKit
import FridayCore
import FridayUI
import StarUI
import SwiftUI

// Draws every screen, with made-up content, into .build/shots. Nothing is shown on the screen.
let folder = URL(filePath: ".build/shots")
try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
let app = NSApplication.shared
app.setActivationPolicy(.prohibited)

@MainActor func made(_ night: Bool) -> AppModel {
    var settings = Settings()
    settings.look = night ? .night : .day
    settings.brain = "claude"
    let model = AppModel(settings)
    model.permissions = [.accessibility: true, .microphone: true, .screen: false]
    let said: [(String, String, String, Entry.Ending, String, Double, Bool)] = [
        ("What is 48 times 12", "Calculator", "576", .done, "48 times 12 is 576", 2.1, false), ("In Reminders, add milk", "Reminders", "", .done, "Added the reminder milk", 4.4, true),
        ("WhatsApp myself: buy bread", "WhatsApp", "", .done, "Sent to yourself", 6.2, true), ("Tell Alex I'm late on WhatsApp", "WhatsApp", "", .stopped, "I see two chats called Alex", 3.0, true),
        ("Make a note: call the bank", "Notes", "", .done, "The note is written", 1.9, false),
    ]
    model.history = said.enumerated().map { place, one in
        var entry = Entry(said: one.0, app: one.1, ending: one.3, words: one.4, seconds: one.5, usedAI: one.6)
        entry.date = .now.addingTimeInterval(Double(place - said.count) * 5400)
        return entry
    }
    model.learned = [.init(id: "1", words: "make a note: ___", app: "Notes"), .init(id: "2", words: "what is ___", app: "Calculator"), .init(id: "3", words: "in Reminders, add ___", app: "Reminders"), .init(id: "4", words: "in Clock, show the stopwatch", app: "Clock")]
    model.spending = (0..<14).map { day in
        var spent = Spent(day: Calendar.current.date(byAdding: .day, value: day - 13, to: Calendar.current.startOfDay(for: .now))!, brain: "Claude, your key")
        spent.calls = [3, 5, 0, 2, 8, 12, 4, 6, 9, 1, 0, 7, 11, 6][day]; spent.tokensIn = spent.calls * 2100; spent.tokensOut = spent.calls * 160; spent.dollars = Double(spent.calls) * 0.012
        return spent
    }
    model.planUse = PlanUse(fiveHours: .init(used: 0.34, resets: .now.addingTimeInterval(7900)), week: .init(used: 0.76, resets: .now.addingTimeInterval(200_000)), asOf: .now.addingTimeInterval(-240))
    model.services = [
        .init(id: "claude", name: "Claude", about: "Anthropic, with your own key", job: .brain, sends: "Your words and the names of buttons go to Anthropic.", needsKey: true, hasKey: true),
        .init(id: "openai", name: "OpenAI", about: "With your own key", job: .brain, sends: "Your words and the names of buttons go to OpenAI.", needsKey: true, hasKey: false),
        .init(id: "google", name: "Google Gemini", about: "With your own key", job: .brain, sends: "Your words and the names of buttons go to Google.", needsKey: true, hasKey: false),
        .init(id: "elevenLabs", name: "ElevenLabs", about: "Lifelike voices, with your own key", job: .voice, sends: "What Friday says goes to ElevenLabs.", needsKey: true, hasKey: false),
    ]
    model.voices = [("af_heart", "Heart", "Warm, American"), ("af_bella", "Bella", "Bright, American"), ("am_michael", "Michael", "Calm, American"), ("am_fenrir", "Fenrir", "Deep, American"), ("bf_emma", "Emma", "Clear, British"), ("bm_george", "George", "Steady, British")]
    model.speechReady = 1
    model.playing = nil
    return model
}

@MainActor func shoot(_ view: some View, _ name: String, _ size: CGSize, night: Bool) {
    let host = NSHostingView(rootView: view)
    host.frame = CGRect(origin: .zero, size: size)
    let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.appearance = NSAppearance(named: night ? .darkAqua : .aqua)
    window.contentView = host
    host.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: .now + 0.5)
    guard let map = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
    map.size = size
    host.cacheDisplay(in: host.bounds, to: map)
    try? map.representation(using: .png, properties: [:])?.write(to: folder.appending(path: "\(name)-\(night ? "night" : "day").png"))
}

if CommandLine.arguments.contains("change") {
    // Going from one page to another, as you do, must show the new one.
    let model = made(true)
    let host = NSHostingView(rootView: MainWindow(model))
    host.frame = CGRect(x: 0, y: 0, width: 960, height: 680)
    let window = NSWindow(contentRect: host.frame, styleMask: CommandLine.arguments.contains("titled") ? [.titled, .closable, .resizable, .fullSizeContentView] : [.borderless], backing: .buffered, defer: false)
    window.titlebarAppearsTransparent = true
    window.contentView = host
    if CommandLine.arguments.contains("front") { window.alphaValue = 0.01; window.ignoresMouseEvents = true; window.orderBack(nil) }
    RunLoop.main.run(until: .now + 0.5)
    model.page = .voice
    RunLoop.main.run(until: .now + 1)
    if CommandLine.arguments.contains("own") {
        // What the Mac really puts on the screen. A program may look at its own windows.
        typealias Take = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        let take = unsafeBitCast(dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage"), to: Take.self)
        if let image = take(.null, 8, UInt32(window.windowNumber), 1)?.takeRetainedValue() {
            try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: folder.appending(path: "change.png"))
            print(image.width, image.height)
        } else { print("no picture") }
        exit(0)
    }
    let map = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
    host.cacheDisplay(in: host.bounds, to: map)
    try? map.representation(using: .png, properties: [:])?.write(to: folder.appending(path: "change.png"))
    exit(0)
}
let only = CommandLine.arguments.dropFirst()
if only.first == "icon" {
    // At 512 points twice as sharp: 1024 pixels.
    shoot(IconArt().scaleEffect(0.5).frame(width: 512, height: 512), "icon", CGSize(width: 512, height: 512), night: true)
    exit(0)
}
let size = CGSize(width: 960, height: 680)
for night in [true, false] {
    for page in Page.allCases where only.isEmpty || only.contains(page.rawValue) {
        let model = made(night)
        model.page = page
        // Long pages are drawn whole.
        shoot(MainWindow(model), page.rawValue, [.voice, .safety, .general].contains(page) ? CGSize(width: 960, height: 1080) : size, night: night)
    }
    if only.isEmpty || only.contains("working") {
        let model = made(night)
        model.bar = .working("Typing the message", proven: 2, of: 4)
        model.said = "Tell Maya on WhatsApp I'll be late"
        model.steps = [.init(id: 1, words: "Opened WhatsApp", seconds: 0.8), .init(id: 2, words: "Opened Maya", seconds: 1.1)]
        model.next = "Typing the message"
        shoot(MainWindow(model), "working", size, night: night)
        model.bar = .asking("Send this to Maya?", message: "I'll be late", yes: "Send")
        model.steps.append(.init(id: 3, words: "Typed in Message", seconds: 0.4))
        var question = Question(risk: .send, description: "")
        (question.who, question.what) = ("Maya", "I'll be ten minutes late")
        model.question = question
        shoot(MainWindow(model), "asking", size, night: night)
    }
    if only.isEmpty || only.contains("welcome") {
        let model = made(night)
        model.isSetUp = false
        shoot(MainWindow(model), "welcome", size, night: night)
    }
    if only.isEmpty || only.contains("menu") { shoot(MenuPanel(made(night), open: { _ in }, quit: {}), "menu", CGSize(width: 340, height: 330), night: night) }
}
exit(0)

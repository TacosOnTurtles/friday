import CoreGraphics
import Foundation
import Synchronization

/// Set once, from anywhere. Every press and every few letters look at it first.
public final class StopSignal: Sendable {
    private let reason = Mutex<String?>(nil)

    public init() {}

    public var why: String? { reason.withLock { $0 } }
    public func stop(_ why: String) { reason.withLock { $0 = $0 ?? why } }
    func check() throws { if why != nil { throw CancellationError() } }
}

/// Decides, from the keyboard and mouse, whether you want Friday to stop.
struct Takeover {
    /// Two presses of Esc within this time.
    static let escGap = 0.6
    /// A bumped desk moves the mouse a little. Taking it moves it more.
    static let mouseSlack = 15.0

    private var lastEsc: Double?
    private var escWasDown: Bool
    private var start: CGPoint

    init(mouse: CGPoint, escIsDown: Bool = false) {
        start = mouse
        escWasDown = escIsDown
    }

    mutating func why(at time: Double, escIsDown: Bool, mouse: CGPoint, buttonIsDown: Bool) -> String? {
        defer { escWasDown = escIsDown }
        if escIsDown, !escWasDown {
            if let lastEsc, time - lastEsc <= Self.escGap { return "you pressed Esc twice" }
            lastEsc = time
        }
        if buttonIsDown { return "you clicked the mouse" }
        if hypot(mouse.x - start.x, mouse.y - start.y) > Self.mouseSlack { return "you moved the mouse" }
        return nil
    }
}

/// Watches your keyboard and mouse while Friday works. It looks only at Esc,
/// the mouse buttons and where the mouse is, never at what you type.
public final class UserWatch: Sendable {
    private let signal: StopSignal
    private let onStop: @Sendable () -> Void
    private let state = Mutex<(paused: Bool, over: Bool, takeover: Takeover)>((false, false, Takeover(mouse: UserWatch.mouse, escIsDown: UserWatch.escIsDown)))

    public init(_ signal: StopSignal, onStop: @escaping @Sendable () -> Void) {
        self.signal = signal
        self.onStop = onStop
    }

    public func start() {
        Thread.detachNewThread { [self] in
            while look() { usleep(5000) }
        }
    }

    public func end() { state.withLock { $0.over = true } }

    /// While Friday asks you something, you need your mouse and keyboard.
    public func pause() { state.withLock { $0.paused = true } }
    public func goOn() {
        state.withLock {
            $0.takeover = Takeover(mouse: Self.mouse, escIsDown: Self.escIsDown)
            $0.paused = false
        }
    }

    /// False when there is nothing left to watch for.
    private func look() -> Bool {
        let why: String? = state.withLock {
            guard !$0.paused, !$0.over else { return nil }
            return $0.takeover.why(
                at: ProcessInfo.processInfo.systemUptime, escIsDown: Self.escIsDown, mouse: Self.mouse,
                buttonIsDown: CGEventSource.buttonState(.hidSystemState, button: .left) || CGEventSource.buttonState(.hidSystemState, button: .right))
        }
        if let why {
            signal.stop(why)
            onStop()
            return false
        }
        return !state.withLock { $0.over }
    }

    private static var escIsDown: Bool { CGEventSource.keyState(.hidSystemState, key: 53) }
    private static var mouse: CGPoint { CGEvent(source: nil)?.location ?? .zero }
}

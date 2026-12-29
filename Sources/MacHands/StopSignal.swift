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
    static let escGap = 1.0
    /// A bumped desk moves the mouse a little. Taking it moves it more.
    static let mouseSlack = 15.0

    private var lastEsc: Double?
    var start: CGPoint

    init(mouse: CGPoint) { start = mouse }

    mutating func pressedEsc(at time: Double) -> String? {
        if let lastEsc, time - lastEsc <= Self.escGap { return "you pressed Esc twice" }
        lastEsc = time
        return nil
    }

    func why(mouse: CGPoint, buttonIsDown: Bool) -> String? {
        if buttonIsDown { return "you clicked the mouse" }
        if hypot(mouse.x - start.x, mouse.y - start.y) > Self.mouseSlack { return "you moved the mouse" }
        return nil
    }
}

/// Watches your keyboard and mouse from the start of a command to its end.
///
/// The Mac tells it about every key press, but it looks only at whether the key is
/// Esc, and keeps nothing. It can't block or change a key.
public final class UserWatch: Sendable {
    private struct State {
        var mouseIsYours = false
        var over = false
        /// Until then, moving the mouse isn't taking it. A click is.
        var graceEnds: Double?
        var takeover = Takeover(mouse: UserWatch.mouse)
    }

    private let signal: StopSignal
    private let onStop: @Sendable () -> Void
    private let onFirstEsc: @Sendable () -> Void
    private let state = Mutex(State())

    public init(_ signal: StopSignal, onFirstEsc: @escaping @Sendable () -> Void = {}, onStop: @escaping @Sendable () -> Void) {
        self.signal = signal
        self.onFirstEsc = onFirstEsc
        self.onStop = onStop
    }

    /// False if the Mac won't let it see Esc. Then nothing may start.
    public func start() -> Bool {
        let ready = DispatchSemaphore(value: 0)
        let works = Mutex(false)
        Thread.detachNewThread { [self] in
            guard let tap = makeTap() else {
                ready.signal()
                return
            }
            works.withLock { $0 = true }
            ready.signal()
            while !state.withLock({ $0.over }) {
                // Hears key presses for a moment, then looks at the mouse.
                CFRunLoopRunInMode(.defaultMode, 0.01, false)
                if !CGEvent.tapIsEnabled(tap: tap) {
                    // The Mac turns it off if Friday was slow. No watching means no working.
                    CGEvent.tapEnable(tap: tap, enable: true)
                    if !CGEvent.tapIsEnabled(tap: tap) { stop("I could no longer see the Esc key") }
                }
                lookAtMouse()
            }
            CFMachPortInvalidate(tap)
        }
        ready.wait()
        return works.withLock { $0 }
    }

    public func end() { state.withLock { $0.over = true } }

    /// While Friday asks you something, you need your mouse. Esc twice still stops it.
    public func giveMouse() { state.withLock { $0.mouseIsYours = true } }
    public func takeMouse(grace: Double = 0) {
        state.withLock {
            $0.graceEnds = grace > 0 ? ProcessInfo.processInfo.systemUptime + grace : nil
            $0.takeover.start = Self.mouse
            $0.mouseIsYours = false
        }
    }

    private func makeTap() -> CFMachPort? {
        let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly,
            eventsOfInterest: CGEventMask(1) << CGEventType.keyDown.rawValue,
            callback: { _, type, event, watch in
                if type == .keyDown, let watch, event.getIntegerValueField(.keyboardEventKeycode) == 53,
                    // Holding it down is one press.
                    event.getIntegerValueField(.keyboardEventAutorepeat) == 0
                {
                    Unmanaged<UserWatch>.fromOpaque(watch).takeUnretainedValue().pressedEsc()
                }
                return Unmanaged.passUnretained(event)
            }, userInfo: Unmanaged.passUnretained(self).toOpaque())
        guard let tap, let source = CFMachPortCreateRunLoopSource(nil, tap, 0) else { return nil }
        CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .defaultMode)
        CGEvent.tapEnable(tap: tap, enable: true)
        // Without permission the Mac can give one that hears nothing.
        guard CGEvent.tapIsEnabled(tap: tap) else {
            CFMachPortInvalidate(tap)
            return nil
        }
        return tap
    }

    private func pressedEsc() {
        let why = state.withLock { $0.over ? nil : $0.takeover.pressedEsc(at: ProcessInfo.processInfo.systemUptime) }
        if let why { stop(why) } else { onFirstEsc() }
    }

    private func lookAtMouse() {
        let button = CGEventSource.buttonState(.hidSystemState, button: .left) || CGEventSource.buttonState(.hidSystemState, button: .right)
        let why = state.withLock { state -> String? in
            guard !state.mouseIsYours, !state.over else { return nil }
            if let ends = state.graceEnds {
                state.takeover.start = Self.mouse
                if ProcessInfo.processInfo.systemUptime >= ends { state.graceEnds = nil }
            }
            return state.takeover.why(mouse: Self.mouse, buttonIsDown: button)
        }
        if let why { stop(why) }
    }

    private func stop(_ why: String) {
        guard signal.why == nil else { return }
        signal.stop(why)
        onStop()
    }

    private static var mouse: CGPoint { CGEvent(source: nil)?.location ?? .zero }
}

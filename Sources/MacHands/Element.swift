import ApplicationServices

/// One thing in a real window: a thin cover over the Mac's Accessibility calls.
struct Element: Hashable {
    let ref: AXUIElement

    struct Failed: Error, CustomStringConvertible {
        let description: String
    }

    static func app(_ pid: pid_t) -> Element {
        let app = AXUIElementCreateApplication(pid)
        // An app that hangs must not hang Friday.
        AXUIElementSetMessagingTimeout(app, 2)
        return Element(ref: app)
    }

    /// The app that gets the keyboard right now.
    static func frontApp() -> pid_t? {
        guard let front = try? Element(ref: AXUIElementCreateSystemWide()).element("AXFocusedApplication") else { return nil }
        var pid: pid_t = 0
        return AXUIElementGetPid(front.ref, &pid) == .success ? pid : nil
    }

    // MARK: Reading

    /// `nil` for what it doesn't have. Any other trouble is an error, so that a
    /// half-read window is never taken for a whole one.
    func values(_ names: [String]) throws -> [String: AnyObject] {
        var out: CFArray?
        let result = AXUIElementCopyMultipleAttributeValues(ref, names as CFArray, [], &out)
        guard result == .success, let list = out as? [AnyObject], list.count == names.count else {
            throw Failed(description: "the window didn't answer (\(result.rawValue))")
        }
        var values: [String: AnyObject] = [:]
        for (name, value) in zip(names, list) {
            guard CFGetTypeID(value) == AXValueGetTypeID(), AXValueGetType(value as! AXValue) == .axError else {
                if !(value is NSNull) { values[name] = value }
                continue
            }
            var error = AXError.success
            AXValueGetValue(value as! AXValue, .axError, &error)
            guard Self.justMissing.contains(error) else {
                throw Failed(description: "the window changed while I was reading it (\(error.rawValue))")
            }
        }
        return values
    }

    private static let justMissing: [AXError] = [.noValue, .attributeUnsupported, .notImplemented, .failure]

    func value(_ name: String) throws -> AnyObject? { try values([name])[name] }

    func element(_ name: String) throws -> Element? { try value(name).flatMap(Self.init) }

    func elements(_ name: String) throws -> [Element]? {
        (try value(name) as? [AnyObject])?.compactMap(Self.init)
    }

    init(ref: AXUIElement) { self.ref = ref }

    init?(_ value: AnyObject) {
        guard CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        ref = value as! AXUIElement
    }

    func height() throws -> Double? {
        guard let value = try value("AXFrame"), CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var frame = CGRect.zero
        return AXValueGetValue(value as! AXValue, .cgRect, &frame) ? frame.height : nil
    }

    // MARK: Acting

    func set(_ name: String, _ value: AnyObject) throws {
        let result = AXUIElementSetAttributeValue(ref, name as CFString, value)
        guard result == .success else { throw Failed(description: "the app refused (\(result.rawValue))") }
    }

    func press() throws {
        let result = AXUIElementPerformAction(ref, kAXPressAction as CFString)
        if result == .actionUnsupported { throw NothingPressed() }
        guard result == .success else { throw Failed(description: "the app gave an error (\(result.rawValue))") }
    }

    struct NothingPressed: Error {}
}

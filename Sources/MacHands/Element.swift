import ApplicationServices
import Foundation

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

    /// Whether this app is in front. The app is asked, because the Mac as a whole
    /// (`AXFocusedApplication`) often gives no answer. No answer counts as no.
    func isInFront() -> Bool { (try? value("AXFrontmost") as? Bool) == true }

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

    func height() throws -> Double? { try frame().map { Double($0.height) } }

    func frame() throws -> CGRect? {
        guard let value = try value("AXFrame"), CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var frame = CGRect.zero
        return AXValueGetValue(value as! AXValue, .cgRect, &frame) ? frame : nil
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

    /// For actions that may have nothing left to do, such as scrolling at the end.
    func perform(_ action: String) { AXUIElementPerformAction(ref, action as CFString) }

    struct NothingPressed: Error {}
}

extension Element {
    private static let basics = [
        "AXRole", "AXSubrole", "AXTitle", "AXDescription", "AXPlaceholderValue", "AXHelp", "AXIdentifier", "AXFocused", "AXChildren", "AXVisibleRows",
    ]

    /// The words it holds. `nil` if it gives no answer, which isn't the same as empty.
    ///
    /// Notes doesn't give its text the usual way. Then the number of letters is asked:
    /// a plain 0 is an answer, and with more, the text is asked for by its length.
    func words() throws -> String? {
        let value = try value("AXValue")
        if let text = value as? String { return text }
        if let text = value as? NSAttributedString { return text.string }
        guard let count = try self.value("AXNumberOfCharacters") as? Int else { return nil }
        if count == 0 { return "" }
        var all = CFRange(location: 0, length: count)
        var found: CFTypeRef?
        guard let range = AXValueCreate(.cfRange, &all),
            AXUIElementCopyParameterizedAttributeValue(ref, "AXStringForRange" as CFString, range, &found) == .success,
            let text = found as? String, text.utf16.count == count
        else { return nil }
        return text
    }

    /// What sort of answers it gives about its words, without the words.
    func aboutItsWords() -> String {
        func sort(_ name: String) -> String {
            guard let value = try? value(name) else { return "no answer" }
            return CFCopyTypeIDDescription(CFGetTypeID(value)) as String
        }
        let count = (try? value("AXNumberOfCharacters") as? Int).map(String.init) ?? "no answer"
        return "AXValue: \(sort("AXValue")), letters: \(count), focused: \(sort("AXFocused")), read: \((try? words())?.count.description ?? "nothing")"
    }

    /// Every sort of answer this box has, without any words: names of answers, their sorts, and how long texts are.
    func aboutItsAnswers() -> String {
        var names: CFArray?, asked: CFArray?
        AXUIElementCopyAttributeNames(ref, &names)
        AXUIElementCopyParameterizedAttributeNames(ref, &asked)
        let answers = (names as? [String] ?? []).sorted().map { name -> String in
            var out: CFTypeRef?
            let result = AXUIElementCopyAttributeValue(ref, name as CFString, &out)
            guard result == .success, let out else { return "\(name): error \(result.rawValue)" }
            if let text = out as? String { return "\(name): \(text.utf16.count) letters" }
            if let text = out as? NSAttributedString { return "\(name): \(text.length) letters, styled" }
            if let number = out as? NSNumber { return "\(name): \(number)" }
            return "\(name): \(CFCopyTypeIDDescription(CFGetTypeID(out)) as String)"
        }
        var can = DarwinBoolean(false)
        AXUIElementIsAttributeSettable(ref, "AXFocused" as CFString, &can)
        return "  " + answers.joined(separator: "\n  ") + "\n  can be asked for: \((asked as? [String] ?? []).sorted().joined(separator: ", "))\n  focus can be set: \(can.boolValue)"
    }

    /// Where it is and what can be done with it, for finding out how an app is built.
    func aboutItsPlace() -> String {
        var frame = CGRect.zero
        if let value = try? value("AXFrame"), CFGetTypeID(value) == AXValueGetTypeID() { AXValueGetValue(value as! AXValue, .cgRect, &frame) }
        var names: CFArray?
        AXUIElementCopyActionNames(ref, &names)
        let actions = (names as? [String] ?? []).filter { $0.hasPrefix("AX") && $0.allSatisfy(\.isLetter) }
        return "at \(Int(frame.minX)),\(Int(frame.minY)) size \(Int(frame.width))x\(Int(frame.height)) \(actions.joined(separator: ","))"
    }

    /// This thing and everything in it. `left` is how many more things may be read.
    func node(_ left: inout Int) throws -> Node<Element> {
        left -= 1
        guard left > 0 else { throw Element.Failed(description: "the window has too many things in it") }
        let values = try values(Self.basics)
        func words(_ name: String) -> String { values[name] as? String ?? "" }
        var node = Node(handle: self, role: words("AXRole"))
        node.subrole = words("AXSubrole")
        node.title = words("AXTitle")
        node.label = words("AXDescription")
        node.placeholder = words("AXPlaceholderValue")
        node.help = words("AXHelp")
        node.identifier = words("AXIdentifier")
        node.focused = values["AXFocused"] as? Bool ?? false
        // What is in a password box isn't even asked for.
        if WindowReader.rolesWithWords.contains(node.role), node.subrole != "AXSecureTextField" {
            node.value = try self.words()
        }
        if node.role == "AXCheckBox" || node.role == "AXSwitch" { node.value = (try value("AXValue") as? NSNumber)?.stringValue }
        // A list says which of its rows can be seen. The rest are off the screen.
        let children = (values["AXVisibleRows"] ?? values["AXChildren"]) as? [AnyObject] ?? []
        node.children = try children.compactMap(Element.init).map { try $0.node(&left) }
        return node
    }
}

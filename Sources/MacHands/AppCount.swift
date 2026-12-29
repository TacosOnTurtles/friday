import AppKit
import FridayCore

/// Numbers about a real app's window, to learn whether Friday could work in it.
///
/// It never presses, types, scrolls, opens or moves anything. It reads names only to
/// see whether they are there, and keeps none: every stored property is a number.
public struct AppCount: Equatable, Sendable {
    struct Tally: Equatable, Sendable {
        var all = 0
        var named = 0
    }

    /// By the Mac's own word for each sort of thing, such as "AXButton".
    private(set) var roles: [String: Tally] = [:]
    /// How many of each sort can be pressed.
    var pressable: [String: Tally] = [:]
    /// By Friday's word, as its plain list would show them.
    private(set) var kinds: [String: Int] = [:]
    /// Things to press that share their kind and name with another one.
    private(set) var sameName = 0
    /// Things to press whose name is so long that it probably holds more than a name.
    private(set) var longNames: [String: Int] = [:]
    private(set) var deepest = 0
    private(set) var hasSearch = false
    private(set) var focusedFields = 0
    var milliseconds: [Int] = []

    init<Handle>(_ window: Node<Handle>) {
        count(window, depth: 1)
        let items = WindowReader.read(window).map(\.item)
        for item in items { kinds[item.kind.rawValue, default: 0] += 1 }
        let controls = items.filter { $0.kind != .text && $0.kind != .title }
        let groups = Dictionary(grouping: controls) { [$0.kind.rawValue, $0.name] }
        sameName = groups.values.filter { $0.count > 1 }.map(\.count).reduce(0, +)
        for item in controls where item.name.count > 30 { longNames[item.kind.rawValue, default: 0] += 1 }
        hasSearch = items.contains { $0.kind == .field && $0.name.localizedCaseInsensitiveContains("search") }
        focusedFields = items.filter { $0.kind == .field && $0.focused }.count
    }

    private mutating func count<Handle>(_ node: Node<Handle>, depth: Int) {
        deepest = max(deepest, depth)
        roles[Self.safe(node.role), default: Tally()].add(named: Self.isNamed(node))
        for child in node.children { count(child, depth: depth + 1) }
    }

    static func isNamed<Handle>(_ node: Node<Handle>) -> Bool {
        [node.title, node.label, node.placeholder, node.help, node.value ?? ""].contains { !$0.isEmpty }
    }

    /// A role is a fixed word from the Mac. Anything else could be someone's words, so it isn't shown.
    static func safe(_ role: String) -> String {
        role.hasPrefix("AX") && role.count < 30 && role.allSatisfy { $0.isASCII && $0.isLetter } ? role : "other"
    }
}

extension AppCount.Tally {
    mutating func add(named: Bool) {
        all += 1
        if named { self.named += 1 }
    }
}

extension AppCount {
    /// The real apps you said Friday may count in.
    public enum App: String, Sendable {
        case whatsapp, notes

        var bundleID: String {
            switch self {
            case .whatsapp: "net.whatsapp.WhatsApp"
            case .notes: "com.apple.Notes"
            }
        }
    }

    /// Reads the app's window as it is now. It isn't opened or brought to the front.
    public static func of(_ which: App) throws -> AppCount {
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: which.bundleID).first else {
            throw NothingDone("it isn't open")
        }
        let whole = Element.app(app.processIdentifier)
        let windows = try whole.elements("AXWindows") ?? []
        guard let window = try whole.element("AXMainWindow") ?? whole.element("AXFocusedWindow") ?? windows.first else {
            throw NothingDone("it has no window I can see")
        }
        var times: [Int] = []
        var last: Node<Element>?
        for _ in 0..<5 {
            var left = 20_000
            let start = ContinuousClock.now
            last = try window.node(&left)
            times.append(Int((ContinuousClock.now - start) / .milliseconds(1)))
        }
        guard let last else { throw NothingDone("nothing was read") }
        var count = AppCount(last)
        count.milliseconds = times
        count.countPressable(last)
        return count
    }

    private mutating func countPressable(_ node: Node<Element>) {
        var names: CFArray?
        if AXUIElementCopyActionNames(node.handle.ref, &names) == .success, (names as? [String])?.contains("AXPress") == true {
            pressable[Self.safe(node.role), default: Tally()].add(named: Self.isNamed(node))
        }
        for child in node.children { countPressable(child) }
    }
}

extension AppCount: CustomStringConvertible {
    public var description: String {
        func table(_ tallies: [String: Tally]) -> String {
            tallies.sorted { ($0.value.all, $1.key) > ($1.value.all, $0.key) }
                .map { "  \($0.key.padding(toLength: 22, withPad: " ", startingAt: 0)) \($0.value.all), with a name: \($0.value.named)" }
                .joined(separator: "\n")
        }
        return """
            Time for each of \(milliseconds.count) reads, in ms: \(milliseconds.map(String.init).joined(separator: ", "))
            Things in the window: \(roles.values.map(\.all).reduce(0, +)), up to \(deepest) deep

            By sort:
            \(table(roles))

            Can be pressed:
            \(table(pressable))

            As Friday's plain list:
            \(kinds.sorted { $0.key < $1.key }.map { "  \($0.key): \($0.value)" }.joined(separator: "\n"))
              sharing a kind and name with another: \(sameName)
              names over 30 letters: \(longNames.isEmpty ? "none" : longNames.sorted { $0.key < $1.key }.map { "\($0.value) \($0.key)" }.joined(separator: ", "))
              a box called Search: \(hasSearch ? "yes" : "no")
              boxes with the cursor in them: \(focusedFields)
            """
    }
}

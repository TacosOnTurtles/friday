import Foundation
import FridayCore

/// A calculator that exists only in memory. It is laid out as Apple's is thought to be.
public final class PretendCalculator: TargetApp {
    private var input = "0"
    private var result = ""
    private var isDone = false
    /// Buttons that do nothing, with no error.
    public var dead: Set<String> = []
    /// How long the result takes to show.
    public var delay: Duration = .zero
    public private(set) var now: Duration = .zero
    private var due: (at: Duration, result: String)?

    /// `left` is what an earlier sum left on it.
    public init(left: String = "0") { input = left }

    private static let signs = ["Add": "+", "Subtract": "−", "Multiply": "×", "Divide": "÷", "Point": ".", "Percent": "%"]
    private static let buttons = ["All Clear", "Change Sign", "Percent", "Divide", "7", "8", "9", "Multiply", "4", "5", "6", "Subtract", "1", "2", "3", "Add", "0", "Point", "Equals"]

    public func look() -> Screen {
        var items = [Item(.display, "Input", value: input)]
        if !result.isEmpty { items.append(Item(.display, "Result", value: result)) }
        return Screen(items + Self.buttons.enumerated().map { Item(.button, $1, id: $0) })
    }

    public func open(_ name: String) throws {
        guard name == "Calculator" else { throw NothingDone("no such app") }
    }

    public func press(_ id: Int) {
        let name = Self.buttons[id]
        if dead.contains(name) { return }
        switch name {
        case "All Clear": (input, result, isDone, due) = ("0", "", false, nil)
        case "Equals":
            due = (now + delay, Self.work(out: input))
            isDone = true
            wait(.zero)
        case "Change Sign": break
        default:
            if isDone { (input, result, isDone, due) = ("0", "", false, nil) }
            let more = Self.signs[name] ?? name
            input = input == "0" && Self.signs[name] == nil ? more : input + more
        }
    }

    private static func work(out sum: String) -> String {
        let plain = sum.replacing("×", with: "*").replacing("÷", with: "/").replacing("−", with: "-")
        guard plain.last?.isNumber == true, plain.allSatisfy({ "0123456789.+-*/".contains($0) }) else { return "Error" }
        // With a point, so that 7÷2 isn't rounded down.
        let exact = plain.split(separator: "/", omittingEmptySubsequences: false).joined(separator: "*1.0/")
        guard let number = NSExpression(format: exact).expressionValue(with: nil, context: nil) as? NSNumber else { return "Error" }
        return number.doubleValue.formatted(.number.grouping(.never).precision(.fractionLength(0...9)))
    }

    public func wait(_ time: Duration) {
        now += time
        if let next = due, next.at <= now { (result, due) = (next.result, nil) }
    }

    public func type(_ text: String, into id: Int) throws { throw NothingDone("there is no box") }
    public func clear(_ id: Int) throws { throw NothingDone("there is no box") }
    public func key(_ key: Step.Key) {}
    public func scroll(_ direction: ScrollDirection) {}
}

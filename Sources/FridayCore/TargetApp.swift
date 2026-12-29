/// The app Friday is working in. The pretend chat is one; real apps come later.
public protocol TargetApp {
    /// What is on the screen now.
    func look() async throws -> Screen

    /// Presses the thing with this `Item.id`. The app may ignore it without an error,
    /// so a press proves nothing until it is checked.
    func press(_ id: Int) async throws

    /// Adds text to the field with this `Item.id`, as a keyboard does.
    func type(_ text: String, into id: Int) async throws

    /// Time since some fixed moment. A pretend app has made-up time.
    var now: Duration { get }
    func wait(_ time: Duration) async throws
}

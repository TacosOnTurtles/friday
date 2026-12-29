/// The app Friday is working in. The pretend chat is one; real apps come later.
public protocol TargetApp {
    /// What is on the screen now.
    func look() async throws -> Screen

    /// Time since some fixed moment. A pretend app has made-up time.
    var now: Duration { get }
    func wait(_ time: Duration) async throws
}

import Foundation

/// One open connection. It reads one message at a time, when asked.
final class LiveLine: Sendable {
    let wire: LiveWire
    private let socket: URLSessionWebSocketTask
    private let session: URLSession

    /// `address`: only a test uses another one.
    init(_ wire: LiveWire, key: String, address: URL? = nil) {
        self.wire = wire
        var request = wire.company.request(model: wire.model, key: key)
        if let address { request.url = address }
        // Nothing is kept on disk.
        session = URLSession(configuration: .ephemeral)
        socket = session.webSocketTask(with: request)
        // Speech comes in big pieces.
        socket.maximumMessageSize = 16 << 20
    }

    /// Ready to use, or it throws.
    func open(_ hello: String) async throws {
        socket.resume()
        try await within(12) {
            try await self.send(hello)
            while true {
                for event in try await self.next() {
                    if case .ready = event { return }
                    if case .trouble(let why) = event { throw BrainTrouble("\(self.wire.company.name) gave an error: \(why.prefix(200))") }
                }
            }
        }
    }

    func send(_ message: String) async throws {
        do { try await socket.send(.string(message)) } catch { throw try trouble(error) }
    }

    func next() async throws -> [LiveEvent] {
        do {
            switch try await socket.receive() {
            case .string(let text): return wire.read(text)
            case .data(let data): return wire.read(String(decoding: data, as: UTF8.self))
            @unknown default: return []
            }
        } catch { throw try trouble(error) }
    }

    func close() {
        socket.cancel(with: .normalClosure, reason: nil)
        session.finishTasksAndInvalidate()
    }

    /// Ends the connection when it takes too long or you stop, because waiting for a message can't be stopped otherwise.
    func within<T: Sendable>(_ seconds: Double, _ work: @escaping @Sendable () async throws -> T) async throws -> T {
        try await withTaskCancellationHandler {
            let limit = Task {
                try await Task.sleep(for: .seconds(seconds))
                self.socket.cancel(with: .goingAway, reason: nil)
            }
            defer { limit.cancel() }
            return try await work()
        } onCancel: { socket.cancel(with: .goingAway, reason: nil) }
    }

    private func trouble(_ error: any Error) throws -> any Error {
        try Task.checkCancellation()
        let name = wire.company.name
        switch (socket.response as? HTTPURLResponse)?.statusCode {
        case 401, 403: return BrainTrouble("\(name) didn't accept the key")
        case 429: return BrainTrouble("\(name) says it's too much right now, or your credit is used up")
        default: break
        }
        if let reason = socket.closeReason, !reason.isEmpty { return BrainTrouble("\(name) ended the live connection: \(String(decoding: reason, as: UTF8.self).prefix(200))") }
        return BrainTrouble("The live connection to \(name) broke off")
    }
}

import Foundation
import Network
import Synchronization

/// A made-up live service on this Mac. It plays the company's side of the connection, so no key is needed.
final class StandIn: Sendable {
    typealias Reply = @Sendable (_ message: [String: Any], _ number: Int) -> [String]?
    private let listener: NWListener
    private let queue = DispatchQueue(label: "stand-in")
    private let heardAll = Mutex<[String]>([])
    private let lines = Mutex<[NWConnection]>([])
    let opened = Mutex(0)
    /// `nil` hangs up.
    private let reply: Reply

    var heard: [String] { heardAll.withLock { $0 } }

    init(_ reply: @escaping Reply) throws {
        self.reply = reply
        let kind = NWParameters.tcp
        kind.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        kind.defaultProtocolStack.applicationProtocols.insert(NWProtocolWebSocket.Options(), at: 0)
        listener = try NWListener(using: kind)
    }

    func start() async -> URL {
        listener.newConnectionHandler = { [self] line in
            opened.withLock { $0 += 1 }
            lines.withLock { $0.append(line) }
            line.start(queue: queue)
            read(line)
        }
        await withCheckedContinuation { (go: CheckedContinuation<Void, Never>) in
            listener.stateUpdateHandler = { if case .ready = $0 { go.resume() } }
            listener.start(queue: queue)
        }
        return URL(string: "ws://127.0.0.1:\(listener.port!.rawValue)")!
    }

    func stop() { listener.cancel(); lines.withLock { $0.forEach { $0.cancel() } } }

    private func read(_ line: NWConnection) {
        line.receiveMessage { [self] data, _, _, error in
            guard error == nil, let data, !data.isEmpty else { return }
            let number = heardAll.withLock { $0.append(String(decoding: data, as: UTF8.self)); return $0.count }
            guard let message = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let answers = reply(message, number) else { return line.cancel() }
            for answer in answers {
                line.send(content: Data(answer.utf8), contentContext: .init(identifier: "text", metadata: [NWProtocolWebSocket.Metadata(opcode: .text)]), completion: .idempotent)
            }
            read(line)
        }
    }
}

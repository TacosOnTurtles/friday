import Foundation
import Network

/// One open line between the iPhone and the Mac. Everything on it is encrypted, and only who has the secret can open one.
public final class Line<Out: Encodable & Sendable, In: Decodable & Sendable>: Sendable {
    let connection: NWConnection
    private let queue: DispatchQueue
    public let incoming: AsyncStream<In>
    private let feed: AsyncStream<In>.Continuation

    init(_ connection: NWConnection, _ queue: DispatchQueue) {
        (self.connection, self.queue) = (connection, queue)
        (incoming, feed) = AsyncStream.makeStream(of: In.self, bufferingPolicy: .bufferingOldest(200))
    }

    /// Comes back when the other side has proven that it has the secret.
    func open(within seconds: Double = 8) async throws {
        let ready = AsyncStream<Bool>.makeStream()
        connection.stateUpdateHandler = { [feed, connection] state in
            switch state {
            case .ready: ready.continuation.yield(true)
            // A wrong secret ends here. Waiting for a better network is up to who asked.
            case .failed, .cancelled, .waiting: ready.continuation.yield(false); connection.stateUpdateHandler = nil; connection.cancel(); feed.finish()
            default: break
            }
        }
        connection.start(queue: queue)
        queue.asyncAfter(deadline: .now() + seconds) { ready.continuation.yield(false) }
        for await isReady in ready.stream {
            guard isReady else { connection.cancel(); throw LinkTrouble("I couldn't reach your Mac") }
            break
        }
        receive()
    }

    public func send(_ message: Out) {
        guard let body = try? JSONEncoder().encode(message), body.count <= most else { return }
        var data = withUnsafeBytes(of: UInt32(body.count).bigEndian) { Data($0) }
        data.append(body)
        connection.send(content: data, completion: .contentProcessed { [connection] in if $0 != nil { connection.cancel() } })
    }

    public func close() { feed.finish(); connection.cancel() }

    private func receive() {
        connection.receive(minimumIncompleteLength: 4, maximumLength: 4) { [weak self] head, _, _, _ in
            guard let self, let head, head.count == 4 else { self?.close(); return }
            let count = head.reduce(0) { $0 << 8 | Int($1) }
            guard count > 0, count <= most else { return close() }
            connection.receive(minimumIncompleteLength: count, maximumLength: count) { [weak self] body, _, _, _ in
                guard let self, let body, body.count == count, let message = try? JSONDecoder().decode(In.self, from: body) else { self?.close(); return }
                feed.yield(message)
                receive()
            }
        }
    }
}

/// The largest message: one picture.
private let most = 12_000_000

public struct LinkTrouble: Error, Equatable, CustomStringConvertible {
    public let description: String
    public init(_ why: String) { description = why }
}

/// TLS with a key both sides already have. No certificates, and nobody in between can pretend to be your Mac.
func options(_ pairing: Pairing) -> NWParameters {
    let tls = NWProtocolTLS.Options(), secure = tls.securityProtocolOptions
    let key = pairing.lineKey.withUnsafeBytes { DispatchData(bytes: $0) }, name = Data("friday".utf8).withUnsafeBytes { DispatchData(bytes: $0) }
    sec_protocol_options_add_pre_shared_key(secure, key as __DispatchData, name as __DispatchData)
    sec_protocol_options_append_tls_ciphersuite(secure, tls_ciphersuite_t(rawValue: UInt16(TLS_PSK_WITH_AES_256_GCM_SHA384))!)
    sec_protocol_options_set_min_tls_protocol_version(secure, .TLSv12)
    sec_protocol_options_set_max_tls_protocol_version(secure, .TLSv12)
    let tcp = NWProtocolTCP.Options()
    (tcp.enableKeepalive, tcp.keepaliveIdle, tcp.noDelay) = (true, 10, true)
    let all = NWParameters(tls: tls, tcp: tcp)
    // Straight from device to device too, without a Wi-Fi network. Never over the mobile network.
    all.includePeerToPeer = true
    all.prohibitedInterfaceTypes = [.cellular]
    return all
}

/// The Mac's side: waits for the one iPhone that has the secret.
public final class LinkHost: Sendable {
    public typealias Call = Line<ToPhone, ToMac>
    private let listener: NWListener
    private let queue = DispatchQueue(label: "friday.link")

    /// `isOpen` says whether it waits, and changes when the network does.
    public init(_ pairing: Pairing, isOpen: @escaping @Sendable (Bool) -> Void = { _ in }, called: @escaping @Sendable (Call) -> Void) throws {
        listener = try NWListener(using: options(pairing))
        listener.service = NWListener.Service(name: pairing.place, type: "_friday._tcp")
        // A phone needs one. More can only be somebody trying.
        listener.newConnectionLimit = 20
        listener.newConnectionHandler = { [queue, listener] connection in
            listener.newConnectionLimit = 20
            Task {
                let line = Call(connection, queue)
                do { try await line.open(); called(line) } catch {}
            }
        }
        listener.stateUpdateHandler = { isOpen($0 == .ready) }
        listener.start(queue: queue)
    }

    public var port: UInt16? { listener.port?.rawValue }
    public func close() { listener.cancel() }
}

/// The iPhone's side.
public enum LinkGuest {
    public typealias Call = Line<ToMac, ToPhone>

    /// Finds your Mac on this network. `port` is for tests, on one device.
    public static func call(_ pairing: Pairing, port: UInt16? = nil) async throws -> Call {
        let place: NWEndpoint = port.map { .hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: $0)!) } ?? .service(name: pairing.place, type: "_friday._tcp", domain: "local.", interface: nil)
        let queue = DispatchQueue(label: "friday.link")
        let line = Call(NWConnection(to: place, using: options(pairing)), queue)
        try await line.open()
        return line
    }
}

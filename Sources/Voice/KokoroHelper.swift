#if os(macOS)
import Foundation

/// Kokoro in a small program of its own. On macOS before 26.6 an Apple bug can crash it; then only that program ends,
/// Friday goes on with the Mac's voice, and the next sentence starts it again.
public actor KokoroHelper: Mouth {
    private let program: URL
    private let arguments: [String]
    private var process: Process?
    public private(set) var isWarm = false
    private var into: FileHandle?, out: FileHandle?
    private var idle: Task<Void, Never>?
    private var last: Task<Void, Never>?

    struct Order: Codable { let text: String, voice: String, speed: Double }

    /// `program` started with `arguments` must call `KokoroHelper.serve()`.
    public init(program: URL, arguments: [String]) { (self.program, self.arguments) = (program, arguments) }

    public func load(_ progress: @escaping @Sendable (Double) -> Void) async throws {
        if !isWarm { _ = try await say("Hi.", voice: "af_heart", speed: 1) }
        progress(1)
    }

    public func say(_ text: String, voice: String, speed: Double) async throws -> (samples: [Float], rate: Double) {
        // One at a time: the answers have no names.
        let before = last
        let work = Task { () throws -> (samples: [Float], rate: Double) in
            await before?.value
            return try await self.order(.init(text: text, voice: voice, speed: speed))
        }
        last = Task { _ = try? await work.value }
        return try await work.value
    }

    private func order(_ order: Order) async throws -> (samples: [Float], rate: Double) {
        if process?.isRunning != true { try start() }
        guard let into, let out else { throw VoiceTrouble("Kokoro didn't start") }
        idle?.cancel()
        defer {
            // It holds a few hundred megabytes, so it doesn't stay for nothing.
            idle = Task {
                try? await Task.sleep(for: .seconds(600))
                if !Task.isCancelled { self.end() }
            }
        }
        let line = try JSONEncoder().encode(order) + Data([10])
        do {
            try into.write(contentsOf: line)
            let sound = try await withCheckedThrowingContinuation { go in DispatchQueue.global().async { go.resume(with: Result { try Self.read(out) }) } }
            isWarm = true
            return sound
        } catch {
            end()
            throw error
        }
    }

    private func start() throws {
        let new = Process(), input = Pipe(), output = Pipe()
        new.executableURL = program
        new.arguments = arguments
        new.standardInput = input
        new.standardOutput = output
        new.standardError = FileHandle.nullDevice
        // Writing to a program that has just crashed must not end Friday too.
        _ = fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        try new.run()
        try? output.fileHandleForWriting.close()
        (process, into, out) = (new, input.fileHandleForWriting, output.fileHandleForReading)
    }

    /// For trying out what the Apple bug does.
    public func crash() { if let process, process.isRunning { kill(process.processIdentifier, SIGSEGV) } }

    public func end() {
        try? into?.close()
        if process?.isRunning == true { process?.terminate() }
        (process, into, out) = (nil, nil, nil)
        isWarm = false
    }

    // MARK: What goes through the pipe: how many samples, how many a second, then the samples.

    private static func read(_ out: FileHandle) throws -> (samples: [Float], rate: Double) {
        func bytes(_ count: Int) throws -> Data {
            var data = Data()
            while data.count < count {
                guard let more = try out.read(upToCount: count - data.count), !more.isEmpty else { throw VoiceTrouble("Kokoro stopped") }
                data += more
            }
            return data
        }
        let head = try bytes(16)
        let count = head.withUnsafeBytes { $0.loadUnaligned(as: UInt64.self) }, rate = head.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 8, as: Double.self) }
        guard count > 0, count < 24000 * 600 else { throw VoiceTrouble("Kokoro said nothing") }
        let body = try bytes(Int(count) * 4)
        return (body.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }, rate)
    }

    /// The other side. Ends when Friday ends.
    public static func serve() async -> Never {
        // Only answers may go to the pipe; everything a library prints goes elsewhere.
        let pipe = FileHandle(fileDescriptor: dup(STDOUT_FILENO))
        dup2(STDERR_FILENO, STDOUT_FILENO)
        let kokoro = KokoroMouth()
        while let line = readLine() {
            var sound: (samples: [Float], rate: Double) = ([], 24000)
            if let order = try? JSONDecoder().decode(Order.self, from: Data(line.utf8)), let said = try? await kokoro.say(order.text, voice: order.voice, speed: order.speed) { sound = said }
            var data = Data()
            withUnsafeBytes(of: UInt64(sound.samples.count)) { data.append(contentsOf: $0) }
            withUnsafeBytes(of: sound.rate) { data.append(contentsOf: $0) }
            sound.samples.withUnsafeBytes { data.append(contentsOf: $0) }
            guard (try? pipe.write(contentsOf: data)) != nil else { break }
        }
        exit(0)
    }
}
#endif

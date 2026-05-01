import Foundation

public final class ACPProcessTransport: @unchecked Sendable {
    public struct Configuration: Sendable, Equatable {
        public var command: String
        public var args: [String]
        public var environment: [String: String]
        public var currentDirectoryPath: String?

        public init(command: String, args: [String] = [], environment: [String: String] = ProcessInfo.processInfo.environment, currentDirectoryPath: String? = nil) {
            self.command = command
            self.args = args
            self.environment = environment
            self.currentDirectoryPath = currentDirectoryPath
        }
    }

    public enum TransportError: Error, CustomStringConvertible, Sendable, Equatable {
        case alreadyRunning
        case notRunning
        case failedToStart(String)

        public var description: String {
            switch self {
            case .alreadyRunning: return "ACP transport already running"
            case .notRunning: return "ACP transport not running"
            case .failedToStart(let msg): return "ACP transport failed to start: \(msg)"
            }
        }
    }

    private let process = Process()
    private let stdinPipe = Pipe()
    private let stdoutPipe = Pipe()
    private let stderrPipe = Pipe()

    private let ioQueue = DispatchQueue(label: "tnt.acp.transport.io", qos: .userInitiated)
    private var isStarted = false

    public init() {}

    public func start(_ config: Configuration) throws {
        guard !isStarted else { throw TransportError.alreadyRunning }

        process.executableURL = URL(fileURLWithPath: config.command)
        process.arguments = config.args
        process.environment = config.environment
        if let cwd = config.currentDirectoryPath {
            process.currentDirectoryURL = URL(fileURLWithPath: cwd)
        }

        process.standardInput = stdinPipe
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        do {
            try process.run()
        } catch {
            throw TransportError.failedToStart(String(describing: error))
        }

        isStarted = true
    }

    public func kill() {
        guard isStarted else { return }
        process.terminate()
        if process.isRunning {
            // Best-effort hard kill if terminate doesn't stop quickly.
            ioQueue.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                guard let self else { return }
                if self.process.isRunning {
                    self.process.interrupt()
                }
            }
        }
        isStarted = false
    }

    public func write(_ data: Data) throws {
        guard isStarted else { throw TransportError.notRunning }
        guard !data.isEmpty else { return }
        try stdinPipe.fileHandleForWriting.write(contentsOf: data)
    }

    public func stdoutBytes() -> AsyncStream<Data> {
        bytesStream(from: stdoutPipe.fileHandleForReading)
    }

    public func stderrBytes() -> AsyncStream<Data> {
        bytesStream(from: stderrPipe.fileHandleForReading)
    }

    private func bytesStream(from handle: FileHandle) -> AsyncStream<Data> {
        AsyncStream { continuation in
            let handlerQueue = ioQueue
            handle.readabilityHandler = { h in
                handlerQueue.async {
                    let data = h.availableData
                    if data.isEmpty {
                        continuation.finish()
                        h.readabilityHandler = nil
                        return
                    }
                    continuation.yield(data)
                }
            }
            continuation.onTermination = { _ in
                handle.readabilityHandler = nil
            }
        }
    }
}


import XCTest
import Dispatch
@testable import TNTCore

final class TNTCoreTests: XCTestCase {
    func testPTYControllerCanEchoHello() throws {
        let pty = PTYController()

        let gotHello = expectation(description: "Got hello")
        let buffer = LockedBox(Data())

        pty.onRead = { data in
            let str = buffer.withValue { current in
                current.append(data)
                return String(decoding: current, as: UTF8.self)
            }
            if str.contains("hello") {
                gotHello.fulfill()
            }
        }

        let env = ProcessInfo.processInfo.environment.merging([
            "TERM": "xterm-256color"
        ]) { current, _ in current }

        try pty.spawn(shell: env["SHELL"] ?? "/bin/zsh", cwd: nil, env: env)
        pty.write(Data("echo hello\n".utf8))

        wait(for: [gotHello], timeout: 2.0)
        pty.terminate()
    }

    func testInteractiveShellEchoOutputCanBeRenderedByTerminalCore() throws {
        let pty = PTYController()
        let core = GhosttyTerminalCore(cols: 120, rows: 30, cellWidth: 8, cellHeight: 16)
        let gotOutput = expectation(description: "Got rendered echo output")
        let rawBuffer = LockedBox(Data())
        let renderedBuffer = LockedBox("")
        let didFulfill = LockedBox(false)

        pty.onRead = { data in
            rawBuffer.withValue { $0.append(data) }
            core.writeVT(data: data)
            guard let snapshot = core.buildFrameSnapshot() else { return }
            let text = Self.visibleText(snapshot)
            renderedBuffer.withValue { $0 = text }
            let shouldFulfill = didFulfill.withValue { fulfilled in
                guard !fulfilled, text.contains("TNT_OK") else { return false }
                fulfilled = true
                return true
            }
            if shouldFulfill {
                gotOutput.fulfill()
            }
        }

        let env = ProcessInfo.processInfo.environment.merging([
            "TERM": "xterm-256color"
        ]) { current, _ in current }

        try pty.spawn(shell: env["SHELL"] ?? "/bin/zsh", cwd: nil, env: env, initialCols: 120, initialRows: 30)
        pty.write(Data("echo TNT_OK\r".utf8))

        wait(for: [gotOutput], timeout: 2.0)
        usleep(200_000)
        pty.terminate()

        let raw = rawBuffer.withValue { String(decoding: $0, as: UTF8.self) }
        let rendered = renderedBuffer.withValue { $0 }
        XCTAssertTrue(rendered.contains("TNT_OK"), "Expected rendered output to contain TNT_OK. Raw output: \(raw). Rendered: \(rendered)")
    }

    func testOutputRingBufferTruncatesToCapacity() throws {
        let ring = OutputRingBuffer(capacityLines: 3)
        ring.append(text: "a\nb\nc\nd\n")
        XCTAssertEqual(ring.recentTail(lineLimit: 10), "b\nc\nd")
    }

    func testOutputRingBufferTruncatesLongPartialLineToByteCapacity() throws {
        let ring = OutputRingBuffer(capacityLines: 10, capacityBytes: 5)
        ring.append(text: "abcdefghi")
        XCTAssertEqual(ring.recentTail(lineLimit: 10), "efghi")
    }

    func testOutputRingBufferTruncatesStoredLinesToByteCapacity() throws {
        let ring = OutputRingBuffer(capacityLines: 10, capacityBytes: 3)
        ring.append(text: "aa\nbb\ncc\n")
        XCTAssertEqual(ring.recentTail(lineLimit: 10), "cc")
    }

    func testOutputRingBufferDoesNotSplitUTF8WhenTrimming() throws {
        let ring = OutputRingBuffer(capacityLines: 10, capacityBytes: 6)
        ring.append(text: "你好吗")
        XCTAssertEqual(ring.recentTail(lineLimit: 10), "好吗")
    }

    func testPTYControllerTerminateIsIdempotent() throws {
        let pty = PTYController()
        let env = ProcessInfo.processInfo.environment.merging([
            "TERM": "xterm-256color"
        ]) { current, _ in current }

        try pty.spawn(shell: env["SHELL"] ?? "/bin/zsh", cwd: nil, env: env)
        pty.terminate()
        pty.terminate()

        XCTAssertFalse(pty.isRunningForTesting)
    }

    func testPTYControllerNormalizesDumbTerminalEnvironment() throws {
        let normalized = PTYController.normalizedEnvironment([
            "TERM": "dumb"
        ])

        XCTAssertEqual(normalized["TERM"], "xterm-256color")
        XCTAssertEqual(normalized["COLORTERM"], "truecolor")
        XCTAssertEqual(normalized["TERM_PROGRAM"], "TNT")
        XCTAssertEqual(normalized["LC_CTYPE"], "UTF-8")
    }

    func testPTYControllerPreservesUsableTerminalEnvironment() throws {
        let normalized = PTYController.normalizedEnvironment([
            "TERM": "screen-256color",
            "COLORTERM": "24bit",
            "TERM_PROGRAM": "Custom",
            "LANG": "zh_CN.UTF-8"
        ])

        XCTAssertEqual(normalized["TERM"], "screen-256color")
        XCTAssertEqual(normalized["COLORTERM"], "24bit")
        XCTAssertEqual(normalized["TERM_PROGRAM"], "Custom")
        XCTAssertNil(normalized["LC_CTYPE"])
    }

    func testPTYControllerSpawnPassesNormalizedTermToShell() throws {
        let pty = PTYController()
        let gotTerm = expectation(description: "Got normalized TERM")
        let buffer = LockedBox(Data())

        pty.onRead = { data in
            let str = buffer.withValue { current in
                current.append(data)
                return String(decoding: current, as: UTF8.self)
            }
            if str.contains("__TERM__xterm-256color__") {
                gotTerm.fulfill()
            }
        }

        var env = ProcessInfo.processInfo.environment
        env["TERM"] = "dumb"

        try pty.spawn(shell: env["SHELL"] ?? "/bin/zsh", cwd: nil, env: env)
        pty.write(Data("printf '__TERM__%s__\\n' \"$TERM\"\n".utf8))

        wait(for: [gotTerm], timeout: 2.0)
        pty.terminate()
    }

    func testPTYControllerSpawnPassesInitialWindowSizeToShell() throws {
        let pty = PTYController()
        let buffer = LockedBox(Data())

        pty.onRead = { data in
            buffer.withValue { current in
                current.append(data)
            }
        }

        let env = ProcessInfo.processInfo.environment.merging([
            "TERM": "xterm-256color"
        ]) { current, _ in current }

        try pty.spawn(shell: env["SHELL"] ?? "/bin/zsh", cwd: nil, env: env, initialCols: 80, initialRows: 24)
        pty.write(Data("stty size\r".utf8))

        let gotSize = waitUntil(timeout: 2.0) {
            buffer.withValue { current in
                String(decoding: current, as: UTF8.self).contains("24 80")
            }
        }
        let output = buffer.withValue { String(decoding: $0, as: UTF8.self) }
        XCTAssertTrue(gotSize, "Expected shell to report initial PTY size 24 80, got output: \(output)")
        pty.terminate()
    }

    func testPTYControllerCleansUpAfterShellExit() throws {
        let pty = PTYController()
        let env = ProcessInfo.processInfo.environment.merging([
            "TERM": "xterm-256color"
        ]) { current, _ in current }

        try pty.spawn(shell: env["SHELL"] ?? "/bin/zsh", cwd: nil, env: env)
        pty.write(Data("exit\n".utf8))

        let closed = waitUntil(timeout: 2.0) {
            !pty.isRunningForTesting
        }
        XCTAssertTrue(closed)
        pty.terminate()
    }

    func testPTYControllerIgnoresInvalidAndDuplicateResize() throws {
        let pty = PTYController()
        let env = ProcessInfo.processInfo.environment.merging([
            "TERM": "xterm-256color"
        ]) { current, _ in current }

        try pty.spawn(shell: env["SHELL"] ?? "/bin/zsh", cwd: nil, env: env)
        pty.resize(cols: 80, rows: 24)
        pty.resize(cols: 80, rows: 24)
        pty.resize(cols: 0, rows: 24)
        pty.resize(cols: 80, rows: -1)

        XCTAssertEqual(pty.resizeEventCountForTesting, 1)
        pty.terminate()
    }

    func testTerminalSessionPublishesSnapshotsOnSessionQueue() throws {
        let session = TerminalSession(initialCols: 10, initialRows: 4, cellWidth: 8, cellHeight: 16)

        let key = DispatchSpecificKey<Int>()
        session.queue.setSpecific(key: key, value: 1)

        let gotSnapshot = expectation(description: "Got snapshot on session queue")
        session.onSnapshot = { _ in
            XCTAssertNotNil(DispatchQueue.getSpecific(key: key))
            gotSnapshot.fulfill()
        }

        session.resize(cols: 12, rows: 6)
        wait(for: [gotSnapshot], timeout: 1.0)
    }

    func testTerminalSessionCoalescesSustainedOutput() throws {
        let session = TerminalSession(
            initialCols: 80,
            initialRows: 24,
            cellWidth: 8,
            cellHeight: 16,
            snapshotPublishInterval: .milliseconds(50)
        )

        let gotSnapshot = expectation(description: "Got coalesced snapshot")
        let snapshotCount = LockedBox(0)

        session.onSnapshot = { _ in
            let shouldFulfill = snapshotCount.withValue { count in
                count += 1
                return count == 1
            }
            if shouldFulfill {
                gotSnapshot.fulfill()
            }
        }

        for idx in 0..<100 {
            session.ingestPTYOutputForTesting(Data("line \(idx)\n".utf8))
        }

        wait(for: [gotSnapshot], timeout: 1.0)
        usleep(100_000)

        let count = snapshotCount.withValue { $0 }
        XCTAssertLessThan(count, 10)
    }

    private func waitUntil(timeout: TimeInterval, condition: () -> Bool) -> Bool {
        let start = Date()
        while Date().timeIntervalSince(start) < timeout {
            if condition() {
                return true
            }
            usleep(10_000)
        }
        return condition()
    }

    private static func visibleText(_ snapshot: TerminalFrameSnapshot) -> String {
        var lines: [String] = []
        for row in 0..<snapshot.rows {
            let start = row * snapshot.cols
            let end = start + snapshot.cols
            let line = snapshot.cells[start..<end].map { cell in
                cell.text.isEmpty ? " " : cell.text
            }.joined()
            lines.append(line)
        }
        return lines.joined(separator: "\n")
    }
}

private final class LockedBox<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Value

    init(_ value: Value) {
        self.value = value
    }

    func withValue<Result>(_ body: (inout Value) -> Result) -> Result {
        lock.lock()
        defer { lock.unlock() }
        return body(&value)
    }
}

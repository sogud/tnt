import XCTest
import Dispatch
@testable import TNTCore

final class TNTCoreTests: XCTestCase {
    func testPTYControllerCanEchoHello() throws {
        let pty = PTYController()

        let gotHello = expectation(description: "Got hello")
        var buffer = Data()

        pty.onRead = { data in
            buffer.append(data)
            let str = String(decoding: buffer, as: UTF8.self)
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

    func testOutputRingBufferTruncatesToCapacity() throws {
        let ring = OutputRingBuffer(capacityLines: 3)
        ring.append(text: "a\nb\nc\nd\n")
        XCTAssertEqual(ring.recentTail(lineLimit: 10), ["b", "c", "d"])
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
}

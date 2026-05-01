import XCTest
@testable import TNTCore

final class TNTGhosttyBridgeTests: XCTestCase {
    func testCreateAndDestroyTerminal() {
        let core = GhosttyTerminalCore(cols: 10, rows: 4, cellWidth: 8, cellHeight: 16)
        XCTAssertNotNil(core.buildFrameSnapshot())
    }

    func testWriteHelloBuildFrameContainsHello() throws {
        let core = GhosttyTerminalCore(cols: 10, rows: 4, cellWidth: 8, cellHeight: 16)
        core.writeVT(data: Data("hello\r\n".utf8))

        guard let snapshot = core.buildFrameSnapshot() else {
            XCTFail("Expected snapshot")
            return
        }

        XCTAssertEqual(snapshot.cols, 10)
        XCTAssertEqual(snapshot.rows, 4)

        let firstRow = snapshot.cells.prefix(snapshot.cols).map { $0.text.isEmpty ? " " : $0.text }.joined()
        XCTAssertTrue(firstRow.contains("hello"), "Expected first row to contain 'hello', got: \(firstRow)")
    }

    func testResizeChangesColsRows() throws {
        let core = GhosttyTerminalCore(cols: 10, rows: 4, cellWidth: 8, cellHeight: 16)
        XCTAssertTrue(core.resize(cols: 20, rows: 6, cellWidth: 8, cellHeight: 16))

        guard let snapshot = core.buildFrameSnapshot() else {
            XCTFail("Expected snapshot")
            return
        }
        XCTAssertEqual(snapshot.cols, 20)
        XCTAssertEqual(snapshot.rows, 6)
    }

    func testSwiftDoesNotReferenceLibghostty() throws {
        let fm = FileManager.default
        let sourcesDir = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources", isDirectory: true)

        let enumerator = fm.enumerator(at: sourcesDir, includingPropertiesForKeys: nil)
        var offendingFiles: [String] = []
        while let url = enumerator?.nextObject() as? URL {
            guard url.pathExtension == "swift" else { continue }
            let content = try String(contentsOf: url, encoding: .utf8)
            if content.contains("libghostty") {
                offendingFiles.append(url.path)
            }
        }
        XCTAssertTrue(offendingFiles.isEmpty, "Swift sources must not reference libghostty: \(offendingFiles)")
    }
}


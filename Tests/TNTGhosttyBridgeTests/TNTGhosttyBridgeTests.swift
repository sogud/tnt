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

    func testUTF8CharactersArePreserved() throws {
        let core = GhosttyTerminalCore(cols: 20, rows: 4, cellWidth: 8, cellHeight: 16)
        core.writeVT(data: Data("你好🙂\r\n".utf8))

        guard let snapshot = core.buildFrameSnapshot() else {
            XCTFail("Expected snapshot")
            return
        }

        let firstRow = snapshot.cells.prefix(snapshot.cols).map(\.text).joined()
        XCTAssertTrue(firstRow.contains("你好🙂"), "Expected UTF-8 text to be preserved, got: \(firstRow)")
    }

    func testANSIEscapeSequencesAreNotRenderedAsText() throws {
        let core = GhosttyTerminalCore(cols: 30, rows: 4, cellWidth: 8, cellHeight: 16)
        core.writeVT(data: Data("\u{1B}[31mred\u{1B}[0m\r\n".utf8))

        guard let snapshot = core.buildFrameSnapshot() else {
            XCTFail("Expected snapshot")
            return
        }

        let firstRow = snapshot.cells.prefix(snapshot.cols).map { $0.text.isEmpty ? " " : $0.text }.joined()
        XCTAssertTrue(firstRow.contains("red"), "Expected rendered text to contain red, got: \(firstRow)")
        XCTAssertFalse(firstRow.contains("?[31m"), "Expected ANSI sequence to be consumed, got: \(firstRow)")
    }

    func testSGRBasicForegroundAndResetAreApplied() throws {
        let core = GhosttyTerminalCore(cols: 20, rows: 4, cellWidth: 8, cellHeight: 16)
        core.writeVT(data: Data("\u{1B}[31mred\u{1B}[0m white".utf8))

        guard let snapshot = core.buildFrameSnapshot() else {
            XCTFail("Expected snapshot")
            return
        }

        let redCell = snapshot.cells[0]
        XCTAssertEqual(redCell.text, "r")
        XCTAssertEqual(redCell.foreground, TerminalColor(r: 205, g: 49, b: 49, a: 255))
        XCTAssertEqual(snapshot.cells[3].text, " ")
        XCTAssertTrue(snapshot.cells[3].isEmpty)
        XCTAssertEqual(snapshot.cells[4].text, "w")
        XCTAssertEqual(snapshot.cells[4].foreground, TerminalColor(r: 255, g: 255, b: 255, a: 255))
    }

    func testSGRTruecolorAndExtendedColorAreApplied() throws {
        let core = GhosttyTerminalCore(cols: 20, rows: 4, cellWidth: 8, cellHeight: 16)
        core.writeVT(data: Data("\u{1B}[38;2;1;2;3mT\u{1B}[48;5;196mB".utf8))

        guard let snapshot = core.buildFrameSnapshot() else {
            XCTFail("Expected snapshot")
            return
        }

        XCTAssertEqual(snapshot.cells[0].text, "T")
        XCTAssertEqual(snapshot.cells[0].foreground, TerminalColor(r: 1, g: 2, b: 3, a: 255))
        XCTAssertEqual(snapshot.cells[1].text, "B")
        XCTAssertEqual(snapshot.cells[1].foreground, TerminalColor(r: 1, g: 2, b: 3, a: 255))
        XCTAssertEqual(snapshot.cells[1].background, TerminalColor(r: 255, g: 0, b: 0, a: 255))
    }

    func testSGRStyleFlagsAreApplied() throws {
        let core = GhosttyTerminalCore(cols: 20, rows: 4, cellWidth: 8, cellHeight: 16)
        core.writeVT(data: Data("\u{1B}[1;3;4;7mX\u{1B}[22;23;24;27mY".utf8))

        guard let snapshot = core.buildFrameSnapshot() else {
            XCTFail("Expected snapshot")
            return
        }

        XCTAssertEqual(snapshot.cells[0].text, "X")
        XCTAssertTrue(snapshot.cells[0].bold)
        XCTAssertTrue(snapshot.cells[0].italic)
        XCTAssertTrue(snapshot.cells[0].underline)
        XCTAssertTrue(snapshot.cells[0].inverse)
        XCTAssertEqual(snapshot.cells[1].text, "Y")
        XCTAssertFalse(snapshot.cells[1].bold)
        XCTAssertFalse(snapshot.cells[1].italic)
        XCTAssertFalse(snapshot.cells[1].underline)
        XCTAssertFalse(snapshot.cells[1].inverse)
    }

    func testClearSequenceClearsVisibleGrid() throws {
        let core = GhosttyTerminalCore(cols: 20, rows: 4, cellWidth: 8, cellHeight: 16)
        core.writeVT(data: Data("hello\u{1B}[2J".utf8))

        guard let snapshot = core.buildFrameSnapshot() else {
            XCTFail("Expected snapshot")
            return
        }

        let visibleText = snapshot.cells.map(\.text).joined()
        XCTAssertFalse(visibleText.contains("hello"), "Expected clear sequence to remove visible text, got: \(visibleText)")
        XCTAssertEqual(snapshot.cursorX, 0)
        XCTAssertEqual(snapshot.cursorY, 0)
    }

    func testEraseDisplayFromCursorDoesNotClearPreviousOutput() throws {
        let core = GhosttyTerminalCore(cols: 20, rows: 4, cellWidth: 8, cellHeight: 16)
        core.writeVT(data: Data("old output\r\nprompt\u{1B}[J".utf8))

        guard let snapshot = core.buildFrameSnapshot() else {
            XCTFail("Expected snapshot")
            return
        }

        let visibleText = snapshot.cells.map(\.text).joined()
        XCTAssertTrue(visibleText.contains("old output"), "Expected ESC[J to preserve earlier output, got: \(visibleText)")
        XCTAssertTrue(visibleText.contains("prompt"), "Expected ESC[J to preserve text before cursor, got: \(visibleText)")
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

    func testInvalidResizeKeepsPreviousFrameValid() throws {
        let core = GhosttyTerminalCore(cols: 10, rows: 4, cellWidth: 8, cellHeight: 16)
        XCTAssertFalse(core.resize(cols: 0, rows: 6, cellWidth: 8, cellHeight: 16))

        guard let snapshot = core.buildFrameSnapshot() else {
            XCTFail("Expected snapshot")
            return
        }
        XCTAssertEqual(snapshot.cols, 10)
        XCTAssertEqual(snapshot.rows, 4)
    }

    func testRepeatedWriteResizeSnapshotCycles() throws {
        for idx in 0..<200 {
            autoreleasepool {
                let core = GhosttyTerminalCore(cols: 20, rows: 6, cellWidth: 8, cellHeight: 16)
                core.writeVT(data: Data("line \(idx)\r\n你好🙂\r\n".utf8))
                XCTAssertTrue(core.resize(cols: 40, rows: 10, cellWidth: 8, cellHeight: 16))
                XCTAssertNotNil(core.buildFrameSnapshot())
                XCTAssertTrue(core.resize(cols: 12, rows: 4, cellWidth: 8, cellHeight: 16))
                XCTAssertNotNil(core.buildFrameSnapshot())
            }
        }
    }

    func testSwiftDoesNotReferenceGhosttyAPIsDirectly() throws {
        let fm = FileManager.default
        let sourcesDir = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources", isDirectory: true)

        let forbiddenTokens = [
            "libghostty",
            "libghostty-vt"
        ]

        let enumerator = fm.enumerator(at: sourcesDir, includingPropertiesForKeys: nil)
        var offendingFiles: [String] = []
        while let url = enumerator?.nextObject() as? URL {
            guard url.pathExtension == "swift" else { continue }
            let content = try String(contentsOf: url, encoding: .utf8)
            if forbiddenTokens.contains(where: { content.contains($0) }) {
                offendingFiles.append(url.path)
            }
        }
        XCTAssertTrue(offendingFiles.isEmpty, "Swift sources must not reference libghostty or libghostty-vt directly: \(offendingFiles)")
    }

    func testSwiftDoesNotStoreRawFramePointersOutsideCoreWrapper() throws {
        let fm = FileManager.default
        let sourcesDir = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources", isDirectory: true)

        let allowed = sourcesDir
            .appendingPathComponent("TNTCore/GhosttyTerminalCore.swift")
            .standardizedFileURL
            .path

        let enumerator = fm.enumerator(at: sourcesDir, includingPropertiesForKeys: nil)
        var offendingFiles: [String] = []
        while let url = enumerator?.nextObject() as? URL {
            guard url.pathExtension == "swift" else { continue }
            let path = url.standardizedFileURL.path
            guard path != allowed else { continue }
            let content = try String(contentsOf: url, encoding: .utf8)
            if content.contains("TNTFrame") || content.contains("TNTCell") {
                offendingFiles.append(path)
            }
        }
        XCTAssertTrue(offendingFiles.isEmpty, "Only GhosttyTerminalCore may convert raw bridge frame types: \(offendingFiles)")
    }
}

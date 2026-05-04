import XCTest

final class TNTAppSourceTests: XCTestCase {
    func testTerminalPaneControllerOwnsOnePaneStack() throws {
        let source = try appSource("TerminalPaneController.swift")
        XCTAssertTrue(source.contains("TerminalSurfaceView"))
        XCTAssertTrue(source.contains("TerminalSession"))
        XCTAssertTrue(source.contains("PTY" ) == false || source.contains("spawn"))
        XCTAssertTrue(source.contains("startIfNeeded"))
        XCTAssertTrue(source.contains("terminate"))
    }

    func testTerminalMultiplexingDoesNotInjectShellMultiplexerCommands() throws {
        let appFiles = [
            "AppDelegate.swift",
            "MainWindowController.swift",
            "TerminalLayoutController.swift",
            "TerminalPaneController.swift"
        ]
        let joined = try appFiles.map(appSource).joined(separator: "\n")
        XCTAssertFalse(joined.contains("tmux"))
        XCTAssertFalse(joined.contains("zellij"))
        XCTAssertFalse(joined.contains("split-window"))
    }

    private func appSource(_ filename: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let url = root.appendingPathComponent("Sources/TNTApp/\(filename)")
        return try String(contentsOf: url, encoding: .utf8)
    }
}

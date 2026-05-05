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

extension TNTAppSourceTests {
    func testAIModeUsesAlternateScreenInsteadOfShellOverlay() throws {
        let source = try appSource("TerminalSurfaceView.swift")
        XCTAssertTrue(source.contains("drawAIAlternateScreen"))
        XCTAssertTrue(source.contains("exitAIModeToShell"))
        XCTAssertTrue(source.contains("contextLine(from:"))
        XCTAssertFalse(source.contains("case passive"))
        XCTAssertFalse(source.contains("aiModeState = .passive"))
        XCTAssertFalse(source.contains("drawAICodexBlock"))
        XCTAssertFalse(source.contains("drawAIComposeLane"))
        XCTAssertFalse(source.contains("drawAITranscriptBlock"))
        XCTAssertFalse(source.contains("drawAIRowTint"))
        XCTAssertFalse(source.contains("drawAIBlockBackground"))
    }

    func testAIModeDoesNotWritePromptOrAssistantTextToPTY() throws {
        let source = try appSource("TerminalSurfaceView.swift")
        XCTAssertTrue(source.contains("aiConversation.appendUserPrompt(prompt)"))
        XCTAssertTrue(source.contains("aiConversation.appendAssistantText(normalized)"))
        XCTAssertFalse(source.contains("session.write(text: prompt)"))
        XCTAssertFalse(source.contains("writeToTerminal(text: prompt"))
        XCTAssertFalse(source.contains("writeToTerminal(text: normalized"))
    }
}

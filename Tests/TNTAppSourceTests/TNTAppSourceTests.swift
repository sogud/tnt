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
        XCTAssertTrue(source.contains("aiSession.conversation.appendUserPrompt(prompt)"))
        XCTAssertTrue(source.contains("conversation.appendAssistantText(normalized)"))
        XCTAssertFalse(source.contains("session.write(text: prompt)"))
        XCTAssertFalse(source.contains("writeToTerminal(text: prompt"))
        XCTAssertFalse(source.contains("writeToTerminal(text: normalized"))
    }

    func testCornerDockDoesNotInjectAIControlsIntoPTY() throws {
        let source = try appSource("TerminalCornerDockView.swift")
        XCTAssertTrue(source.contains("TerminalCornerDockView"))
        XCTAssertTrue(source.contains("onToggleAI"))
        XCTAssertTrue(source.contains("onNewSession"))
        XCTAssertFalse(source.contains("writeToTerminal"))
        XCTAssertFalse(source.contains("session.write"))
    }

    func testAISessionsAreScopedAndClosableWithoutPaneTermination() throws {
        let model = try appSource("AIConversationModel.swift")
        let surface = try appSource("TerminalSurfaceView.swift")
        let pane = try appSource("TerminalPaneController.swift")
        XCTAssertTrue(model.contains("AIConversationStore"))
        XCTAssertTrue(model.contains("AIConversationCoordinator"))
        XCTAssertTrue(model.contains("boundTerminalSessionId"))
        XCTAssertTrue(surface.contains("aiBackends: [UUID: ACPAgentBackend]"))
        XCTAssertTrue(surface.contains("aiStreamTasks: [UUID: Task<Void, Never>]"))
        XCTAssertTrue(surface.contains("closeAISession(id:"))
        XCTAssertTrue(pane.contains("TerminalCornerDockView"))
        XCTAssertFalse(surface.contains("session?.terminate()"))
    }

    func testAgentHostPermissionBoundaryStillExistsWithAISessions() throws {
        let source = try appSource("TerminalSurfaceView.swift")
        XCTAssertTrue(source.contains("PermissionGate(policy: policy)"))
        XCTAssertTrue(source.contains("gate.approve(.runCommand"))
        XCTAssertTrue(source.contains("gate.approve(.fileEdit"))
        XCTAssertFalse(source.contains("session.write(text: cmdLine"))
        XCTAssertFalse(source.contains("writeToTerminal(text: cmdLine"))
    }
}

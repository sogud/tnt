import XCTest
import TNTConfig

final class TNTConfigTests: XCTestCase {
    func testLoadDefaultsAndAgentDecoding() throws {
        let toml = """
        [[agents]]
        id = "codex"
        name = "Codex"
        command = "codex"
        """

        let path = try writeTempTOML(toml)
        let cfg = try TNTConfigLoader.loadOrThrow(fromPath: path)

        XCTAssertEqual(cfg.ai.enabled, true)
        XCTAssertEqual(cfg.ai.contextLines, 200)
        XCTAssertNil(cfg.ai.defaultAgentID)

        XCTAssertEqual(cfg.safety.confirmRunCommand, true)
        XCTAssertEqual(cfg.safety.confirmFileEdit, true)
        XCTAssertEqual(cfg.safety.confirmHighRisk, true)

        XCTAssertEqual(cfg.agents.count, 1)
        XCTAssertEqual(cfg.agents[0].id, "codex")
        XCTAssertEqual(cfg.agents[0].name, "Codex")
        XCTAssertEqual(cfg.agents[0].command, "codex")
        XCTAssertEqual(cfg.agents[0].transport, .stdio)
        XCTAssertEqual(cfg.agents[0].args, [])
    }

    func testValidationFailsWhenContextLinesNonPositive() throws {
        let toml = """
        [ai]
        context_lines = 0

        [[agents]]
        id = "a"
        name = "A"
        command = "/bin/echo"
        """
        let path = try writeTempTOML(toml)
        let load = TNTConfigLoader.load(fromPath: path)
        XCTAssertNil(load.config)
        XCTAssertTrue(load.diagnostics.hasErrors)
        XCTAssertTrue(load.diagnostics.items.contains(where: { $0.message.contains("ai.context_lines must be > 0") }))
    }

    func testValidationFailsWhenDefaultAgentMissing() throws {
        let toml = """
        [ai]
        default_agent = "missing"

        [[agents]]
        id = "present"
        name = "Present"
        command = "/bin/echo"
        """
        let path = try writeTempTOML(toml)
        let load = TNTConfigLoader.load(fromPath: path)
        XCTAssertNil(load.config)
        XCTAssertTrue(load.diagnostics.hasErrors)
        XCTAssertTrue(load.diagnostics.items.contains(where: { $0.message.contains("ai.default_agent") }))
    }

    func testValidationFailsWhenAgentMissingRequiredFields() throws {
        let toml = """
        [[agents]]
        id = ""
        name = "Name"
        command = "/bin/echo"
        """
        let path = try writeTempTOML(toml)
        let load = TNTConfigLoader.load(fromPath: path)
        XCTAssertNil(load.config)
        XCTAssertTrue(load.diagnostics.hasErrors)
        XCTAssertTrue(load.diagnostics.items.contains(where: { $0.message.contains("requires a non-empty id") }))
    }
}

private func writeTempTOML(_ contents: String) throws -> String {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let file = dir.appendingPathComponent("tnt.toml")
    try contents.data(using: .utf8)?.write(to: file, options: [.atomic])
    return file.path
}

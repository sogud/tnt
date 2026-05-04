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

final class SettingsDocumentTests: XCTestCase {
    func testCreateDefaultConfigWhenFilesAreMissing() throws {
        let dir = try makeTempDir()
        var doc = SettingsDocument(configDirectory: dir.path)

        XCTAssertFalse(doc.tntExists)
        XCTAssertFalse(doc.ghosttyExists)
        XCTAssertTrue(doc.diagnostics.contains("Missing tnt.toml"))

        doc.createDefaultConfig()
        let save = doc.save()
        guard case .success = save else {
            return XCTFail("Expected save success, got \(save)")
        }

        XCTAssertTrue(FileManager.default.fileExists(atPath: dir.appendingPathComponent("tnt.toml").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: dir.appendingPathComponent("config.ghostty").path))
    }

    func testFormConfigSerializesToValidTOML() throws {
        let dir = try makeTempDir()
        var doc = SettingsDocument(configDirectory: dir.path)
        let config = TNTConfig(
            ai: .init(enabled: false, defaultAgentID: "codex", contextLines: 120),
            agents: [.init(id: "codex", name: "Codex", command: "codex", args: ["--ask-for-approval", "never"])],
            safety: .init(confirmRunCommand: false, confirmFileEdit: true, confirmHighRisk: true)
        )

        doc.applyConfig(config)
        let parsed = doc.parsedConfig()
        guard case .success(let roundTrip) = parsed else {
            return XCTFail("Expected valid TOML, got \(parsed)")
        }

        XCTAssertEqual(roundTrip.ai.enabled, false)
        XCTAssertEqual(roundTrip.ai.defaultAgentID, "codex")
        XCTAssertEqual(roundTrip.ai.contextLines, 120)
        XCTAssertEqual(roundTrip.agents.first?.args, ["--ask-for-approval", "never"])
        XCTAssertEqual(roundTrip.safety.confirmRunCommand, false)
    }

    func testInvalidRawTOMLDoesNotOverwriteExistingFile() throws {
        let dir = try makeTempDir()
        let tntFile = dir.appendingPathComponent("tnt.toml")
        let original = SettingsDocument.defaultTNTConfigText
        try original.write(to: tntFile, atomically: true, encoding: .utf8)

        var doc = SettingsDocument(configDirectory: dir.path)
        doc.tntText = "[ai]\ncontext_lines = 0\n"
        let save = doc.save()

        guard case .failure = save else {
            return XCTFail("Expected save failure")
        }
        XCTAssertEqual(try String(contentsOf: tntFile, encoding: .utf8), original)
    }

    func testGhosttyRawSaveDoesNotChangeTNTConfigText() throws {
        let dir = try makeTempDir()
        var doc = SettingsDocument(configDirectory: dir.path)
        let originalTNT = doc.tntText
        doc.ghosttyText = "font-size = 16\n"

        let save = doc.save()
        guard case .success = save else {
            return XCTFail("Expected save success, got \(save)")
        }

        XCTAssertEqual(try String(contentsOf: dir.appendingPathComponent("tnt.toml"), encoding: .utf8), originalTNT)
        XCTAssertEqual(try String(contentsOf: dir.appendingPathComponent("config.ghostty"), encoding: .utf8), "font-size = 16\n")
    }
}

private func makeTempDir() throws -> URL {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
}

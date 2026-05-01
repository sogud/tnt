import Foundation
import TNTACP
import TNTConfig
import TNTCore
import TNTSafety

struct ContextCollector {
    let config: TNTConfig
    let redactor: SecretRedactor

    init(config: TNTConfig, redactor: SecretRedactor = SecretRedactor()) {
        self.config = config
        self.redactor = redactor
    }

    func collect(session: TerminalSession?, selectedText: String? = nil) async -> TerminalContextSnapshot {
        let cwd = session?.cwd
        let branch = await gitBranch(cwd: cwd)

        let rawOutput = session?.outputRing.recentTail(lineLimit: config.ai.contextLines) ?? ""
        let outputRedacted = redactor.redact(rawOutput).redactedText

        let selectedRedacted = selectedText.map { redactor.redact($0).redactedText }

        return TerminalContextSnapshot(
            cwd: cwd,
            gitBranch: branch,
            selectedText: selectedRedacted,
            lastCommand: nil,
            lastExitCode: nil,
            recentOutputTail: outputRedacted
        )
    }

    private func gitBranch(cwd: String?) async -> String? {
        guard let cwd, !cwd.isEmpty else { return nil }
        let res = await CommandExecutor.run(
            executablePath: "/usr/bin/env",
            arguments: ["git", "rev-parse", "--abbrev-ref", "HEAD"],
            cwd: cwd
        )
        guard res.exitCode == 0 else { return nil }
        let out = res.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        return out.isEmpty ? nil : out
    }
}

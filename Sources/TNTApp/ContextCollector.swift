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
        let sanitizedOutput = TerminalContextSanitizer.sanitize(rawOutput)
        let outputRedacted = redactor.redact(sanitizedOutput).redactedText

        let selectedRedacted = selectedText.map { redactor.redact(TerminalContextSanitizer.sanitize($0)).redactedText }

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

private enum TerminalContextSanitizer {
    static func sanitize(_ text: String) -> String {
        var output = text
        let patterns = [
            "\u{001B}\\].*?(?:\u{0007}|\u{001B}\\\\)",
            "\u{001B}\\[[0-?]*[ -/]*[@-~]",
            "\u{001B}[@-Z\\\\-_]",
            "\u{009B}[0-?]*[ -/]*[@-~]"
        ]
        for pattern in patterns {
            output = output.replacingOccurrences(
                of: pattern,
                with: "",
                options: [.regularExpression]
            )
        }
        return output
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
    }
}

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

        return await withCheckedContinuation { cont in
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            p.arguments = ["git", "rev-parse", "--abbrev-ref", "HEAD"]
            p.currentDirectoryURL = URL(fileURLWithPath: cwd)
            let pipe = Pipe()
            p.standardOutput = pipe
            p.standardError = Pipe()
            p.terminationHandler = { proc in
                if proc.terminationStatus == 0 {
                    let out = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    cont.resume(returning: out.isEmpty ? nil : out)
                } else {
                    cont.resume(returning: nil)
                }
            }
            do {
                try p.run()
            } catch {
                cont.resume(returning: nil)
            }
        }
    }
}


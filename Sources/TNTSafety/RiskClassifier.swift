import Foundation

public enum RiskLevel: String, Sendable, Equatable {
    case low
    case high
}

public struct RiskClassifier: Sendable, Equatable {
    public init() {}

    public func classify(command: String) -> RiskLevel {
        let normalized = command.lowercased()
        if (normalized.contains("curl") || normalized.contains("wget")) && normalized.contains("| sh") {
            return .high
        }
        let patterns: [String] = [
            "rm -rf",
            "sudo rm -rf",
            "bash -c",
            "sh -c",
            "git reset --hard",
            "git clean -fd",
            "chmod -r",
            "chown -r",
            "mkfs",
            ":(){:|:&};:" // fork bomb
        ]
        for p in patterns where normalized.contains(p) {
            return .high
        }
        return .low
    }
}

import Foundation
import TNTConfig

public enum PermissionDecision: String, Sendable, Equatable {
    case allow
    case deny
}

public enum PermissionRequest: Sendable, Equatable {
    case runCommand(command: String, cwd: String?)
    case fileEdit(path: String, patch: String)
}

public struct SafetyPolicy: Sendable, Equatable {
    public var confirmRunCommand: Bool
    public var confirmFileEdit: Bool
    public var confirmHighRisk: Bool

    public init(confirmRunCommand: Bool, confirmFileEdit: Bool, confirmHighRisk: Bool) {
        self.confirmRunCommand = confirmRunCommand
        self.confirmFileEdit = confirmFileEdit
        self.confirmHighRisk = confirmHighRisk
    }

    public static func safeDefaults() -> SafetyPolicy {
        SafetyPolicy(confirmRunCommand: true, confirmFileEdit: true, confirmHighRisk: true)
    }

    public static func fromConfig(_ configSafety: TNTConfig.Safety?) -> SafetyPolicy {
        guard let s = configSafety else { return .safeDefaults() }
        return SafetyPolicy(confirmRunCommand: s.confirmRunCommand, confirmFileEdit: s.confirmFileEdit, confirmHighRisk: s.confirmHighRisk)
    }
}

public final class PermissionGate: @unchecked Sendable {
    public typealias ApprovalHandler = @Sendable (_ request: PermissionRequest, _ risk: RiskLevel) async -> PermissionDecision

    private let policy: SafetyPolicy
    private let classifier: RiskClassifier
    private let approval: ApprovalHandler

    public init(policy: SafetyPolicy, classifier: RiskClassifier = RiskClassifier(), approval: @escaping ApprovalHandler) {
        self.policy = policy
        self.classifier = classifier
        self.approval = approval
    }

    public func approve(_ request: PermissionRequest) async -> PermissionDecision {
        let risk = riskLevel(for: request)

        switch request {
        case .runCommand:
            if policy.confirmRunCommand {
                return await approval(request, risk)
            }
            if policy.confirmHighRisk, risk == .high {
                return await approval(request, risk)
            }
            return .allow

        case .fileEdit:
            if policy.confirmFileEdit {
                return await approval(request, risk)
            }
            if policy.confirmHighRisk, risk == .high {
                return await approval(request, risk)
            }
            return .allow
        }
    }

    private func riskLevel(for request: PermissionRequest) -> RiskLevel {
        switch request {
        case .runCommand(let command, _):
            return classifier.classify(command: command)
        case .fileEdit(let path, let patch):
            // Treat edits to dotfiles or "danger" paths as higher risk.
            let lower = path.lowercased()
            if lower.contains(".ssh") || lower.contains(".git") { return .high }
            if lower.hasSuffix(".env") { return .high }
            if classifier.classify(command: patch) == .high { return .high }
            return .low
        }
    }
}


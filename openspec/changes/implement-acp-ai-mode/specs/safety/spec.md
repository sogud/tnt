## ADDED Requirements

### Requirement: SecretRedactor
TNT SHALL implement a SecretRedactor that detects and redacts likely secrets in outbound context and logs before sending data to external agents.

#### Scenario: Outbound context contains secrets
- **WHEN** terminal context includes values that match configured secret patterns
- **THEN** TNT replaces those values with redacted placeholders
- **AND** the raw secret values are not sent to the external agent

### Requirement: RiskClassifier
TNT SHALL implement a RiskClassifier that classifies agent-requested actions (commands and file edits) into risk levels used by PermissionGate.

#### Scenario: High-risk pattern is detected
- **WHEN** an agent requests a command that matches a high-risk pattern (e.g., `rm -rf`, `curl | sh`, `git reset --hard`)
- **THEN** RiskClassifier marks the request as high risk
- **AND** PermissionGate can require additional confirmation when configured

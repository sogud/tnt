## ADDED Requirements

### Requirement: AI Sessions Preserve Agent Host Boundaries
Multiple AI sessions SHALL organize ACP conversation state without changing TNT's Agent Host, ACP, or PermissionGate safety boundaries.

#### Scenario: Agent request comes from selected AI session
- **WHEN** an ACP agent request is associated with an AI session
- **THEN** TNT attributes the request to that session for UI status and transcript purposes
- **AND** command execution and file mutation still route through PermissionGate
- **AND** the agent request is not executed by writing directly into a terminal PTY

#### Scenario: User switches AI sessions during pending request
- **WHEN** the user switches away from an AI session with a pending ACP response or permission request
- **THEN** the pending state remains associated with the original AI session
- **AND** switching sessions does not approve, reject, execute, or cancel the pending request unless the user explicitly performs that action

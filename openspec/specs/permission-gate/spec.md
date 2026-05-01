# permission-gate Specification

## Purpose
TBD - created by archiving change bootstrap-repository. Update Purpose after archive.
## Requirements
### Requirement: Central Permission Gate
PermissionGate SHALL be the central approval boundary for agent-requested command execution and file edits.

#### Scenario: Agent requests command execution
- **WHEN** an ACP agent asks TNT to run a command
- **THEN** the request is passed to PermissionGate before execution
- **AND** the command is not executed if PermissionGate denies it

### Requirement: File Edits Require Gate
Agent-requested file edits MUST pass through PermissionGate before the filesystem is modified.

#### Scenario: Agent requests file edit
- **WHEN** an ACP agent asks TNT to create, modify, or delete a file
- **THEN** the request is passed to PermissionGate before mutation
- **AND** the filesystem is not changed if PermissionGate denies it

### Requirement: Read-Only Tools Policy
Read-only agent tools SHALL be allowed without confirmation only when the safety policy permits it.

#### Scenario: Agent requests read-only tool
- **WHEN** an ACP agent requests a read-only tool call
- **THEN** PermissionGate checks `allow_read_only_tools_without_confirm`
- **AND** confirmation is required unless policy allows the read-only call without confirmation

### Requirement: High-Risk Confirmation
High-risk agent actions MUST require confirmation when `confirm_high_risk` is enabled.

#### Scenario: Agent requests high-risk action
- **WHEN** PermissionGate classifies an agent action as high risk
- **THEN** PermissionGate requires user confirmation if `confirm_high_risk` is enabled
- **AND** the action is denied unless the user confirms it


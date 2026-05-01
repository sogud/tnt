## ADDED Requirements

### Requirement: Default Confirmation For Commands
PermissionGate SHALL require explicit user confirmation for agent-requested command execution by default.

#### Scenario: Safety policy is valid but does not disable confirmation
- **WHEN** an ACP agent requests command execution
- **THEN** PermissionGate prompts the user for approval before execution
- **AND** the command is denied unless the user approves it

### Requirement: Default Confirmation For File Mutations
PermissionGate SHALL require explicit user confirmation for any agent-requested filesystem mutation by default.

#### Scenario: Agent requests file creation
- **WHEN** an ACP agent requests creating a file
- **THEN** PermissionGate prompts the user for approval before any write occurs
- **AND** the filesystem is not mutated unless the user approves it

### Requirement: High-Risk Classification Uses RiskClassifier
PermissionGate SHALL classify requested commands using RiskClassifier before prompting or executing.

#### Scenario: High-risk command is requested
- **WHEN** an agent requests a command that matches a high-risk pattern
- **THEN** PermissionGate marks the request as high risk
- **AND** PermissionGate requires high-risk confirmation when `confirm_high_risk` is enabled

### Requirement: Approved Effects Are Executed By TNT
When PermissionGate approves a command or file edit, TNT SHALL execute the effect on behalf of the agent rather than allowing the agent to execute it directly.

#### Scenario: Command is approved
- **WHEN** PermissionGate approves an agent-requested command
- **THEN** TNT executes the command through the terminal/session execution path
- **AND** the agent does not execute commands by writing directly to the PTY

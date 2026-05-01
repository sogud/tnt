# safety Specification

## Purpose
TBD - created by archiving change bootstrap-repository. Update Purpose after archive.
## Requirements
### Requirement: Safety Policy Source
TNT SHALL load safety policy from the `[safety]` section of `~/.config/tnt/tnt.toml`.

#### Scenario: Safety policy is loaded
- **WHEN** TNT evaluates an agent-requested action
- **THEN** safety policy values come from `tnt.toml`
- **AND** safety policy is not read from `config.ghostty`

### Requirement: Command Confirmation Policy
TNT SHALL support a `confirm_run_command` safety setting for agent-requested command execution.

#### Scenario: Agent requests command execution
- **WHEN** `confirm_run_command` is enabled
- **THEN** TNT requires confirmation before running the requested command
- **AND** the command is denied if confirmation is not granted

### Requirement: File Edit Confirmation Policy
TNT SHALL support a `confirm_file_edit` safety setting for agent-requested file edits.

#### Scenario: Agent requests file edit
- **WHEN** `confirm_file_edit` is enabled
- **THEN** TNT requires confirmation before applying the requested file edit
- **AND** the file edit is denied if confirmation is not granted

### Requirement: Safe Defaults
TNT SHALL default to requiring confirmation for command execution, file edits, and high-risk actions when safety policy is missing or invalid.

#### Scenario: Safety config is missing
- **WHEN** TNT cannot load a valid safety policy
- **THEN** command execution confirmation is required
- **AND** file edit confirmation is required
- **AND** high-risk action confirmation is required

### Requirement: Safety Module Placeholder
The bootstrap repository SHALL include `Sources/TNTSafety` and `Tests/TNTSafetyTests` as the ownership locations for safety and PermissionGate implementation and tests.

#### Scenario: Repository skeleton is inspected
- **WHEN** the bootstrap skeleton is applied
- **THEN** the safety source directory exists at `Sources/TNTSafety`
- **AND** the safety test directory exists at `Tests/TNTSafetyTests`


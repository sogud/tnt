## ADDED Requirements

### Requirement: Registry Agent Effects Use PermissionGate
Registry-installed ACP agents MUST use the same PermissionGate approval path as manually configured ACP agents for command execution and file edits.

#### Scenario: Registry-installed agent requests command execution
- **WHEN** a registry-installed ACP agent asks TNT to execute a command
- **THEN** TNT routes the command request through PermissionGate before execution
- **AND** the adapter's registry installation source does not bypass approval

#### Scenario: Registry-installed agent requests file mutation
- **WHEN** a registry-installed ACP agent asks TNT to create, modify, or delete a file
- **THEN** TNT routes the file mutation request through PermissionGate before changing the filesystem
- **AND** the adapter's registry installation source does not bypass approval

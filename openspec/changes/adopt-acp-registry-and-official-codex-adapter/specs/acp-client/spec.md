## ADDED Requirements

### Requirement: Registry-Installed Adapter Resolution
The ACP client setup SHALL support launching registry-installed adapter executables through the existing stdio transport path.

#### Scenario: Registry-installed command is configured
- **WHEN** a `tnt.toml` agent entry references a registry-installed adapter executable
- **THEN** TNT resolves that executable as the command path for the ACP process
- **AND** the ACP client communicates with it over stdio

#### Scenario: Registry-installed command is missing
- **WHEN** a configured registry-installed adapter executable no longer exists or is not executable
- **THEN** TNT reports a command resolution diagnostic
- **AND** TNT does not silently fall back to a different agent command

### Requirement: Official Codex Adapter Is External
TNT SHALL treat the official Codex ACP adapter as an external ACP process rather than as TNT-owned agent logic.

#### Scenario: Codex AI Mode starts
- **WHEN** the selected agent is the Codex ACP adapter
- **THEN** TNT starts the configured Codex adapter command as an ACP stdio process
- **AND** TNT does not call Codex CLI internals or parse Codex CLI terminal output directly

## MODIFIED Requirements

### Requirement: Bootstrap Config Does Not Implement Parsing
The bootstrap change MUST NOT implement config parsing or validation logic; this change introduces working loading and validation for `~/.config/tnt/tnt.toml` for AI, agents, and safety policy.

#### Scenario: Config parsing is implemented
- **WHEN** the `implement-acp-ai-mode` change is applied
- **THEN** TNT can load `tnt.toml` into validated config models
- **AND** TNT reports validation errors to the user instead of silently ignoring invalid configuration

## ADDED Requirements

### Requirement: AI Config Schema
TNT SHALL support an `[ai]` section in `tnt.toml` that configures AI Mode behavior.

#### Scenario: AI config is loaded
- **WHEN** `tnt.toml` contains an `[ai]` section
- **THEN** TNT loads `ai.enabled`, `ai.default_agent`, and `ai.context_lines`
- **AND** missing `ai.context_lines` defaults to 200

### Requirement: Agent Availability Reporting
TNT SHALL detect whether each configured agent command exists on `PATH` and expose available/unavailable status for UI and `tnt doctor`.

#### Scenario: Agent command is missing
- **WHEN** an agent entry references a command not found on `PATH`
- **THEN** TNT marks the agent as unavailable
- **AND** TNT provides a user-visible diagnostic indicating the missing command

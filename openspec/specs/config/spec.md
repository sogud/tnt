# config Specification

## Purpose
TBD - created by archiving change bootstrap-repository. Update Purpose after archive.
## Requirements
### Requirement: Two Config Files
TNT SHALL use only `~/.config/tnt/config.ghostty` and `~/.config/tnt/tnt.toml` as user-facing configuration files.

#### Scenario: Config paths are documented
- **WHEN** a maintainer reads the configuration documentation
- **THEN** exactly two user-facing config files are described
- **AND** no additional user-facing config file is required for MVP

### Requirement: Ghostty Config Ownership
`~/.config/tnt/config.ghostty` SHALL be reserved for terminal appearance, font, colors, cursor, scrollback, and terminal behavior.

#### Scenario: Terminal appearance setting is configured
- **WHEN** a terminal font, color, cursor, scrollback, or terminal behavior setting is needed
- **THEN** the setting belongs in `config.ghostty`
- **AND** the setting is not introduced into `tnt.toml`

### Requirement: TNT TOML Ownership
`~/.config/tnt/tnt.toml` SHALL be reserved for UI, keybindings, AI, ACP agents, and safety policy.

#### Scenario: Product behavior setting is configured
- **WHEN** a UI, keybinding, AI, ACP agent, or safety policy setting is needed
- **THEN** the setting belongs in `tnt.toml`
- **AND** the setting is not introduced into `config.ghostty`

### Requirement: Agent Configuration Schema
ACP agents SHALL be configured in `tnt.toml` with `id`, `name`, `transport`, `command`, and `args` fields.

#### Scenario: Agent list is loaded
- **WHEN** TNT loads ACP agent configuration
- **THEN** each configured agent includes `id`, `name`, `transport`, `command`, and `args`
- **AND** the configured `default_agent` references an available agent `id`

### Requirement: Bootstrap Config Does Not Implement Parsing
The bootstrap change MUST NOT implement config parsing or validation logic.

#### Scenario: Bootstrap config module is inspected
- **WHEN** the initial skeleton is reviewed
- **THEN** `Sources/TNTConfig` is present as a placeholder ownership boundary
- **AND** no working parser for `config.ghostty` or `tnt.toml` is implemented


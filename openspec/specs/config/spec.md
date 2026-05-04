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

### Requirement: Settings UI Preserves Config Ownership
TNT's Settings UI SHALL present `config.ghostty` and `tnt.toml` as the only user-facing configuration files and SHALL keep their ownership boundaries explicit.

#### Scenario: Settings UI is inspected
- **WHEN** the Settings window describes configuration
- **THEN** terminal appearance, font, colors, cursor, scrollback, and terminal behavior are attributed to `config.ghostty`
- **AND** UI, keybindings, AI, ACP agents, and safety policy are attributed to `tnt.toml`
- **AND** no third user-facing configuration file is introduced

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

### Requirement: Settings UI Can Edit Config Files
TNT's Settings UI SHALL allow editing `tnt.toml` through common native controls and raw TOML, and SHALL allow editing `config.ghostty` as raw text without introducing a third user-facing configuration file.

#### Scenario: Missing config files are created
- **WHEN** Settings is opened and the config files do not exist
- **THEN** the user can create default `tnt.toml` and `config.ghostty` files under `~/.config/tnt/`
- **AND** no additional user-facing config file is created

#### Scenario: TNT settings are saved
- **WHEN** the user edits AI, agent, or safety settings through native controls
- **THEN** Settings serializes those values into valid `tnt.toml`
- **AND** `TNTConfigLoader` remains the runtime loader for the saved file

#### Scenario: Raw TOML is invalid
- **WHEN** the raw `tnt.toml` editor contains invalid TOML or invalid TNT config values
- **THEN** Settings refuses to overwrite the existing `tnt.toml`
- **AND** the user sees an invalid status

#### Scenario: Ghostty config is edited
- **WHEN** the user edits `config.ghostty`
- **THEN** Settings saves the text as `config.ghostty` without attempting to parse Ghostty-specific options
- **AND** `tnt.toml` is not changed by the Ghostty raw editor

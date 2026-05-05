## ADDED Requirements

### Requirement: Registry Install Writes TNT Agent Config
Settings SHALL write registry-installed agents as normal `[[agents]]` entries in `~/.config/tnt/tnt.toml`.

#### Scenario: Registry agent installation completes
- **WHEN** a registry-backed agent is installed successfully
- **THEN** Settings can create or update a `[[agents]]` entry with `id`, `name`, `transport`, `command`, and `args`
- **AND** the entry remains loadable by `TNTConfigLoader`

#### Scenario: Manual agent command exists
- **WHEN** the user has manually configured an agent command in `tnt.toml`
- **THEN** Settings preserves that configuration unless the user explicitly chooses to replace or update it

### Requirement: Registry Support Adds No User-Facing Config File
ACP registry support MUST NOT introduce an additional user-facing configuration file beyond `~/.config/tnt/tnt.toml` and `~/.config/tnt/config.ghostty`.

#### Scenario: Registry-backed adapter is installed
- **WHEN** TNT stores downloaded adapter binaries or internal install metadata
- **THEN** those files are treated as app-managed operational data
- **AND** the documented user-facing configuration files remain only `tnt.toml` and `config.ghostty`

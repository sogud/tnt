## ADDED Requirements

### Requirement: Registry Metadata Discovery
TNT SHALL support discovering ACP agents from ACP registry metadata for Settings-driven agent setup.

#### Scenario: Registry metadata is fetched
- **WHEN** the user opens an agent install or update flow in Settings
- **THEN** TNT fetches or reads ACP registry metadata for available agents
- **AND** the terminal renderer remains independent from the registry operation

#### Scenario: Registry metadata is unavailable
- **WHEN** registry metadata cannot be fetched or parsed
- **THEN** TNT shows a user-visible diagnostic for the registry failure
- **AND** existing configured agents remain usable without requiring registry access

### Requirement: Platform Distribution Resolution
TNT SHALL resolve registry agent distributions for the current macOS architecture before installing an adapter.

#### Scenario: Matching platform binary exists
- **WHEN** a registry agent provides a distribution for the current macOS architecture
- **THEN** TNT selects that distribution as the preferred install source
- **AND** TNT records enough internal install information to locate the installed executable later

#### Scenario: No matching platform distribution exists
- **WHEN** a registry agent has no supported distribution for the current macOS architecture
- **THEN** TNT marks that agent as unavailable for automatic installation
- **AND** TNT does not create or overwrite a `tnt.toml` agent entry for that unavailable distribution

### Requirement: Explicit Adapter Installation
TNT SHALL install or update registry-backed adapter binaries only through an explicit user action.

#### Scenario: User installs Codex adapter
- **WHEN** the user chooses to install the Codex ACP adapter from Settings
- **THEN** TNT downloads and installs the selected registry distribution into app-managed storage
- **AND** TNT makes the installed executable available for `tnt.toml` agent configuration

#### Scenario: Adapter installation fails
- **WHEN** downloading, extracting, permissioning, or validating an adapter fails
- **THEN** TNT reports the failure in Settings
- **AND** TNT does not replace a previously working agent command with the failed installation

### Requirement: Offline Installed Agent Use
TNT SHALL be able to launch previously installed registry-backed agents without fetching registry metadata at app startup.

#### Scenario: Installed adapter exists offline
- **WHEN** TNT starts AI Mode while offline
- **AND** `tnt.toml` references an installed registry-backed adapter command
- **THEN** TNT launches that adapter through the normal ACP stdio path
- **AND** no registry network request is required for startup

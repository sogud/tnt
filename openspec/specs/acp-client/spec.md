# acp-client Specification

## Purpose
TBD - created by archiving change bootstrap-repository. Update Purpose after archive.
## Requirements
### Requirement: ACP Is The Agent Protocol
TNT SHALL use ACP to connect to external coding agents in MVP.

#### Scenario: Agent integration is reviewed
- **WHEN** agent integration work is inspected
- **THEN** external coding agents are connected through ACP
- **AND** no custom non-ACP agent protocol is introduced for MVP

### Requirement: Agents Loaded From tnt.toml
ACP agents SHALL be loaded from the `[[agents]]` entries in `~/.config/tnt/tnt.toml`.

#### Scenario: Agent configuration is loaded
- **WHEN** TNT starts AI Mode
- **THEN** the selected external agent comes from `tnt.toml`
- **AND** the default agent is selected using the configured `ai.default_agent`

### Requirement: Stdio Transport Support
The MVP ACP client SHALL support `stdio` transport for configured agents.

#### Scenario: Stdio agent is started
- **WHEN** an agent entry has `transport = "stdio"`
- **THEN** TNT starts the configured command with its args as an ACP stdio process
- **AND** the ACP client communicates over that process's standard streams

### Requirement: ACP Does Not Block Rendering
ACP client work SHALL run independently from terminal rendering.

#### Scenario: Agent process is slow
- **WHEN** an ACP agent command or response is slow
- **THEN** the terminal renderer remains able to draw terminal updates
- **AND** the ACP client does not hold rendering work hostage

### Requirement: No ACP Implementation In Bootstrap
The bootstrap change MUST NOT implement ACP transport, protocol handling, or agent process management.

#### Scenario: Bootstrap ACP module is inspected
- **WHEN** the initial skeleton is reviewed
- **THEN** `Sources/TNTACP` is present as a placeholder ownership boundary
- **AND** no working ACP client implementation is present


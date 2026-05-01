# agent-host Specification

## Purpose
TBD - created by archiving change bootstrap-repository. Update Purpose after archive.
## Requirements
### Requirement: TNT Is An Agent Host
TNT SHALL host external ACP coding agents and MUST NOT behave as the agent brain in MVP.

#### Scenario: Agent interaction is started
- **WHEN** a user opens AI Mode
- **THEN** TNT connects to the configured external ACP agent
- **AND** TNT does not run an internal full coding-agent loop

### Requirement: One Host Surface
The Agent Host UI SHALL be exposed through the single AI Mode surface.

#### Scenario: Agent host UI is inspected
- **WHEN** the user interacts with agent functionality
- **THEN** agent interaction is contained in AI Mode
- **AND** no separate Command, Explain, Fix, or Agent mode is exposed

### Requirement: Agent Effects Use PermissionGate
All agent-requested command execution and file edits MUST pass through PermissionGate.

#### Scenario: Agent requests a local effect
- **WHEN** an ACP agent requests command execution or a file edit
- **THEN** the Agent Host routes the request to PermissionGate
- **AND** the request is not executed directly by the agent host or ACP client

### Requirement: Agent Host Does Not Own Terminal Rendering
Agent Host work SHALL NOT block or own terminal rendering.

#### Scenario: Agent host request is pending
- **WHEN** an agent request is waiting for response or permission
- **THEN** the terminal renderer continues independently
- **AND** terminal rendering remains outside the agent-host module


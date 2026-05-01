## MODIFIED Requirements

### Requirement: TNT Is An Agent Host
TNT SHALL host external ACP coding agents and MUST NOT behave as the agent brain in MVP.

#### Scenario: Agent interaction is started
- **WHEN** a user opens AI Mode
- **THEN** TNT connects to the currently selected external ACP agent
- **AND** TNT does not run an internal full coding-agent loop

## ADDED Requirements

### Requirement: Agent Session Lifecycle
The Agent Host SHALL maintain an agent session lifecycle that allows multiple prompts to be sent to the same agent session until the user cancels or the session ends.

#### Scenario: User sends multiple prompts
- **WHEN** the user submits multiple prompts in AI Mode
- **THEN** TNT associates them with a single agent session until the session ends
- **AND** TNT reuses the selected agent process/session where supported by the ACP flow

### Requirement: Agent Events Delivered To UI
The Agent Host SHALL deliver agent events to the AI overlay as a stream of normalized host events.

#### Scenario: Agent emits events
- **WHEN** the selected ACP agent emits messages or tool requests
- **THEN** TNT forwards them to the AI overlay as host events
- **AND** the UI does not parse raw ACP protocol messages

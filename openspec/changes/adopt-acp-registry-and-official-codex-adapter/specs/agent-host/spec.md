## ADDED Requirements

### Requirement: Registry Agents Are External Agents
Registry-installed agents SHALL remain external ACP agents hosted by TNT and MUST NOT become internal TNT agent implementations.

#### Scenario: Registry-installed agent is selected
- **WHEN** the user selects a registry-installed agent in AI Mode
- **THEN** TNT hosts it through the existing external ACP agent flow
- **AND** TNT does not add a hidden full coding-agent loop for that agent

### Requirement: Registry Agent Diagnostics Stay In AI Mode
The Agent Host SHALL surface registry-installed agent startup failures through the single AI Mode surface.

#### Scenario: Registry-installed adapter fails to start
- **WHEN** a registry-installed ACP adapter cannot start, initialize, or open a session
- **THEN** TNT shows a productized failure status in AI Mode
- **AND** raw debug logs remain gated behind debug logging rather than replacing the user-facing status

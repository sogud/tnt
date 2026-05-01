## MODIFIED Requirements

### Requirement: No ACP Implementation In Bootstrap
The bootstrap repository MUST NOT implement ACP transport, protocol handling, or agent process management; this change introduces the first working ACP client implementation.

#### Scenario: ACP implementation milestone is inspected
- **WHEN** the `implement-acp-ai-mode` change is applied
- **THEN** `Sources/TNTACP` contains a working ACP stdio client implementation
- **AND** the client can start a configured agent process and exchange JSON-RPC messages

## ADDED Requirements

### Requirement: ACP Process Transport
TNT SHALL implement an ACP stdio transport that launches the configured agent process and performs background JSON-RPC IO over standard streams.

#### Scenario: Stdio transport is used
- **WHEN** TNT starts an ACP agent configured with `transport = "stdio"`
- **THEN** TNT launches the agent subprocess
- **AND** TNT writes JSON-RPC requests to the agent's stdin
- **AND** TNT reads JSON-RPC responses and notifications from the agent's stdout

### Requirement: Cancel And Kill Support
The ACP client SHALL support canceling an in-flight request and terminating the agent process when requested by the user.

#### Scenario: User cancels an agent request
- **WHEN** the user cancels an in-flight AI request
- **THEN** TNT signals cancellation to the ACP agent if supported
- **AND** TNT stops rendering new output for the canceled request

#### Scenario: User kills the agent process
- **WHEN** the user requests to stop the selected agent session
- **THEN** TNT terminates the agent subprocess
- **AND** TNT records any termination details for diagnostics

### Requirement: Background Parsing And Dispatch
ACP message framing, parsing, and dispatch SHALL run off the main thread.

#### Scenario: Agent emits many messages
- **WHEN** an agent emits rapid JSON-RPC messages
- **THEN** TNT parses and dispatches them on background execution contexts
- **AND** terminal rendering and UI responsiveness are preserved

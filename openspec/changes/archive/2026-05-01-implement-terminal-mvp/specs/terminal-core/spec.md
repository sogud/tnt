## ADDED Requirements

### Requirement: TerminalSession Owns Session Components
The system SHALL provide a `TerminalSession` type that owns `PTYController`, `GhosttyTerminalCore`, and `OutputRingBuffer` for a single running terminal.

#### Scenario: TerminalSession boundary is reviewed
- **WHEN** maintainers inspect the terminal session implementation
- **THEN** `TerminalSession` owns PTY I/O, terminal-core state, and output tail storage for one session
- **AND** UI rendering code does not directly own or mutate terminal core state

### Requirement: TerminalSession Serializes Terminal Core Access
All `TNTGhosttyBridge` calls and terminal-core state mutations SHALL occur on a single `TerminalSession.queue` to ensure thread safety.

#### Scenario: PTY output arrives concurrently
- **WHEN** PTY read callbacks occur while the UI is active
- **THEN** the session serializes `writeVT`, `resize`, and `buildFrameSnapshot` work on `TerminalSession.queue`
- **AND** the bridge is not accessed concurrently from multiple threads

### Requirement: Immutable Frame Snapshots Are Published
The session SHALL publish only immutable `TerminalFrameSnapshot` values to the UI.

#### Scenario: UI receives terminal updates
- **WHEN** the terminal state changes due to PTY output or user input
- **THEN** the session builds a new immutable `TerminalFrameSnapshot`
- **AND** the UI renders from that snapshot without mutating terminal core state

### Requirement: OutputRingBuffer Stores Recent Lines
The system SHALL keep a rolling tail of recent terminal output lines for future context use.

#### Scenario: Output ring buffer is queried
- **WHEN** the caller requests `recentTail(lineLimit:)`
- **THEN** the buffer returns the most recent N lines up to the configured capacity
- **AND** older lines are truncated when capacity is exceeded

## MODIFIED Requirements

### Requirement: Terminal Core Boundary
`TNTCore` SHALL orchestrate terminal state without owning UI rendering, ACP transport, or PermissionGate policy decisions.

#### Scenario: Module responsibilities are reviewed
- **WHEN** a maintainer reviews the core module boundary
- **THEN** terminal state orchestration is assigned to `TNTCore` (including `TerminalSession`)
- **AND** renderer, ACP, configuration, and safety responsibilities remain in their dedicated modules

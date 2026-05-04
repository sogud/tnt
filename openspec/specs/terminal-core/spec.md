# terminal-core Specification

## Purpose
TBD - created by archiving change bootstrap-repository. Update Purpose after archive.
## Requirements
### Requirement: Terminal Core Uses libghostty-vt
TNT SHALL embed `libghostty` through `TNTGhosttyBridge`; VT emulation and terminal state SHALL be powered by `libghostty-vt`.

#### Scenario: Terminal core implementation is reviewed
- **WHEN** terminal emulation work is implemented
- **THEN** the terminal core reaches Ghostty only through `TNTGhosttyBridge`, and VT emulation/state are provided by `libghostty-vt` inside `libghostty`
- **AND** TNT does not implement a separate terminal emulator for MVP

### Requirement: Swift Isolation From libghostty
Swift modules MUST NOT import or call `libghostty` or `libghostty-vt` APIs directly. Swift may only call `TNTGhosttyBridge`.

#### Scenario: Swift source imports are reviewed
- **WHEN** Swift source files are inspected
- **THEN** they do not import `libghostty` headers or modules directly
- **AND** all terminal-core access is routed through `TNTGhosttyBridge`

### Requirement: Terminal Core Boundary
`TNTCore` SHALL orchestrate terminal state without owning UI rendering, ACP transport, or PermissionGate policy decisions.

#### Scenario: Module responsibilities are reviewed
- **WHEN** a maintainer reviews the core module boundary
- **THEN** terminal state orchestration is assigned to `TNTCore` (including `TerminalSession`)
- **AND** renderer, ACP, configuration, and safety responsibilities remain in their dedicated modules

### Requirement: Terminal Rendering Independence
Terminal core work SHALL provide data to rendering without waiting for AI or ACP work to complete.

#### Scenario: ACP agent is busy
- **WHEN** an ACP agent request is in progress
- **THEN** terminal core processing remains available to the renderer
- **AND** terminal rendering is not blocked by the ACP request

### Requirement: GhosttyTerminalCore Owns Bridge Terminal
`TNTCore` SHALL provide a Swift wrapper (`GhosttyTerminalCore`) that owns a `TNTTerminal*` created via `TNTGhosttyBridge` and destroys it safely on deinitialization.

#### Scenario: Terminal core lifecycle is exercised
- **WHEN** `GhosttyTerminalCore` is created and later released
- **THEN** it creates a `TNTTerminal*` via the bridge
- **AND** it destroys the terminal via the bridge exactly once

### Requirement: Terminal Core Exposes VT Write And Resize
`GhosttyTerminalCore` SHALL expose methods to write VT bytes and resize the terminal grid using `TNTGhosttyBridge`.

#### Scenario: VT bytes are written
- **WHEN** the caller provides VT byte data (e.g., `hello\\r\\n`)
- **THEN** the terminal core forwards the bytes to the bridge via `tnt_terminal_write_vt`

#### Scenario: Terminal is resized
- **WHEN** the caller requests a new grid size and cell pixel size
- **THEN** the terminal core forwards the resize to the bridge via `tnt_terminal_resize`
- **AND** subsequent snapshots reflect the new `cols` and `rows`

### Requirement: Frame Snapshot Is Immutable And Pointer-Free
`GhosttyTerminalCore` SHALL convert bridge frames into an immutable `TerminalFrameSnapshot` value model and MUST NOT expose raw C frame pointers to higher layers.

#### Scenario: Frame snapshot is requested
- **WHEN** the caller requests a frame snapshot
- **THEN** the terminal core calls `tnt_terminal_build_frame`
- **AND** it converts the returned `TNTFrame` into immutable Swift value types
- **AND** it frees the C frame via `tnt_frame_free` before returning

### Requirement: Frame Snapshot Model Exists
The terminal core SHALL define Swift value types:
- `TerminalFrameSnapshot` (cols, rows, cursorX, cursorY, cursorVisible, cells)
- `TerminalCell` (text, foreground, background, bold, italic, underline, inverse, isEmpty, isWide, isWideTail)
- `TerminalColor` (r, g, b, a)

#### Scenario: Snapshot model is inspected
- **WHEN** the `TNTCore` snapshot types are reviewed
- **THEN** the snapshot model fields exist as defined
- **AND** higher layers can render based on snapshot values without depending on the bridge ABI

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


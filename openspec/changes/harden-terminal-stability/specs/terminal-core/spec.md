## ADDED Requirements

### Requirement: TerminalSession Coalesces Large Output
`TerminalSession` SHALL coalesce rapid PTY output into bounded snapshot publication instead of building and publishing a full `TerminalFrameSnapshot` for every read callback when output is arriving faster than the render cadence.

#### Scenario: Large output arrives quickly
- **WHEN** a command produces sustained large output
- **THEN** terminal-core writes remain serialized on `TerminalSession.queue`
- **AND** snapshot publication is bounded to the latest terminal state
- **AND** the UI remains able to process input and redraw requests

#### Scenario: Terminal needs an immediate visual update
- **WHEN** the user resizes the terminal or sends interactive input that requires prompt visual feedback
- **THEN** the session can flush a latest snapshot without waiting for unrelated AI, ACP, context, or PermissionGate work

### Requirement: Terminal Work Is Isolated From AI And ACP
Terminal rendering inputs SHALL depend only on terminal session state and immutable frame snapshots. `TerminalSession.queue` MUST NOT synchronously wait for AI Mode, ACP client, agent-host, context-collection, or PermissionGate work.

#### Scenario: ACP agent is busy while terminal output changes
- **WHEN** an ACP agent request is running or blocked
- **THEN** PTY output continues to flow through `TerminalSession`
- **AND** terminal snapshots continue to be produced for rendering
- **AND** terminal rendering does not wait for ACP completion

### Requirement: OutputRingBuffer Is Bounded By Lines And Bytes
`OutputRingBuffer` SHALL enforce both a line capacity and a byte capacity for retained terminal output, including partial lines, so large or newline-free output cannot grow memory without bound.

#### Scenario: Output exceeds the retained line capacity
- **WHEN** terminal output contains more lines than the configured line capacity
- **THEN** the oldest retained lines are discarded
- **AND** `recentTail(lineLimit:)` returns only the bounded recent tail

#### Scenario: Output exceeds the retained byte capacity
- **WHEN** terminal output contains extremely long lines or chunks without newline separators
- **THEN** the buffer discards old retained content or trims partial content to stay within the configured byte capacity
- **AND** context collection cannot copy unbounded scrollback from the terminal session

### Requirement: Frame Snapshots Validate Bridge Shape
`GhosttyTerminalCore` SHALL validate bridge frame dimensions and cell count before converting a C frame into Swift value types.

#### Scenario: Bridge returns a malformed frame
- **WHEN** `tnt_terminal_build_frame` returns dimensions or cell storage that cannot safely represent `cols * rows` cells
- **THEN** `GhosttyTerminalCore` does not expose raw C pointers
- **AND** it frees any owned C frame allocation before returning
- **AND** it returns no snapshot rather than producing an unsafe Swift value

## ADDED Requirements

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

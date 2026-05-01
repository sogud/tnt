## ADDED Requirements

### Requirement: GhosttyTerminalCore Wrapper
`TNTCore` SHALL provide `GhosttyTerminalCore` as the Swift wrapper around `TNTGhosttyBridge`.

#### Scenario: Terminal core wrapper is inspected
- **WHEN** `Sources/TNTCore/GhosttyTerminalCore.swift` is reviewed
- **THEN** it privately owns a `TNTTerminal` pointer
- **AND** it creates the terminal through `tnt_terminal_create`
- **AND** it destroys the terminal through `tnt_terminal_destroy`
- **AND** it exposes `writeVT(data:)`, `resize(cols:rows:cellWidth:cellHeight:)`, and `buildFrameSnapshot()`

### Requirement: Terminal Frame Snapshot Model
`GhosttyTerminalCore` SHALL convert `TNTFrame` values into immutable Swift `TerminalFrameSnapshot`, `TerminalCell`, and `TerminalColor` values.

#### Scenario: Frame snapshot is built from C frame
- **WHEN** `buildFrameSnapshot()` succeeds
- **THEN** it returns a `TerminalFrameSnapshot` with `cols`, `rows`, `cursorX`, `cursorY`, `cursorVisible`, and `cells`
- **AND** each cell is represented by immutable `TerminalCell` values
- **AND** each color is represented by immutable `TerminalColor` values

### Requirement: Raw C Frames Stay Internal
`GhosttyTerminalCore` MUST NOT expose raw `TNTFrame` values, `TNTCell` buffers, or C frame pointers to UI-facing callers.

#### Scenario: Swift frame API is inspected
- **WHEN** future UI or renderer code calls `GhosttyTerminalCore`
- **THEN** it receives Swift snapshot values
- **AND** it does not receive raw C frame pointers or bridge-owned cell memory

### Requirement: Swift Frees Bridge Frames After Copy
`GhosttyTerminalCore` SHALL call `tnt_frame_free` after copying a successful C frame into Swift snapshot values.

#### Scenario: Swift frame snapshot copies cells
- **WHEN** `buildFrameSnapshot()` receives a populated `TNTFrame`
- **THEN** it copies cell data into Swift values
- **AND** it calls `tnt_frame_free` before returning or throwing from that snapshot build path

### Requirement: Swift Does Not Import libghostty Directly
Swift terminal-core files MUST NOT import upstream `libghostty` headers or modules directly.

#### Scenario: Swift imports are tested
- **WHEN** Swift source files under `Sources/` are scanned
- **THEN** no Swift file imports `libghostty` directly
- **AND** Swift terminal-core access to terminal emulation goes through `TNTGhosttyBridge`

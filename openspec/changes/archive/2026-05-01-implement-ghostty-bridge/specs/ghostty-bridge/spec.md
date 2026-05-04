## ADDED Requirements

### Requirement: Stable TNTGhosttyBridge C API
The bridge SHALL expose a TNT-owned, stable C API for terminal emulation services, including the following types and functions:
- `TNTTerminalOptions`, `TNTColor`, `TNTCell`, `TNTFrame`, and an opaque `TNTTerminal`
- `tnt_terminal_create`, `tnt_terminal_destroy`
- `tnt_terminal_write_vt`
- `tnt_terminal_resize`
- `tnt_terminal_build_frame`, `tnt_frame_free`
- `tnt_terminal_encode_key`, `tnt_terminal_encode_paste`

#### Scenario: Bridge API surface is reviewed
- **WHEN** the `TNTGhosttyBridge.h` header is inspected
- **THEN** it defines the TNT-owned API surface for terminal emulation services
- **AND** Swift callers can use the bridge without importing any `libghostty` headers

### Requirement: Frame Ownership Is Explicit
When `tnt_terminal_build_frame` succeeds, the bridge SHALL allocate `TNTFrame.cells` and the caller MUST release the allocation via `tnt_frame_free`.

#### Scenario: Frame snapshot is built and released
- **WHEN** a Swift wrapper requests a frame snapshot
- **THEN** the bridge provides a `TNTFrame` with an owned `cells` buffer
- **AND** the wrapper frees the buffer using `tnt_frame_free` without leaking memory

### Requirement: Temporary Mock Backend Is Allowed
If real `libghostty` cannot be linked, including the `libghostty-vt` terminal emulation/state layer, the bridge MAY use a `TEMPORARY_MOCK_BACKEND` behind the `TNTGhosttyBridge` API to satisfy compilation and tests. The mock backend MUST be clearly documented as temporary and MUST NOT be treated as the final terminal emulator.

#### Scenario: Real libghostty-vt is not yet wired
- **WHEN** the project builds without linking `libghostty`
- **THEN** `TNTGhosttyBridge` still provides the stable API surface
- **AND** a documented temporary backend is used to keep the bridge contract testable

## MODIFIED Requirements

### Requirement: No Bridge Implementation In Bootstrap
The repository MUST NOT implement UI, PTY, renderer, ACP transport, or AI behavior as part of the bridge implementation. The bridge implementation SHALL be limited to the `TNTGhosttyBridge` C boundary and testable terminal-core-facing behavior.

#### Scenario: Bridge scope is reviewed
- **WHEN** the bridge implementation is reviewed
- **THEN** it does not implement UI, PTY, renderer, ACP transport, or AI behavior
- **AND** it only provides the TNT-owned C API boundary used by terminal-core

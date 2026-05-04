# ghostty-bridge Specification

## Purpose
TBD - created by archiving change bootstrap-repository. Update Purpose after archive.
## Requirements
### Requirement: C Bridge Name
All `libghostty` access SHALL go through a TNT-owned C wrapper named `TNTGhosttyBridge`; VT emulation and terminal state inside that Ghostty core SHALL be powered by `libghostty-vt`.

#### Scenario: Bridge boundary is inspected
- **WHEN** terminal-core integration code is reviewed
- **THEN** `TNTGhosttyBridge` is the only wrapper boundary used for `libghostty` and the `libghostty-vt` terminal emulation/state layer
- **AND** no alternate bridge name or direct library binding is introduced

### Requirement: Swift Calls Bridge Only
Swift code SHALL call `TNTGhosttyBridge` APIs instead of `libghostty` or `libghostty-vt` APIs.

#### Scenario: Swift bridge usage is inspected
- **WHEN** Swift modules need terminal emulation services
- **THEN** those modules depend on `TNTGhosttyBridge`
- **AND** they do not depend on `libghostty` headers or symbols directly

### Requirement: Bridge Module Placeholder
The bootstrap repository SHALL include `Sources/TNTGhosttyBridge` and `Tests/TNTGhosttyBridgeTests` as the ownership locations for bridge implementation and bridge tests.

#### Scenario: Repository skeleton is inspected
- **WHEN** the bootstrap skeleton is applied
- **THEN** the bridge source directory exists at `Sources/TNTGhosttyBridge`
- **AND** the bridge test directory exists at `Tests/TNTGhosttyBridgeTests`

### Requirement: No Bridge Implementation In Bootstrap
The repository MUST NOT implement UI, PTY, renderer, ACP transport, or AI behavior as part of the bridge implementation. The bridge implementation SHALL be limited to the `TNTGhosttyBridge` C boundary and testable terminal-core-facing behavior.

#### Scenario: Bridge scope is reviewed
- **WHEN** the bridge implementation is reviewed
- **THEN** it does not implement UI, PTY, renderer, ACP transport, or AI behavior
- **AND** it only provides the TNT-owned C API boundary used by terminal-core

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


### Requirement: Ghostty Embedding Architecture Is Explicit
TNT SHALL embed Ghostty core through `libghostty` behind `TNTGhosttyBridge`; `libghostty-vt` SHALL be described as the VT parsing, terminal emulation, and terminal state layer inside the Ghostty core rather than as the only direct TNT dependency.

#### Scenario: Architecture boundary is documented
- **WHEN** TNT architecture docs or specs describe the Ghostty dependency
- **THEN** they describe the flow as Swift/AppKit to `TNTGhosttyBridge` to the `libghostty` C API to `libghostty-vt` terminal emulation/state to frame snapshots to the CoreText renderer
- **AND** they state that TNT owns UI, PTY/session management, ACP client, PermissionGate, and config
- **AND** they state that Ghostty/libghostty owns terminal emulation primitives

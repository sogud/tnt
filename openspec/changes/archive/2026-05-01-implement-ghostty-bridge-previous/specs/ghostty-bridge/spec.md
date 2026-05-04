## ADDED Requirements

### Requirement: Stable TNT Bridge API
`TNTGhosttyBridge` SHALL expose a TNT-owned C API for terminal lifecycle, VT input, resize, frame building, frame freeing, key encoding, and paste encoding.

#### Scenario: Bridge header is inspected
- **WHEN** `Sources/TNTGhosttyBridge/include/TNTGhosttyBridge.h` is reviewed
- **THEN** it declares opaque `TNTTerminal` ownership
- **AND** it declares `TNTColor`, `TNTCell`, `TNTFrame`, and `TNTTerminalOptions`
- **AND** it declares `tnt_terminal_create`, `tnt_terminal_destroy`, `tnt_terminal_write_vt`, `tnt_terminal_resize`, `tnt_terminal_build_frame`, `tnt_frame_free`, `tnt_terminal_encode_key`, and `tnt_terminal_encode_paste`

### Requirement: Bridge API Owns libghostty Boundary
All `libghostty-vt` access MUST remain private to `TNTGhosttyBridge` implementation files and MUST NOT leak upstream `libghostty` types through `TNTGhosttyBridge.h`.

#### Scenario: Public bridge API is inspected
- **WHEN** the public bridge header is reviewed
- **THEN** it contains only TNT-owned public types and functions
- **AND** it does not include or expose upstream `libghostty` headers, structs, enums, or symbols

### Requirement: Frame Memory Ownership
`tnt_terminal_build_frame` SHALL return frame cell memory that callers release only with `tnt_frame_free`.

#### Scenario: Frame snapshot is built
- **WHEN** `tnt_terminal_build_frame` returns `true`
- **THEN** `out_frame.cells` points to a frame buffer owned by the bridge API contract
- **AND** callers release that buffer by calling `tnt_frame_free`

#### Scenario: Frame is freed
- **WHEN** `tnt_frame_free` is called with a frame returned by `tnt_terminal_build_frame`
- **THEN** the bridge releases owned cell memory
- **AND** the frame no longer exposes a valid cells pointer for caller use

### Requirement: Temporary Mock Backend Is Explicit
If real `libghostty` cannot be linked in this change, including the `libghostty-vt` terminal emulation/state layer, the bridge SHALL use only a clearly marked `TEMPORARY_MOCK_BACKEND` behind the same `TNTGhosttyBridge` API.

#### Scenario: Mock backend is used
- **WHEN** `TNTGhosttyBridge.c` cannot link a real `libghostty` backend using `libghostty-vt` for terminal emulation/state
- **THEN** the implementation marks the substitute backend with `TEMPORARY_MOCK_BACKEND`
- **AND** comments document what remains to wire the real `libghostty` backend using `libghostty-vt` for terminal emulation/state
- **AND** the public `TNTGhosttyBridge.h` API remains unchanged

### Requirement: Bridge Implementation Excludes Other Layers
The bridge implementation MUST NOT implement AppKit UI, PTY shell execution, renderer behavior, ACP behavior, AI behavior, or shell integration.

#### Scenario: Bridge change is reviewed
- **WHEN** files created by this change are inspected
- **THEN** implementation is limited to `TNTGhosttyBridge` and the Swift terminal-core wrapper
- **AND** no UI, PTY, renderer, ACP, AI, or shell integration behavior is introduced

### Requirement: Bridge Tests Cover Public API
Bridge tests SHALL cover terminal creation and destruction, VT writing, frame content extraction, resize, and Swift direct-import isolation.

#### Scenario: Bridge tests are run
- **WHEN** `Tests/TNTGhosttyBridgeTests/TNTGhosttyBridgeTests.swift` is executed
- **THEN** it verifies a terminal can be created and destroyed
- **AND** it writes `hello\r\n` and verifies visible frame cells contain `hello`
- **AND** it resizes the terminal and verifies the new frame dimensions
- **AND** it fails if Swift files import `libghostty` headers or modules directly

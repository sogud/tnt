## ADDED Requirements

### Requirement: Bridge Frame Lifecycle Is Stress Tested
`TNTGhosttyBridge` frame creation and release SHALL be stress tested across repeated write, resize, snapshot, and destroy cycles to catch obvious allocation leaks and ownership mistakes.

#### Scenario: Repeated frames are built and freed
- **WHEN** a terminal repeatedly writes VT data, builds frames, and frees frames
- **THEN** every owned frame allocation is released through `tnt_frame_free`
- **AND** no raw frame pointer is exposed to Swift after the frame has been freed

#### Scenario: Terminal is destroyed after frame churn
- **WHEN** a `TNTTerminal` is destroyed after repeated frame creation and resize cycles
- **THEN** its grid storage is released
- **AND** destroying the terminal does not require any higher Swift layer to free bridge-internal storage

### Requirement: Bridge Rejects Invalid Terminal Dimensions
`TNTGhosttyBridge` SHALL reject invalid terminal creation or resize dimensions that cannot safely allocate a grid.

#### Scenario: Resize receives zero dimension
- **WHEN** `tnt_terminal_resize` receives zero columns or zero rows
- **THEN** it returns failure
- **AND** the existing terminal grid remains valid

#### Scenario: Grid allocation would overflow
- **WHEN** terminal dimensions would overflow the bridge's grid byte calculation
- **THEN** the bridge returns failure
- **AND** it does not allocate a partial or unsafe frame/grid

### Requirement: Bridge Ownership Boundary Remains C Only
All `libghostty-vt` or temporary mock backend memory ownership SHALL remain behind `TNTGhosttyBridge`; Swift callers SHALL only receive opaque terminal handles or copied frame values through `GhosttyTerminalCore`.

#### Scenario: Swift source is inspected
- **WHEN** Swift source files are reviewed after the hardening change
- **THEN** they do not import or bind `libghostty` directly
- **AND** they do not store `TNTFrame.cells` pointers beyond the snapshot conversion call

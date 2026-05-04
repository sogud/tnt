## ADDED Requirements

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
- **THEN** terminal state orchestration is assigned to `TNTCore`
- **AND** renderer, ACP, configuration, and safety responsibilities remain in their dedicated modules

### Requirement: Terminal Rendering Independence
Terminal core work SHALL provide data to rendering without waiting for AI or ACP work to complete.

#### Scenario: ACP agent is busy
- **WHEN** an ACP agent request is in progress
- **THEN** terminal core processing remains available to the renderer
- **AND** terminal rendering is not blocked by the ACP request

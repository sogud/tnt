## ADDED Requirements

### Requirement: Terminal Core Remains Isolated From Vendored Ghostty
`TNTCore` SHALL continue to depend only on `TNTGhosttyBridge` for terminal emulation services even when Ghostty source is vendored locally.

#### Scenario: Terminal core dependency graph is reviewed
- **WHEN** Ghostty source has been vendored for bridge work
- **THEN** `TNTCore` still depends on `TNTGhosttyBridge` rather than Ghostty headers, Zig modules, `libghostty`, or `libghostty-vt` internals
- **AND** `GhosttyTerminalCore` remains the Swift owner of the bridge terminal lifetime

### Requirement: Ghostty Access Remains Serialized By TerminalSession
All calls from `TerminalSession` into `TNTGhosttyBridge` SHALL remain serialized on `TerminalSession.queue` regardless of whether the bridge uses a temporary backend, a linked Ghostty library, or a TNT-owned shim over vendored Ghostty source.

#### Scenario: Bridge backend changes
- **WHEN** the bridge backend changes from temporary code to real Ghostty-backed code
- **THEN** `writeVT`, `resize`, and `buildFrameSnapshot` work remain serialized on `TerminalSession.queue`
- **AND** renderer, ACP, Agent, plugin, and PermissionGate work do not synchronously block terminal-core mutation

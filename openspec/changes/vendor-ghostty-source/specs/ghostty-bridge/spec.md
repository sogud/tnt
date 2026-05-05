## ADDED Requirements

### Requirement: Vendored Ghostty Source Is Private To Bridge
The repository SHALL allow a pinned Ghostty source snapshot to be vendored for bridge implementation work, and that vendored source MUST remain private to `TNTGhosttyBridge` and TNT-owned shim code.

#### Scenario: Vendored source boundary is reviewed
- **WHEN** vendored Ghostty source is added to the repository
- **THEN** Swift modules do not import Ghostty headers, Zig modules, `libghostty`, or `libghostty-vt` internals directly
- **AND** Ghostty source usage is reachable from Swift only through `TNTGhosttyBridge`

### Requirement: Ghostty Vendor Provenance Is Recorded
The vendored Ghostty source SHALL include metadata documenting the upstream version or commit, source URL, date vendored, local build requirements, and update procedure.

#### Scenario: Vendor metadata is inspected
- **WHEN** maintainers inspect the vendored Ghostty dependency
- **THEN** they can identify the exact upstream source revision used by TNT
- **AND** they can follow documented steps to refresh or rebuild the dependency

### Requirement: Ghostty Build Artifacts Are Explicit
The bridge build SHALL use explicit local Ghostty build artifacts or an explicit install prefix rather than silently relying on an installed Ghostty.app bundle.

#### Scenario: Bridge build configuration is reviewed
- **WHEN** `TNTGhosttyBridge` is configured to use real Ghostty artifacts
- **THEN** the build references a documented local artifact path or install prefix
- **AND** it does not depend on Ghostty.app as the library source

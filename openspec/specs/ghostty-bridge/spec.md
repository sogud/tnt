# ghostty-bridge Specification

## Purpose
TBD - created by archiving change bootstrap-repository. Update Purpose after archive.
## Requirements
### Requirement: C Bridge Name
All `libghostty-vt` access SHALL go through a C wrapper named `TNTGhosttyBridge`.

#### Scenario: Bridge boundary is inspected
- **WHEN** terminal-core integration code is reviewed
- **THEN** `TNTGhosttyBridge` is the only wrapper boundary used for `libghostty-vt`
- **AND** no alternate bridge name or direct library binding is introduced

### Requirement: Swift Calls Bridge Only
Swift code SHALL call `TNTGhosttyBridge` APIs instead of `libghostty` APIs.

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
The bootstrap change MUST NOT implement actual `libghostty-vt` integration.

#### Scenario: Bootstrap bridge files are inspected
- **WHEN** the initial skeleton is reviewed
- **THEN** no working `libghostty-vt` calls are present
- **AND** future bridge implementation remains a separate change


# renderer Specification

## Purpose
TBD - created by archiving change bootstrap-repository. Update Purpose after archive.
## Requirements
### Requirement: MVP Renderer Technology
TNT SHALL use CoreGraphics and CoreText for the first terminal renderer.

#### Scenario: Renderer implementation is reviewed
- **WHEN** renderer implementation begins
- **THEN** terminal text drawing is implemented with CoreGraphics and CoreText
- **AND** the MVP renderer does not require Metal

### Requirement: No Metal In MVP
TNT MUST NOT implement Metal rendering in MVP.

#### Scenario: Renderer dependencies are inspected
- **WHEN** MVP renderer code and dependencies are reviewed
- **THEN** Metal renderer implementation is absent
- **AND** CoreGraphics/CoreText remain the renderer path

### Requirement: Renderer Does Not Wait For AI
Terminal rendering SHALL never wait for AI, ACP, agent-host, context-collection, or PermissionGate work to complete.

#### Scenario: AI work is active
- **WHEN** AI Mode or ACP work is active
- **THEN** the renderer continues to render terminal state from the terminal core
- **AND** rendering does not block on AI or ACP completion

### Requirement: Renderer Module Placeholder
The bootstrap repository SHALL include `Sources/TNTRenderer` and `Tests/TNTRendererTests` as the ownership locations for renderer implementation and tests.

#### Scenario: Repository skeleton is inspected
- **WHEN** the bootstrap skeleton is applied
- **THEN** the renderer source directory exists at `Sources/TNTRenderer`
- **AND** the renderer test directory exists at `Tests/TNTRendererTests`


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

#### Scenario: Repository renderer ownership is inspected
- **WHEN** the terminal MVP renderer is implemented
- **THEN** renderer code exists in `Sources/TNTRenderer` (e.g., `TerminalRenderer.swift`, `TextRunBuilder.swift`, `FontMetrics.swift`)
- **AND** renderer tests exist in `Tests/TNTRendererTests`

### Requirement: Renderer Draws Terminal Snapshot
The renderer SHALL draw a `TerminalFrameSnapshot` including background, cell backgrounds, monospaced glyphs, and cursor.

#### Scenario: Snapshot is rendered
- **WHEN** the renderer receives a `TerminalFrameSnapshot` with cells and cursor position
- **THEN** it draws the terminal background
- **AND** it draws cell background colors where present
- **AND** it draws monospaced text glyphs using CoreText
- **AND** it draws a cursor at the snapshot cursor position when `cursorVisible` is true

### Requirement: Renderer Supports Resize
The renderer SHALL support grid resize and redraw with the new `cols` and `rows` without crashing.

#### Scenario: Terminal grid is resized
- **WHEN** the terminal session produces snapshots with a different grid size
- **THEN** the renderer redraws the new grid correctly
- **AND** it does not crash when snapshot sizes change


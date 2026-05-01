## ADDED Requirements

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

## MODIFIED Requirements

### Requirement: Renderer Module Placeholder
The bootstrap repository SHALL include `Sources/TNTRenderer` and `Tests/TNTRendererTests` as the ownership locations for renderer implementation and tests.

#### Scenario: Repository renderer ownership is inspected
- **WHEN** the terminal MVP renderer is implemented
- **THEN** renderer code exists in `Sources/TNTRenderer` (e.g., `TerminalRenderer.swift`, `TextRunBuilder.swift`, `FontMetrics.swift`)
- **AND** renderer tests exist in `Tests/TNTRendererTests`

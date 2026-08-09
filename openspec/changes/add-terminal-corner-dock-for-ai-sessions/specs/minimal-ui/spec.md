## ADDED Requirements

### Requirement: Terminal-Native Corner Dock Affordance
TNT SHALL allow a small terminal-native corner dock for AI status and AI session discoverability while preserving the terminal as the primary UI surface.

#### Scenario: Main terminal window is inspected
- **WHEN** the main terminal window is visible
- **THEN** the terminal surface remains the dominant content
- **AND** the corner dock is visually quieter than terminal output
- **AND** no persistent toolbar, sidebar, bottom bar, dashboard, or multi-mode AI control surface is shown

#### Scenario: Dock exposes AI entry points
- **WHEN** the corner dock is expanded
- **THEN** it provides only minimal AI Mode and AI session controls
- **AND** it does not expose Command, Explain, Fix, or Agent as separate top-level modes

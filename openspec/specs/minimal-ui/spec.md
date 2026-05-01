# minimal-ui Specification

## Purpose
TBD - created by archiving change bootstrap-repository. Update Purpose after archive.
## Requirements
### Requirement: Terminal-First Default UI
TNT SHALL default to a normal terminal state where the terminal is the primary UI surface.

#### Scenario: Default state is opened
- **WHEN** TNT starts in its default state
- **THEN** the user is presented with a terminal-first interface
- **AND** AI controls are not the primary visual surface

### Requirement: Single Visible AI Mode
TNT SHALL expose only one minimal AI Mode to the user, opened by the configured AI Mode keybinding.

#### Scenario: AI Mode is requested
- **WHEN** the user presses the configured `ai_mode` keybinding
- **THEN** TNT opens one minimal AI Mode surface
- **AND** TNT does not ask the user to choose Command, Explain, Fix, or Agent modes

### Requirement: No Top-Level Agent Mode Tabs
TNT MUST NOT expose Command, Explain, Fix, or Agent as separate top-level UI modes, buttons, tabs, or panels in MVP.

#### Scenario: UI mode list is inspected
- **WHEN** a maintainer reviews visible MVP UI entry points
- **THEN** only the normal terminal state and one AI Mode are visible user-facing modes
- **AND** specialized agent actions are not represented as top-level UI modes

### Requirement: AI Complexity Is Internal
TNT SHALL keep AI and ACP complexity internal to AI Mode instead of exposing multiple agent workflow buttons or tabs.

#### Scenario: Agent capability surface is rendered
- **WHEN** AI Mode is visible
- **THEN** TNT presents a minimal host surface for interacting with the configured agent
- **AND** TNT does not expose internal routing, tool, or workflow complexity as separate primary controls


## MODIFIED Requirements

### Requirement: Single Terminal Window Shell
TNT SHALL present native macOS terminal window shells whose primary content is the terminal surface or terminal pane layout.

#### Scenario: App launches
- **WHEN** TNT launches
- **THEN** it opens one terminal-first window
- **AND** the terminal surface occupies the primary content area
- **AND** no sidebar, dashboard, or multi-mode control surface is shown

#### Scenario: Additional terminal organization is used
- **WHEN** the user creates additional terminal windows, tabs, or split panes
- **THEN** those surfaces remain terminal-first organization primitives
- **AND** they do not introduce a dashboard, workspace shell, or alternate AI mode

### Requirement: Ghostty-Like Minimal Terminal Chrome
TNT SHALL keep the main terminal window visually minimal: the terminal surface remains dominant, native title chrome is quiet, and persistent UI furniture is limited to subtle status, hint, tab, and split affordances.

#### Scenario: Main window visual hierarchy is inspected
- **WHEN** the terminal window is visible
- **THEN** the terminal content is the dominant visual surface
- **AND** no sidebar, dashboard, or multi-mode toolbar competes with the terminal
- **AND** native tab and split affordances, when visible, remain visually quieter than terminal output
- **AND** any persistent hint chrome remains visually quieter than terminal output

## ADDED Requirements

### Requirement: Terminal Organization Is Not AI Mode
Terminal windows, tabs, and split panes SHALL be treated as terminal organization primitives and MUST NOT create additional visible AI modes.

#### Scenario: Terminal tabs and splits are visible
- **WHEN** the user creates terminal tabs or split panes
- **THEN** TNT still exposes only one visible AI Mode surface
- **AND** Command, Explain, Fix, or Agent are not added as top-level UI modes, buttons, tabs, or panels

## ADDED Requirements

### Requirement: Single Terminal Window Shell
TNT SHALL present a single native macOS window whose primary content is the terminal surface.

#### Scenario: App launches
- **WHEN** TNT launches
- **THEN** it opens one terminal-first window
- **AND** the terminal surface occupies the primary content area
- **AND** no sidebar, dashboard, or multi-mode control surface is shown

### Requirement: Minimal Top Bar
TNT SHALL show a minimal top bar that displays "TNT" and may include a subtle AI entry point indicator without exposing multiple AI modes.

#### Scenario: Window chrome is inspected
- **WHEN** the user views the top bar
- **THEN** the top bar shows "TNT"
- **AND** it does not expose Command / Explain / Fix / Agent as separate top-level modes

### Requirement: Bottom Hint Bar
TNT SHALL show a bottom hint that reads "Press Cmd+K for AI".

#### Scenario: Terminal window is visible
- **WHEN** the window is rendered
- **THEN** a bottom hint bar is visible
- **AND** it displays the text "Press Cmd+K for AI"

### Requirement: Keyboard Input Routes To Terminal
Normal key input and paste actions SHALL be routed to the running terminal session.

#### Scenario: User types in the terminal
- **WHEN** the terminal window is focused and the user types normal text keys
- **THEN** TNT writes the typed input to the PTY
- **AND** the terminal output is rendered in response

#### Scenario: User pastes text
- **WHEN** the user pastes text while the terminal is focused
- **THEN** TNT writes the pasted text to the PTY
- **AND** the paste does not block terminal rendering

### Requirement: Cmd+K Reserved For AI Overlay Placeholder
Cmd+K SHALL be reserved for a future AI overlay and MAY open a placeholder overlay in this milestone.

#### Scenario: User presses Cmd+K
- **WHEN** the user presses Cmd+K
- **THEN** TNT toggles a minimal placeholder AI overlay (or no-op placeholder)
- **AND** the terminal surface remains the primary UI

### Requirement: Escape Closes Placeholder Overlay
If a placeholder AI overlay is visible, Esc SHALL close it.

#### Scenario: Overlay is dismissed
- **WHEN** the placeholder overlay is visible and the user presses Esc
- **THEN** the overlay is closed
- **AND** focus returns to normal terminal input

## MODIFIED Requirements

### Requirement: Cmd+K Reserved For AI Overlay Placeholder
Cmd+K SHALL open and close the minimal AI overlay.

#### Scenario: User presses Cmd+K
- **WHEN** the user presses Cmd+K
- **THEN** TNT opens the minimal AI overlay if it is closed
- **AND** TNT closes the minimal AI overlay if it is open
- **AND** the terminal surface remains the primary UI

### Requirement: Escape Closes Placeholder Overlay
If the AI overlay is visible, Esc SHALL close it.

#### Scenario: Overlay is dismissed
- **WHEN** the AI overlay is visible and the user presses Esc
- **THEN** the overlay is closed
- **AND** focus returns to normal terminal input

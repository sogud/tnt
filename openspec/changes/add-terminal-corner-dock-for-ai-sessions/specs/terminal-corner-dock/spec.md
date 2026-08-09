## ADDED Requirements

### Requirement: Terminal Corner Dock
TNT SHALL provide a quiet terminal corner dock that exposes AI status and AI session entry controls without becoming a toolbar, sidebar, bottom bar, dashboard, or additional AI surface.

#### Scenario: Terminal starts with dock available
- **WHEN** a terminal pane is visible
- **THEN** a minimal corner dock affordance is available in the terminal surface
- **AND** the terminal content remains the dominant visual surface
- **AND** the dock does not display a persistent shortcut hint or text-heavy toolbar

#### Scenario: Dock is inactive
- **WHEN** AI Mode is inactive and the pointer is not hovering the dock
- **THEN** the dock presents only a minimal status affordance
- **AND** the affordance is visually quieter than terminal output

### Requirement: Dock Expansion
The terminal corner dock SHALL reveal AI session actions only when the user hovers, focuses, or activates AI-related interaction.

#### Scenario: User hovers dock
- **WHEN** the user moves the pointer over the corner dock
- **THEN** TNT reveals icon controls for AI Mode, AI sessions, and new AI session
- **AND** the controls remain inside the terminal corner area
- **AND** no full-height sidebar or persistent toolbar is shown

#### Scenario: AI Mode is active
- **WHEN** AI Mode is active
- **THEN** the dock may show compact AI status text such as `thinking`, `typing`, `waiting`, or `failed`
- **AND** the status text does not replace or obscure the AI alternate screen content

### Requirement: Dock Controls
The terminal corner dock SHALL expose only the controls required for AI discoverability and AI session management in this change.

#### Scenario: Dock controls are inspected
- **WHEN** the dock is expanded
- **THEN** it exposes controls for entering AI Mode, opening AI sessions, and creating a new AI session
- **AND** it does not expose Command, Explain, Fix, Agent, dashboard, workspace, or unrelated settings modes

### Requirement: Native Accessibility
The terminal corner dock MUST provide native accessibility labels, keyboard focus behavior, and tooltips for each icon control.

#### Scenario: Accessibility inspector reads controls
- **WHEN** assistive technology inspects the dock controls
- **THEN** each control has a meaningful label that describes its action
- **AND** the controls can be reached and activated without relying only on pointer hover

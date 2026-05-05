## MODIFIED Requirements

### Requirement: Single Visible AI Mode
TNT SHALL expose only one minimal AI Mode to the user, opened by the configured AI Mode keybinding, and that AI Mode SHALL render as a terminal-native alternate screen inside the focused terminal surface.

#### Scenario: AI Mode is requested
- **WHEN** the user presses the configured `ai_mode` keybinding
- **THEN** TNT opens one minimal AI Mode surface
- **AND** the surface is the focused terminal pane's AI alternate screen
- **AND** TNT does not ask the user to choose Command, Explain, Fix, or Agent modes

### Requirement: AI Mode Uses Terminal-Surface Input
AI Mode SHALL be a transient terminal-native alternate screen inside the terminal surface instead of an AppKit text field, cursor-anchored overlay, shell passive block, bottom form, or floating panel.

#### Scenario: AI Mode is active
- **WHEN** the user opens AI Mode with the configured `ai_mode` keybinding
- **THEN** keyboard focus remains on the terminal surface
- **AND** TNT switches visible content from the shell surface to the AI alternate screen for that pane
- **AND** typed prompt text is drawn using terminal font, color, background, and cursor styling
- **AND** prompt input is not written to the PTY while AI Mode is active
- **AND** no `ai ›` prefix, placeholder, button, border, card, bottom bar, shortcut hint, or floating text field is shown

#### Scenario: AI Mode prompt is submitted
- **WHEN** the user presses Return while AI Mode contains prompt text
- **THEN** TNT sends the prompt to the configured ACP agent
- **AND** the AI alternate screen displays structured terminal-style AI status such as starting, thinking, typing, waiting for approval, failed, or done
- **AND** agent replies are drawn in the AI alternate screen without cards, shadows, or form controls
- **AND** agent replies do not enter PTY scrollback

#### Scenario: AI Mode is dismissed
- **WHEN** the user presses Esc while AI Mode is active
- **THEN** active AI input is closed
- **AND** TNT returns to the live PTY-backed shell surface
- **AND** normal keyboard input returns to the PTY-backed terminal session
- **AND** any recent AI reply remains available only by reopening AI Mode rather than as a passive shell-surface block

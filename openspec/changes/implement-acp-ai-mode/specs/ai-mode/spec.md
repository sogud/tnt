## ADDED Requirements

### Requirement: Cmd+K Opens AI Overlay
TNT SHALL open a minimal native AI overlay when the user presses the configured AI Mode keybinding.

#### Scenario: User opens AI Mode
- **WHEN** the terminal window is focused and the user presses Cmd+K
- **THEN** TNT presents an AI overlay above the terminal surface
- **AND** the terminal remains visible behind the overlay

### Requirement: Esc Closes AI Overlay
If the AI overlay is visible, TNT SHALL close it when the user presses Esc.

#### Scenario: User dismisses AI overlay
- **WHEN** the AI overlay is visible and the user presses Esc
- **THEN** TNT closes the AI overlay
- **AND** focus returns to normal terminal input

### Requirement: Enter Submits Prompt
The AI overlay SHALL allow the user to enter natural-language text and submit it to the active ACP agent.

#### Scenario: User submits prompt
- **WHEN** the AI overlay input contains text and the user presses Enter
- **THEN** TNT sends the prompt to the active ACP agent
- **AND** TNT renders subsequent agent events in the overlay

### Requirement: Compact Agent Selector
The AI overlay SHALL provide a compact way to view and change the currently selected agent without exposing multiple AI modes.

#### Scenario: User changes selected agent
- **WHEN** the AI overlay is visible and the user selects a different configured agent
- **THEN** TNT updates the active agent selection for subsequent prompts
- **AND** TNT does not expose Command / Explain / Fix / Agent tabs or mode buttons

### Requirement: Streaming Agent Event Rendering
The AI overlay SHALL render agent output as a stream of events so partial responses can be displayed as they arrive.

#### Scenario: Agent streams output
- **WHEN** the ACP agent emits incremental messages for a submitted prompt
- **THEN** TNT renders the messages incrementally in the overlay
- **AND** the terminal renderer remains responsive during streaming

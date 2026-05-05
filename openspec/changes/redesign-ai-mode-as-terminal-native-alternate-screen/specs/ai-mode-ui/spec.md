## ADDED Requirements

### Requirement: AI Mode Uses Terminal-Native Alternate Screen
AI Mode SHALL render as a terminal-native alternate screen inside the focused terminal surface instead of as a cursor-anchored overlay, AppKit text field, bottom form, floating panel, card, or shell-surface passive block.

#### Scenario: AI Mode is entered
- **WHEN** the user presses the configured `ai_mode` keybinding while a terminal pane is focused
- **THEN** TNT switches that terminal pane from the shell surface to an AI alternate screen
- **AND** keyboard focus remains on the terminal surface
- **AND** the shell session remains alive in the background
- **AND** no AppKit text field, bottom form, floating panel, card, border, or persistent shortcut hint is shown

#### Scenario: AI Mode is rendered
- **WHEN** AI Mode is active
- **THEN** TNT renders AI content using the same terminal font, cell metrics, theme background, foreground colors, and cursor style as the terminal surface
- **AND** AI layout is owned by the AI screen state rather than the shell cursor position

### Requirement: AI Mode Separates Conversation From PTY Output
AI Mode SHALL keep user AI prompts, assistant replies, AI status, and AI errors outside the PTY stream and outside shell scrollback.

#### Scenario: User submits an AI prompt
- **WHEN** the user presses Return while AI Mode has draft text
- **THEN** TNT sends the prompt to the configured ACP agent
- **AND** TNT does not write the prompt text to the PTY
- **AND** TNT does not append the prompt to shell scrollback

#### Scenario: Assistant reply is received
- **WHEN** the ACP agent streams or returns assistant text
- **THEN** TNT renders the assistant text in the AI alternate screen conversation
- **AND** TNT does not write the assistant text to the PTY
- **AND** TNT does not append the assistant text to shell scrollback

### Requirement: AI Mode Provides Structured Status
AI Mode SHALL expose agent lifecycle state as structured terminal-native status separate from assistant body text.

#### Scenario: Agent is starting
- **WHEN** TNT is launching or initializing the configured ACP agent
- **THEN** the AI alternate screen shows a concise starting status
- **AND** the status is not appended as assistant body text

#### Scenario: Agent is thinking or typing
- **WHEN** TNT is waiting for the agent response or receiving assistant output
- **THEN** the AI alternate screen shows a concise thinking or typing status
- **AND** the status remains visually distinct from assistant body text

#### Scenario: Agent fails
- **WHEN** ACP startup, initialization, transport, or request handling fails
- **THEN** the AI alternate screen shows a concise productized failure message
- **AND** debug protocol lines, raw stderr spam, and internal transport events are not shown to normal users unless debug mode is enabled

#### Scenario: Agent waits for approval
- **WHEN** the ACP agent requests a PermissionGate-controlled action
- **THEN** the AI alternate screen shows a waiting-for-approval status
- **AND** the action is not executed until PermissionGate approves it

### Requirement: AI Mode Returns To Shell Cleanly
AI Mode SHALL allow the user to return to the live shell surface without losing shell state or polluting shell output.

#### Scenario: AI Mode is dismissed
- **WHEN** the user presses Esc or toggles the configured `ai_mode` keybinding while AI Mode is active
- **THEN** TNT returns the pane to the shell surface
- **AND** normal keyboard input is routed to the PTY again
- **AND** the shell surface reflects the latest terminal session state
- **AND** AI conversation text is not visible as a shell-surface passive block

#### Scenario: AI Mode is reopened
- **WHEN** the user reopens AI Mode in the same terminal pane
- **THEN** TNT restores the pane's current AI conversation and draft state when available
- **AND** the restored conversation remains separate from PTY scrollback

### Requirement: AI Mode Supports Minimal Terminal Input
AI Mode SHALL support a minimal terminal-style input loop for composing and submitting prompts.

#### Scenario: User types in AI Mode
- **WHEN** AI Mode is active and the user types normal text keys
- **THEN** TNT appends the text to the AI draft
- **AND** TNT does not write those keys to the PTY

#### Scenario: User edits AI draft
- **WHEN** AI Mode is active and the user presses Backspace
- **THEN** TNT removes text from the AI draft
- **AND** the shell PTY does not receive the Backspace key

#### Scenario: User submits empty draft
- **WHEN** AI Mode is active and the user presses Return with no draft text
- **THEN** TNT remains in AI Mode
- **AND** no ACP prompt request is sent

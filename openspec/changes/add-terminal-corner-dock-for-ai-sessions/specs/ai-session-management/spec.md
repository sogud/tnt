## ADDED Requirements

### Requirement: Multiple AI Sessions
TNT SHALL support multiple in-memory AI sessions so independent AI conversations do not share drafts, transcripts, status, or ACP conversation state accidentally.

#### Scenario: User creates a new AI session
- **WHEN** the user creates a new AI session from the corner dock
- **THEN** TNT creates a distinct AI session identity
- **AND** the new session starts with an empty draft and transcript
- **AND** existing AI sessions remain available

#### Scenario: User switches AI sessions
- **WHEN** the user switches from one AI session to another
- **THEN** TNT displays the selected session's draft, transcript, and status
- **AND** the previously selected session preserves its own draft, transcript, and status

### Requirement: Terminal Pane Binding
An AI session SHALL be optionally bound to a terminal pane or terminal session context without becoming the terminal session itself.

#### Scenario: AI Mode opens from a focused pane
- **WHEN** the user opens AI Mode from a focused terminal pane
- **THEN** TNT selects the pane's current AI session if one exists
- **AND** TNT creates and binds a new AI session if no session exists for that pane
- **AND** shell input and PTY ownership remain unchanged

#### Scenario: User changes focused terminal pane
- **WHEN** the user focuses a different terminal pane
- **THEN** TNT resolves AI Mode and dock status against that pane's current AI session binding
- **AND** AI session state from the previous pane is not merged into the new pane

### Requirement: Session-Scoped Drafts
AI prompt drafts MUST be scoped to the selected AI session.

#### Scenario: Draft exists in one session
- **WHEN** the user types a draft in one AI session and switches to another AI session
- **THEN** the draft remains with the original session
- **AND** the selected session shows its own draft state

### Requirement: Session-Scoped Status
AI status SHALL be scoped to the session that owns the active request or pending permission flow.

#### Scenario: One session is waiting for an agent response
- **WHEN** one AI session is waiting for an ACP response
- **THEN** TNT shows that status on that session
- **AND** other AI sessions do not inherit the waiting status

#### Scenario: One session fails
- **WHEN** an AI session receives an ACP startup, transport, timeout, or protocol error
- **THEN** TNT records the failure on that AI session
- **AND** the failure does not overwrite other AI sessions' status

### Requirement: Closing AI Sessions
TNT SHALL allow closing an AI session without closing the terminal pane, tab, window, or PTY-backed shell.

#### Scenario: User closes AI session
- **WHEN** the user closes an AI session from the session UI
- **THEN** TNT removes or marks that AI session closed
- **AND** the terminal pane and shell continue running
- **AND** normal terminal input remains routed to the PTY outside AI Mode

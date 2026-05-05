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

### Requirement: No Persistent AI Shortcut Hint
TNT MUST NOT show a persistent bottom shortcut hint in the main terminal window.

#### Scenario: Terminal window is visible
- **WHEN** the window is rendered
- **THEN** the terminal surface reaches the bottom of the window
- **AND** no persistent "Press ... for AI" hint is shown

### Requirement: Ghostty-Like Minimal Terminal Chrome
TNT SHALL keep the main terminal window visually minimal: the terminal surface remains dominant, native title chrome is quiet, and persistent UI furniture is limited to subtle status/hint affordances.

#### Scenario: Main window visual hierarchy is inspected
- **WHEN** the terminal window is visible
- **THEN** the terminal content is the dominant visual surface
- **AND** no sidebar, dashboard, tab strip, or multi-mode toolbar competes with the terminal
- **AND** any persistent hint chrome remains visually quieter than terminal output

### Requirement: Native Settings Window
TNT SHALL expose configuration through a native macOS Settings window without adding new top-level AI modes or alternate terminal surfaces.

#### Scenario: Settings window is opened
- **WHEN** the user opens Settings
- **THEN** TNT shows a native utility window for `config.ghostty` and `tnt.toml` ownership
- **AND** it does not expose Command, Explain, Fix, or Agent as separate top-level modes
- **AND** it does not replace the terminal-first main window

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

### Requirement: AI Mode Uses Terminal-Surface Input
AI Mode SHALL be a transient terminal-surface input layer instead of an AppKit text field, overlay, bottom form, or floating panel.

#### Scenario: AI Mode is active
- **WHEN** the user opens AI Mode with the configured `ai_mode` keybinding
- **THEN** keyboard focus remains on the terminal surface
- **AND** typed prompt text is drawn at the current terminal cursor position using terminal font, color, background, and cursor styling
- **AND** prompt input is not written to the PTY until AI Mode is dismissed
- **AND** no `ai ›` prefix, placeholder, button, border, card, or shortcut hint is shown
- **AND** the active input line has a terminal-native visual affordance such as a subtle tint, accent rail, and dim `codex` status

#### Scenario: AI Mode prompt is submitted
- **WHEN** the user presses Return while AI Mode contains prompt text
- **THEN** TNT sends the prompt to the configured ACP agent
- **AND** the terminal surface displays lightweight terminal-style AI status such as `codex thinking...` or `codex typing...`
- **AND** agent replies are drawn in a terminal-native read-only block without cards, shadows, or form controls

#### Scenario: AI Mode is dismissed
- **WHEN** the user presses Esc while AI Mode is active
- **THEN** active AI input is closed
- **AND** normal keyboard input returns to the PTY-backed terminal session
- **AND** any recent AI reply may remain visible as a passive read-only terminal-native block that does not enter PTY scrollback

### Requirement: Settings Remains Auxiliary
TNT Settings SHALL be an auxiliary native preferences window and MUST NOT become a dashboard, terminal replacement, or additional top-level AI mode.

#### Scenario: Settings is used
- **WHEN** the user opens and edits Settings
- **THEN** the terminal-first main window remains the product's primary UI
- **AND** Settings does not add tabs, splits, dashboards, or Command/Explain/Fix/Agent modes

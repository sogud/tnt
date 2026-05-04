## ADDED Requirements

### Requirement: Terminal Pane Leaf Ownership
TNT SHALL model each visible terminal pane as an independent terminal leaf that owns exactly one terminal surface, terminal session, PTY lifecycle, and Ghostty-backed terminal state through the existing TNT terminal boundaries.

#### Scenario: Pane ownership is inspected
- **WHEN** a terminal pane is created
- **THEN** it owns one `TerminalSurfaceView`
- **AND** it owns one `TerminalSession`
- **AND** it owns one PTY-backed shell lifecycle
- **AND** it uses Ghostty terminal state only through `TNTGhosttyBridge` and the Swift terminal-core wrapper

### Requirement: Native Multiple Terminal Windows
TNT SHALL support creating additional terminal windows using native macOS window controllers without introducing a dashboard or workspace shell.

#### Scenario: New terminal window is requested
- **WHEN** the user invokes the new window command
- **THEN** TNT opens another terminal-first native macOS window
- **AND** the new window contains an independent initial terminal pane
- **AND** the existing windows continue running their own sessions independently

### Requirement: Native Terminal Tabs
TNT SHALL support terminal tabs as terminal organization primitives, preferably by reusing native AppKit tabbing behavior where practical.

#### Scenario: New terminal tab is requested
- **WHEN** the user invokes the new tab command in a terminal window
- **THEN** TNT creates a new terminal tab in that window
- **AND** the new tab contains an independent initial terminal pane
- **AND** switching tabs restores focus to that tab's focused terminal pane

### Requirement: Horizontal And Vertical Split Panes
TNT SHALL support splitting the focused terminal pane horizontally and vertically using native AppKit split-view primitives where practical.

#### Scenario: Split right is requested
- **WHEN** the user invokes split right while a terminal pane is focused
- **THEN** TNT replaces the focused pane leaf with a left/right split
- **AND** one side keeps the existing terminal pane
- **AND** the other side contains a new independent terminal pane

#### Scenario: Split down is requested
- **WHEN** the user invokes split down while a terminal pane is focused
- **THEN** TNT replaces the focused pane leaf with a top/bottom split
- **AND** one side keeps the existing terminal pane
- **AND** the other side contains a new independent terminal pane

### Requirement: Focused Pane Receives Terminal Input
TNT SHALL route normal terminal input, paste, copy, resize, and AI context collection to the focused terminal pane rather than to a global terminal session.

#### Scenario: User types with split panes visible
- **WHEN** multiple terminal panes are visible and one pane is focused
- **THEN** normal keyboard input is written only to the focused pane's terminal session
- **AND** other visible panes do not receive the input

#### Scenario: AI Mode is opened with split panes visible
- **WHEN** the user opens the single AI Mode surface while a pane is focused
- **THEN** AI Mode uses the focused pane's terminal session for terminal context
- **AND** AI Mode remains one visible surface rather than creating pane-specific AI modes

### Requirement: Pane Resize Propagates To Its Session
TNT SHALL resize each pane's terminal grid and PTY independently when its native split or tab layout changes size.

#### Scenario: Split divider is moved
- **WHEN** the user resizes a split divider
- **THEN** each affected pane recalculates its terminal grid size
- **AND** each pane resizes only its own terminal session and PTY

### Requirement: Pane Close Terminates Only That Pane
TNT SHALL close a focused pane by terminating only that pane's terminal session and removing only that pane from its tab layout.

#### Scenario: Focused split pane is closed
- **WHEN** a focused pane in a split layout is closed
- **THEN** TNT terminates that pane's PTY-backed session
- **AND** sibling panes continue running
- **AND** the split layout collapses without closing the whole window unless no terminal pane remains

### Requirement: No Multiplexer Command Injection
TNT MUST NOT implement native tabs or split panes by injecting tmux, zellij, shell, or other command strings into the terminal PTY.

#### Scenario: Split implementation is reviewed
- **WHEN** maintainers inspect split creation code
- **THEN** split creation is implemented by TNT's native window/tab/pane management layer
- **AND** it does not write commands into a PTY to create the split

### Requirement: No Direct Ghostty UI Reuse
TNT MUST NOT fork or embed Ghostty's GUI application layer to provide windows, tabs, or splits.

#### Scenario: Multiplexing dependency boundary is reviewed
- **WHEN** maintainers inspect terminal multiplexing code
- **THEN** TNT uses AppKit for terminal organization UI
- **AND** Ghostty access remains limited to terminal core functionality through `TNTGhosttyBridge`

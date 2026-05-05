## ADDED Requirements

### Requirement: Renderer Validates Snapshot Shape
The renderer SHALL validate that a `TerminalFrameSnapshot` contains enough cells for its declared `cols` and `rows` before indexing cell storage.

#### Scenario: Snapshot cell count does not match dimensions
- **WHEN** the renderer receives a snapshot whose `cells` count is less than `cols * rows`
- **THEN** the renderer does not crash
- **AND** it skips unsafe cell access for that snapshot

### Requirement: Renderer Handles Resize Bursts
The renderer SHALL handle rapid changes in snapshot dimensions without corrupting the displayed grid or crashing.

#### Scenario: Window is resized repeatedly
- **WHEN** terminal snapshots alternate between different `cols` and `rows` during a resize burst
- **THEN** the renderer draws each accepted snapshot using that snapshot's own dimensions
- **AND** no stale row or column indexing is reused from a previous size

### Requirement: Terminal Surface Coalesces Duplicate Resize Work
`TerminalSurfaceView` SHALL avoid sending duplicate resize requests when layout produces the same effective terminal grid size.

#### Scenario: Layout repeats without grid change
- **WHEN** AppKit calls `layout()` repeatedly but the calculated terminal grid is unchanged
- **THEN** the terminal surface does not request another PTY/core resize
- **AND** rendering remains stable during the layout pass

### Requirement: Renderer Stays Independent From AI And ACP
The render path SHALL draw from the latest available terminal snapshot without synchronously waiting for AI Mode, ACP client, agent-host, context-collection, or PermissionGate work.

#### Scenario: AI Mode is active during terminal output
- **WHEN** AI Mode or an ACP agent is running while the shell produces output
- **THEN** the renderer continues to draw terminal snapshots
- **AND** AI or ACP completion is not required before the terminal redraws

### Requirement: MVP Renderer Stability Is Manually Verified
The change SHALL include a manual verification checklist for terminal rendering scenarios that are difficult to assert in unit tests.

#### Scenario: Daily terminal commands are checked
- **WHEN** the MVP stability checklist is run before alpha
- **THEN** it covers `ls`, `pwd`, `cd`, `git status`, `git diff`, `npm run dev`, `pnpm install`, `vim`, `nano`, `top`, `htop`, `ssh`, `tmux`, and `clear`
- **AND** it covers Chinese input, emoji input, copy/paste, large output, resize, dark/light appearance, different fonts, shell exit, and child process cleanup

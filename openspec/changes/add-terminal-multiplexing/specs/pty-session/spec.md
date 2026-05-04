## ADDED Requirements

### Requirement: Independent PTY Session Per Terminal Pane
Each terminal pane SHALL own an independent PTY-backed terminal session unless a future spec explicitly introduces session sharing.

#### Scenario: Multiple panes are running
- **WHEN** TNT displays multiple terminal panes in windows, tabs, or splits
- **THEN** each pane has its own PTY-backed shell process lifecycle
- **AND** writing input to one pane does not write to another pane's PTY
- **AND** resizing one pane updates only that pane's PTY size

### Requirement: Closing A Pane Terminates Only Its PTY
When a terminal pane is closed, TNT SHALL terminate only that pane's PTY session and MUST NOT terminate sibling pane, tab, or window sessions.

#### Scenario: Pane is closed inside a split
- **WHEN** the user closes one pane in a split layout
- **THEN** TNT terminates that pane's PTY session
- **AND** sibling pane sessions continue running
- **AND** PermissionGate and ACP state outside the closed pane are not bypassed or implicitly terminated

### Requirement: Agent Requests Must Not Target PTY Multiplexing Bypasses
ACP agents MUST NOT use terminal pane creation, tab creation, split creation, or focused-pane routing as a bypass around PermissionGate command execution controls.

#### Scenario: Agent requests command execution with multiple panes available
- **WHEN** an ACP agent requests command execution
- **THEN** the request is still routed through PermissionGate
- **AND** TNT does not satisfy the request by writing the command into any pane's PTY directly

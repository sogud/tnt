# pty-session Specification

## Purpose
TBD - created by archiving change bootstrap-repository. Update Purpose after archive.
## Requirements
### Requirement: macOS PTY Shell Execution
TNT SHALL use macOS PTY APIs for local shell execution.

#### Scenario: Shell execution implementation is reviewed
- **WHEN** shell execution is implemented
- **THEN** TNT uses macOS PTY APIs to run the user's shell
- **AND** TNT does not use a WebView, xterm.js, or Electron terminal execution path

### Requirement: PTY Boundary
PTY session ownership SHALL remain separate from renderer, ACP client, and PermissionGate policy ownership.

#### Scenario: PTY module boundary is reviewed
- **WHEN** a maintainer reviews shell session code
- **THEN** PTY code is responsible for shell process I/O
- **AND** rendering, ACP transport, and policy decisions remain outside the PTY boundary

### Requirement: Agents Do Not Execute Through PTY Directly
ACP agents MUST NOT execute commands by writing directly to the terminal PTY as a bypass mechanism.

#### Scenario: Agent requests command execution
- **WHEN** an ACP agent requests command execution
- **THEN** the request is routed through PermissionGate
- **AND** the agent does not directly inject the command into the PTY

### Requirement: No PTY Implementation In Bootstrap
The bootstrap change MUST NOT implement PTY creation, shell spawning, or PTY I/O.

#### Scenario: Bootstrap PTY files are inspected
- **WHEN** the initial skeleton is reviewed
- **THEN** no PTY creation, shell spawning, or PTY I/O implementation is present
- **AND** future PTY implementation remains a separate change


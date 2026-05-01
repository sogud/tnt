# pty-session Specification

## Purpose
TBD - created by archiving change bootstrap-repository. Update Purpose after archive.
## Requirements
### Requirement: macOS PTY Shell Execution
TNT SHALL use macOS PTY APIs for local shell execution.

#### Scenario: Shell execution implementation is reviewed
- **WHEN** shell execution is implemented
- **THEN** TNT uses macOS PTY APIs (`openpty`, `fork`, `exec`, `ioctl`) to run the user's shell
- **AND** PTY ownership is implemented behind `PTYController`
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

### Requirement: PTYController API Exists
The system SHALL provide a `PTYController` type that owns PTY creation and shell process lifecycle.

#### Scenario: PTYController public API is reviewed
- **WHEN** maintainers inspect the PTY session module
- **THEN** a `PTYController` type exists with methods `spawn(shell:cwd:env:)`, `write(_:)`, `resize(cols:rows:)`, and `terminate()`
- **AND** PTY creation, I/O, resize, and termination are owned by `PTYController`

### Requirement: PTY Resize Uses TIOCSWINSZ
The system SHALL resize the PTY using `ioctl(TIOCSWINSZ)` so full-screen applications can react to window size changes.

#### Scenario: Terminal window is resized
- **WHEN** the terminal surface changes its grid size to new `cols` and `rows`
- **THEN** the PTY session issues `ioctl(TIOCSWINSZ)` on the PTY master file descriptor
- **AND** the shell and child processes observe the updated terminal size

### Requirement: PTYController Spawns Login Shell
`PTYController.spawn` SHALL spawn a login shell using a PTY and connect the child process stdio to the PTY slave.

#### Scenario: Shell is spawned
- **WHEN** `PTYController.spawn(shell:cwd:env:)` is called
- **THEN** the controller uses `openpty` to create a PTY master/slave pair
- **AND** the controller `fork`s a child process that calls `setsid` and `dup2`s the slave to stdin/stdout/stderr
- **AND** the child `exec`s the requested login shell


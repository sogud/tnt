## ADDED Requirements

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

## MODIFIED Requirements

### Requirement: macOS PTY Shell Execution
TNT SHALL use macOS PTY APIs for local shell execution.

#### Scenario: Shell execution implementation is reviewed
- **WHEN** shell execution is implemented
- **THEN** TNT uses macOS PTY APIs (`openpty`, `fork`, `exec`, `ioctl`) to run the user's shell
- **AND** PTY ownership is implemented behind `PTYController`
- **AND** TNT does not use a WebView, xterm.js, or Electron terminal execution path

## REMOVED Requirements

### Requirement: No PTY Implementation In Bootstrap
**Reason**: PTY creation and I/O are required for the terminal MVP; the bootstrap phase is complete.
**Migration**: Implement PTY support via `PTYController` and `TerminalSession` in the `implement-terminal-mvp` change.

## ADDED Requirements

### Requirement: PTYController Cleanup Is Idempotent
`PTYController.terminate()` SHALL be safe to call multiple times and SHALL close read sources, file descriptors, and child process state exactly once.

#### Scenario: Terminate is called repeatedly
- **WHEN** `terminate()` is called more than once for the same PTY session
- **THEN** the controller does not crash
- **AND** it does not close an already-closed file descriptor as if it were active
- **AND** child process state remains closed after the first successful cleanup

### Requirement: PTYController Reaps Shell Children
`PTYController` SHALL reap the shell child process after shell exit, EOF, app termination, or explicit session termination so zombie processes are not left behind.

#### Scenario: Shell exits normally
- **WHEN** the login shell exits on its own
- **THEN** the PTY read source is canceled
- **AND** the child process is reaped
- **AND** the PTY master file descriptor is closed

#### Scenario: Shell ignores graceful termination
- **WHEN** TNT requests termination and the child process does not exit within the bounded grace period
- **THEN** the controller escalates to a stronger kill signal
- **AND** it waits for the child to be reaped before marking the session closed

### Requirement: PTY Read Loop Handles EOF And Errors Safely
The PTY read loop SHALL handle `EINTR`, `EAGAIN`, `EWOULDBLOCK`, EOF, and closed-session races without recursively terminating on the read queue or accessing invalid file descriptors.

#### Scenario: PTY reaches EOF during read callback
- **WHEN** `read` returns EOF from the master file descriptor
- **THEN** cleanup is scheduled through the controller lifecycle path
- **AND** the read callback does not continue using the closed descriptor

#### Scenario: PTY read is interrupted
- **WHEN** `read` returns `EINTR`
- **THEN** the controller retries the read
- **AND** no terminal output bytes are lost due only to the interruption

### Requirement: PTY Resize Is Validated And Low Noise
PTY resize requests SHALL ignore invalid grid sizes and avoid sending duplicate window-size updates when the effective `cols` and `rows` have not changed.

#### Scenario: Window layout emits duplicate grid size
- **WHEN** the terminal surface reports the same grid size repeatedly during layout
- **THEN** the PTY session does not issue duplicate `TIOCSWINSZ` updates for unchanged dimensions

#### Scenario: Window layout emits invalid grid size
- **WHEN** a resize request has non-positive `cols` or `rows`
- **THEN** the PTY session ignores the request
- **AND** it preserves the previous valid terminal size

### Requirement: PTY Write Path Handles Backpressure
PTY writes SHALL handle partial writes, interruptions, and non-blocking backpressure without blocking the UI indefinitely.

#### Scenario: PTY accepts only part of an input write
- **WHEN** the OS writes fewer bytes than requested to the PTY master
- **THEN** the controller continues writing the remaining bytes when possible
- **AND** it exits the write attempt safely if the descriptor would block or has closed

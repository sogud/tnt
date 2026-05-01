## 1. Package + App Bootstrap

- [x] 1.1 Convert `TNTApp` into a runnable macOS executable/product (SwiftPM) and ensure it can launch an AppKit app
- [x] 1.2 Add minimal AppKit app shell: `AppDelegate`, `MainWindowController`, and window creation

## 2. PTY Session (PTYController)

- [x] 2.1 Implement `PTYController.spawn(shell:cwd:env:)` using `openpty`, `fork`, `setsid`, `dup2`, and `exec` of a login shell
- [x] 2.2 Implement asynchronous PTY reads from the master fd and deliver output bytes to a callback
- [x] 2.3 Implement `PTYController.write(_:)` to write data to the master fd
- [x] 2.4 Implement `PTYController.resize(cols:rows:)` using `ioctl(TIOCSWINSZ)`
- [x] 2.5 Implement `PTYController.terminate()` with safe child shutdown and fd cleanup

## 3. Terminal Session Orchestration

- [x] 3.1 Implement `OutputRingBuffer` with default capacity (5000 lines) and `recentTail(lineLimit:)`
- [x] 3.2 Implement `TerminalSession` ownership of `PTYController`, `GhosttyTerminalCore`, and `OutputRingBuffer`
- [x] 3.3 Serialize all terminal-core/bridge access on `TerminalSession.queue`
- [x] 3.4 On PTY output: write VT bytes into `GhosttyTerminalCore`, build `TerminalFrameSnapshot`, and notify UI
- [x] 3.5 On resize: update both PTY size and terminal-core grid size coherently

## 4. Renderer + Terminal Surface View

- [x] 4.1 Implement `FontMetrics` and `TextRunBuilder` helpers for monospaced CoreText drawing
- [x] 4.2 Implement `TerminalRenderer` to draw background, cell backgrounds, glyphs, and cursor from `TerminalFrameSnapshot`
- [x] 4.3 Implement `TerminalSurfaceView` (AppKit `NSView`) to host the renderer and consume immutable snapshots

## 5. Minimal UI Chrome + Key Behavior

- [x] 5.1 Implement `MinimalTopBar` and `BottomHintBar` UI elements (terminal-first, minimal)
- [x] 5.2 Route keyboard input and paste to the running `TerminalSession` / PTY
- [x] 5.3 Implement Cmd+K placeholder AI overlay toggle and Esc-to-close behavior

## 6. Tests

- [x] 6.1 Add `PTYController` tests: spawn shell, send `echo hello\n`, and assert output contains `hello`
- [x] 6.2 Add `OutputRingBuffer` tests: stores lines and truncates at capacity
- [x] 6.3 Add `TerminalSession` tests: bridge access is serialized (no concurrent access)
- [x] 6.4 Add renderer test: renderer can consume a `TerminalFrameSnapshot` without crashing

## 7. Validation

- [x] 7.1 Run `swift test` for the package and fix any build/test failures introduced by this change
- [ ] 7.2 Run manual smoke checks: launch app, run `ls`, `pwd`, `git status`, resize window, and verify responsiveness

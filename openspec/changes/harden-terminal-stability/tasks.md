## 1. Baseline And Regression Tests

- [x] 1.1 Add focused `OutputRingBuffer` tests for line capacity, byte capacity, long newline-free output, partial-line trimming, and `recentTail(lineLimit:)`.
- [x] 1.2 Add `PTYController` lifecycle tests for normal shell exit, repeated `terminate()`, EOF cleanup, child reaping, and invalid/duplicate resize requests.
- [x] 1.3 Add `TerminalSession` tests that simulate sustained PTY output and verify snapshot publication is coalesced and remains independent from AI/ACP queues.
- [x] 1.4 Add renderer tests for malformed snapshot cell counts, rapid snapshot dimension changes, and large snapshot drawing without crashes.
- [x] 1.5 Add bridge stress tests for repeated create/write/resize/build-frame/free/destroy cycles.

## 2. Terminal Core Hardening

- [x] 2.1 Implement bounded snapshot coalescing in `TerminalSession` so large PTY output publishes latest snapshots at a controlled cadence.
- [x] 2.2 Add explicit flush paths for resize and interactive input where immediate visual feedback is needed.
- [x] 2.3 Add byte-cap enforcement to `OutputRingBuffer`, including trimming partial lines and long chunks.
- [x] 2.4 Validate bridge frame dimensions and cell count in `GhosttyTerminalCore` before converting frames into Swift value snapshots.
- [x] 2.5 Ensure terminal-core paths do not synchronously wait for AI Mode, ACP, context collection, agent-host, or PermissionGate work.

## 3. PTY Lifecycle Hardening

- [x] 3.1 Make `PTYController.terminate()` idempotent and safe across active, terminating, exited, and closed states.
- [x] 3.2 Rework EOF and shell-exit handling so cleanup is scheduled through one lifecycle path and children are reaped without zombies.
- [x] 3.3 Ensure read-source cancellation and file descriptor closure happen exactly once.
- [x] 3.4 Harden PTY writes for partial writes, `EINTR`, non-blocking backpressure, and closed descriptors.
- [x] 3.5 Ignore invalid resize requests and suppress duplicate `TIOCSWINSZ` updates for unchanged grid sizes.

## 4. Rendering And Resize Hardening

- [x] 4.1 Add snapshot shape guards in `TerminalRenderer` before indexing `snapshot.cells`.
- [x] 4.2 Ensure each draw uses the snapshot's own dimensions and does not reuse stale row/column state across resize bursts.
- [x] 4.3 Track the last effective grid size in `TerminalSurfaceView` and avoid duplicate session resize calls from repeated layout passes.
- [x] 4.4 Verify copy/paste, Chinese input, emoji input, and keyboard input continue to write through the terminal session after resize and large output.

## 5. Bridge Ownership Hardening

- [x] 5.1 Harden bridge grid/frame allocation size calculations against zero dimensions and overflow.
- [x] 5.2 Ensure failed resize/frame allocation leaves the previous terminal state valid.
- [x] 5.3 Verify Swift code still imports only `TNTGhosttyBridge` and never stores raw `TNTFrame.cells` pointers beyond conversion.
- [x] 5.4 Run leak-oriented bridge stress tests and document any remaining temporary mock backend limitations.

## 6. Verification

- [x] 6.1 Run `swift test` and fix any regressions introduced by the hardening changes.
- [x] 6.2 Build the app target and verify the app launches without blocking the terminal surface.
- [ ] 6.3 Manually verify daily commands: `ls`, `pwd`, `cd`, `git status`, `git diff`, `npm run dev`, `pnpm install`, `vim`, `nano`, `top`, `htop`, `ssh`, `tmux`, and `clear`.
- [ ] 6.4 Manually verify large output, window resize, dark/light appearance, different fonts, shell exit, child process cleanup, copy/paste, Chinese input, emoji input, Agent cancel, and Cmd+K open/close.
- [x] 6.5 Confirm no tabs, splits, browser preview, plugin system, dashboard, extra top-level AI modes, or ACP feature expansion were added by this change.

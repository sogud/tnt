## Context

The MVP has concrete terminal ownership boundaries: `TerminalSession` owns `PTYController`, `GhosttyTerminalCore`, and `OutputRingBuffer`; `TNTRenderer` draws immutable `TerminalFrameSnapshot` values; `TerminalSurfaceView` drives resize and input; `TNTGhosttyBridge` owns the C terminal/frame boundary. The next risk is not missing product surface, but operational reliability under real terminal workloads such as `npm run dev`, `git diff`, `vim`, `top`, `ssh`, `tmux`, resize bursts, large output, copy/paste, shell exit, and AI Mode running in parallel.

This change stays inside the existing native Swift/AppKit/CoreGraphics/CoreText architecture. It does not add new UI modes, ACP features, configuration files, terminal tabs, splits, or a different rendering backend.

## Goals / Non-Goals

**Goals:**

- Keep terminal input, rendering, and resize responsive during large PTY output.
- Make PTY termination and shell exit cleanup idempotent and zombie-free.
- Keep output context storage bounded by explicit limits.
- Preserve immutable, pointer-free frame snapshots across resize and bridge allocation churn.
- Prove AI/ACP/context work cannot block terminal rendering paths.
- Add automated and manual verification for daily terminal commands and MVP stability scenarios.

**Non-Goals:**

- No new visible AI modes, command palettes, dashboards, tabs, splits, browser previews, plugin systems, or multi-agent orchestration.
- No ACP protocol hardening beyond verifying it cannot block terminal rendering; subprocess/JSON-RPC compatibility work belongs to `harden-acp-client`.
- No PermissionGate policy changes; command/file approval hardening belongs to `harden-permission-gate`.
- No Metal renderer and no WebView/xterm.js terminal path.
- No additional user-facing configuration files.

## Decisions

1. Coalesce terminal snapshots instead of publishing one snapshot per PTY read chunk.

   `PTYController` can produce many read callbacks during large output. `TerminalSession` will continue to serialize terminal-core mutation on its queue, but it should mark the session dirty and publish at a bounded cadence or when explicitly flushed, rather than building and delivering a full frame for every chunk. This keeps scrollback bursts from monopolizing snapshot creation and main-thread drawing. The alternative was to leave every read as an immediate snapshot, which is simpler but risks UI freezes during `git diff`, build logs, and package installs.

2. Keep PTY lifecycle state explicit and termination idempotent.

   `PTYController` should track whether it is running, terminating, or closed, cancel the read source exactly once, close file descriptors exactly once, and reap the child after EOF, user termination, or shell exit. Cleanup should use bounded waits and escalation from `SIGTERM` to `SIGKILL` only when needed. The alternative was ad hoc cleanup from read callbacks and app teardown, which is easy to race and can leave zombies or invalid file descriptor access.

3. Bound terminal context by lines and bytes.

   `OutputRingBuffer` already limits line count. This change adds an explicit byte ceiling and trims partial lines/chunks so AI context collection cannot retain unbounded terminal output. The alternative was line-only capacity, which can still retain too much memory when lines are extremely long or output lacks newlines.

4. Treat frame snapshots as disposable value copies.

   `GhosttyTerminalCore` should validate frame dimensions, copy C frame content into Swift value types, and free C allocations before returning. The renderer should verify expected cell counts before indexing. This protects the UI from bridge pointer lifetime mistakes and resize races. The alternative was trusting C frame shape implicitly, which makes crashes harder to diagnose.

5. Make resize updates monotonic and low-noise.

   `TerminalSurfaceView.layout()` may fire frequently while the user resizes a window. The app should avoid sending duplicate grid sizes, coalesce bursts, and only resize the PTY/core when dimensions actually change. This reduces render jitter and avoids repeated `ioctl(TIOCSWINSZ)` calls with the same dimensions.

6. Verify AI/ACP independence by queue ownership, not UI promises.

   Terminal rendering should only depend on terminal snapshots and the render path. AI Mode, ACP transport, context collection, and PermissionGate work must not run on or synchronously wait for `TerminalSession.queue` or the main drawing path. This change adds tests/inspections for ownership boundaries while leaving ACP behavior itself to the later ACP hardening change.

## Risks / Trade-offs

- Snapshot coalescing may delay visual updates slightly during huge output -> keep the cadence small enough for interactive use and flush immediately after resize or user input where needed.
- More lifecycle state in `PTYController` can introduce lock/order bugs -> keep state mutations serialized and cover repeated `terminate()`, EOF, and shell-exit tests.
- Byte-capped output context can truncate long command output that an agent might want -> this is intentional for MVP safety; context collection should use recent bounded terminal output, not full scrollback copies.
- Renderer bounds checks can hide malformed frames by drawing nothing -> log or surface diagnostics in tests while keeping the app from crashing.
- Leak checks may be environment-dependent -> use deterministic stress tests in unit tests and optional Instruments/leaks checks for manual alpha validation.

## Migration Plan

This is an internal hardening change. Existing config files and user workflows continue to work. Implementation can land in small patches: first tests for current failure modes, then PTY lifecycle fixes, output buffering limits, snapshot coalescing, renderer bounds checks, and bridge lifecycle stress coverage. Rollback is standard source rollback because no persisted data or config schema changes are introduced.

## Open Questions

- What snapshot publish cadence feels best for large output while keeping interactive shells responsive?
- Should manual MVP verification results be stored under `docs/` or a release checklist file during `prepare-alpha-release` instead of this change?

## Why

TNT's terminal is the product surface, so the next step after MVP is to prove that the app can survive normal daily terminal use before adding more features. This change stabilizes PTY lifecycle, rendering, resize behavior, output buffering, and bridge ownership so AI and ACP work cannot make the terminal feel unreliable.

## What Changes

- Harden terminal session scheduling so large PTY output, resize bursts, snapshot creation, and context buffering do not freeze the UI.
- Harden PTY lifecycle handling so shell exit, child process cleanup, read-source cancellation, and repeated termination do not leak child processes or file descriptors.
- Harden renderer behavior around resize and large snapshots so the latest valid snapshot is drawn without corrupting the grid or crashing.
- Harden `OutputRingBuffer` so it has explicit memory limits and cannot grow without bound during large output.
- Harden `TNTGhosttyBridge` frame ownership so snapshots do not expose C pointers and bridge allocations are released predictably.
- Add focused stability and regression tests for daily terminal commands, large output, resize, copy/paste path, PTY cleanup, and bridge lifecycle.
- Do not add product features, UI modes, tabs, splits, dashboards, browser previews, plugin systems, or new agent workflows.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `terminal-core`: Add responsiveness, bounded buffering, snapshot ownership, and AI/ACP isolation requirements for daily terminal use.
- `pty-session`: Add child-process cleanup, shell-exit handling, write/resize safety, and zombie prevention requirements.
- `renderer`: Add resize stability, latest-snapshot rendering, and large-output responsiveness requirements.
- `ghostty-bridge`: Add explicit lifecycle and leak-check requirements for terminal/frame allocation boundaries.

## Impact

- Affected code: `Sources/TNTCore/TerminalSession.swift`, `Sources/TNTCore/PTYController.swift`, `Sources/TNTCore/OutputRingBuffer.swift`, `Sources/TNTCore/GhosttyTerminalCore.swift`, `Sources/TNTRenderer/*`, `Sources/TNTApp/TerminalSurfaceView.swift`, and `Sources/TNTGhosttyBridge/*`.
- Affected tests: `Tests/TNTCoreTests`, `Tests/TNTRendererTests`, `Tests/TNTGhosttyBridgeTests`, plus manual MVP terminal verification notes where automated coverage is impractical.
- No user-facing configuration file changes are introduced.
- No protocol changes are introduced for ACP in this change; ACP-specific subprocess and JSON-RPC hardening belongs to a later `harden-acp-client` change.

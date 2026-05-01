## Why

TNT is currently a bootstrap skeleton and cannot be used as a real terminal. This change delivers the first usable terminal MVP so TNT can launch, run a real shell, and provide the terminal-first UX that all later AI/ACP work depends on.

## What Changes

- Implement a real PTY-backed shell session via `PTYController` (spawn, read/write, resize, terminate).
- Implement `TerminalSession` to own PTY + terminal core + output ring buffer, and to publish immutable frame snapshots to the UI.
- Implement an MVP CoreGraphics/CoreText renderer for `TerminalFrameSnapshot`.
- Implement a minimal native macOS app shell (single window + minimal top bar + bottom hint: "Press Cmd+K for AI").
- Add focused tests for PTY spawn/I/O, ring buffer behavior, session serialization, and renderer snapshot consumption.

## Capabilities

### New Capabilities

<!-- None. This change expands existing terminal MVP capabilities. -->

### Modified Capabilities

- `pty-session`: Move from "no implementation" bootstrap constraints to an MVP PTY-backed shell session with resize and safe termination.
- `terminal-core`: Define/implement the TerminalSession orchestration contract and immutable snapshot pipeline via `TNTGhosttyBridge`.
- `renderer`: Specify and implement CoreGraphics/CoreText terminal rendering for the MVP.
- `minimal-ui`: Specify and implement a terminal-first window shell with minimal chrome and a Cmd+K placeholder overlay hook.

## Impact

- Adds new Swift modules/types under `Sources/` for PTY session ownership, terminal core orchestration, and rendering.
- Updates `Package.swift` and test targets to include MVP terminal, renderer, and supporting tests.
- No ACP, agent hosting, PermissionGate, or AI behavior is implemented as part of this change.

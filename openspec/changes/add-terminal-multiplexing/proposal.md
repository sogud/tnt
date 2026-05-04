## Why

TNT currently runs as a single terminal surface backed by one terminal session, so it lacks common native terminal organization primitives such as multiple windows, tabs, and split panes. Users expect these primitives in a Ghostty-like terminal workflow, but TNT should add them without becoming a Ghostty fork, a dashboard, or a high-maintenance custom multiplexer.

## What Changes

- Add a minimal native macOS terminal multiplexing layer for multiple windows, native tabs, and horizontal/vertical split panes.
- Reuse AppKit primitives for windowing, tabbing, split layout, focus, and native menu/key-command integration where practical.
- Preserve the existing terminal stack per pane: each terminal pane owns its own `TerminalSurfaceView`, `TerminalSession`, PTY, and Ghostty-backed terminal state through the existing TNT boundaries.
- Keep Ghostty/libghostty responsible for terminal emulation primitives only; TNT owns window/tab/split session management.
- Keep AI Mode as the only visible AI surface; tabs and splits are terminal organization primitives, not new AI modes.
- Do not add workspace restore, custom tab/sidebar UI, tmux/zellij command injection, or session persistence in this change.

## Capabilities

### New Capabilities
- `terminal-multiplexing`: Defines native multi-window, tab, and split-pane terminal organization, including pane ownership, focus, resize, close behavior, and shortcuts.

### Modified Capabilities
- `minimal-ui`: Allows terminal-native windows, tabs, and split panes while preserving terminal-first UI and prohibiting dashboards or additional top-level AI modes.
- `pty-session`: Clarifies that multiple terminal panes may each own independent PTY-backed sessions without sharing PTY lifecycle or bypassing PermissionGate.

## Impact

- Affected app code: `Sources/TNTApp/MainWindowController.swift`, terminal window/menu actions, and new pane/session coordination types.
- Affected terminal code: `TerminalSurfaceView` and `TerminalSession` composition, but not terminal emulation semantics.
- Affected specs: new `terminal-multiplexing` capability plus deltas for `minimal-ui` and `pty-session`.
- No new runtime dependency is required for the minimal implementation.
- No Ghostty Swift headers or internals may be imported outside `TNTGhosttyBridge`.
- No behavior change is intended for ACP execution safety, PermissionGate, or AI Mode boundaries.

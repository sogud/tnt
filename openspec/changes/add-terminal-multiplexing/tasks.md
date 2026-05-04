## 1. Pane Extraction

- [x] 1.1 Create `TerminalPaneController` to own one `TerminalSurfaceView`, one `TerminalSession`, shell spawn, focus, resize, and termination lifecycle.
- [x] 1.2 Move current single-terminal startup logic out of `MainWindowController` into `TerminalPaneController` without changing default launch behavior.
- [x] 1.3 Update `MainWindowController` to host one initial pane through a terminal layout root.
- [x] 1.4 Route copy, paste, normal key input, terminal resize, and first-responder behavior through the focused pane.

## 2. Window And Tab Commands

- [x] 2.1 Add a native new-window command and menu item that creates another terminal-first `MainWindowController`.
- [x] 2.2 Add a native new-tab command and menu item using AppKit tabbing where practical.
- [x] 2.3 Ensure each new window or tab creates an independent initial `TerminalPaneController` and PTY-backed session.
- [x] 2.4 Ensure switching windows or tabs restores focus to that surface's focused terminal pane.

## 3. Split Pane Layout

- [x] 3.1 Add a minimal terminal layout model with leaf panes and binary split nodes.
- [x] 3.2 Implement split-right for the focused pane using native AppKit split-view primitives where practical.
- [x] 3.3 Implement split-down for the focused pane using native AppKit split-view primitives where practical.
- [x] 3.4 Propagate split divider resize changes to each affected pane's terminal grid and PTY size.
- [x] 3.5 Implement focused pane close behavior that terminates only the closed pane and collapses the split tree.

## 4. AI And Safety Boundaries

- [x] 4.1 Update AI Mode activation to use the focused pane's `TerminalSession` for context while preserving one visible AI Mode surface.
- [x] 4.2 Ensure ACP agent command execution still routes through PermissionGate and never writes commands directly into any pane PTY.
- [x] 4.3 Ensure tab and split creation never inject tmux, zellij, shell, or other command strings into a PTY.

## 5. Native Chrome And Shortcuts

- [x] 5.1 Add default shortcuts for new window, new tab, split right, split down, and close focused pane/tab/window.
- [x] 5.2 Keep native tab and split affordances visually quieter than terminal output.
- [x] 5.3 Preserve terminal-first startup with no sidebar, dashboard, workspace shell, or additional top-level AI mode.

## 6. Tests And Spec Follow-up

- [x] 6.1 Add focused unit tests for pane lifecycle ownership and independent session routing where feasible.
- [x] 6.2 Add focused tests or source-scan checks proving split/tab commands do not inject commands into PTYs.
- [x] 6.3 Update documentation after implementation to describe native windows, tabs, and split-pane shortcuts.

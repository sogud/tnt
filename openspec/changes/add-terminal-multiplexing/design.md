## Context

TNT currently has one `MainWindowController`, one `TerminalSurfaceView`, one `TerminalSession`, and one PTY. That shape is simple, but it cannot support common terminal organization primitives such as multiple windows, tabs, and split panes.

The lowest-maintenance path is not to fork Ghostty or copy a terminal multiplexer. Ghostty/libghostty should remain the terminal emulation core behind `TNTGhosttyBridge`, while TNT adds a thin native AppKit session-management layer above terminal panes. AppKit already provides stable native primitives for windows, tabs, focus, menu actions, and split views; TNT should reuse those instead of drawing and maintaining custom chrome.

## Goals / Non-Goals

**Goals:**

- Add native multi-window support with one independent terminal layout per window.
- Add native tab support with one terminal layout per tab.
- Add horizontal and vertical split panes inside a tab.
- Preserve one terminal session per pane: `TerminalSurfaceView` + `TerminalSession` + PTY + Ghostty-backed terminal core.
- Reuse AppKit controls and windowing primitives wherever practical.
- Keep the terminal as the primary UI surface and keep AI Mode as the only visible AI surface.
- Preserve PermissionGate and ACP boundaries; agent actions must not execute by writing commands into PTYs.

**Non-Goals:**

- No Ghostty app fork and no direct Swift binding to Ghostty or libghostty internals.
- No tmux/zellij command injection to fake native splits.
- No custom sidebar, dashboard, workspace UI, or persistent session restore in this change.
- No custom tab bar unless native AppKit tabbing proves insufficient in a later change.
- No new terminal emulation behavior; libghostty/TNTGhosttyBridge remains the terminal core boundary.

## Decisions

### Use `TerminalPaneController` as the reusable leaf unit

Introduce a small pane controller that owns one `TerminalSurfaceView`, one `TerminalSession`, shell spawn lifecycle, resize propagation, focus, and close/terminate behavior. This pulls the current single-session logic out of `MainWindowController` without changing PTY or renderer ownership.

Alternative considered: keep session ownership in `MainWindowController` and add arrays of surfaces. That would be faster initially but creates duplicated lifecycle and focus code once tabs and splits are added.

### Use AppKit native windows and tabs first

A new terminal window should create a new `MainWindowController`. Tabs should use native AppKit window tabbing where practical so TNT does not maintain tab drawing, tab overflow behavior, drag/reorder interactions, or native shortcut integration.

Alternative considered: build a custom tab strip. That offers more control, but it creates long-term UI maintenance and conflicts with the goal of keeping terminal chrome quiet and native.

### Model splits as a shallow pane tree backed by `NSSplitViewController`

Each tab owns a root terminal layout. A leaf is a `TerminalPaneController`; a branch is a horizontal or vertical split with two children and a divider ratio. AppKit split views handle divider drawing and resizing while TNT owns the semantic tree and focused pane reference.

Alternative considered: implement split layout manually in a custom NSView. That would be more work and would require TNT to maintain divider hit testing, resizing, and accessibility behaviors that AppKit already provides.

### Route commands to the focused pane or focused layout

Normal keyboard input, paste, copy, and resize route to the focused terminal pane. Window/tab/split commands route through AppKit menu actions and the active `MainWindowController` or tab layout.

Alternative considered: global singleton session manager. That would make focus and lifecycle harder to reason about and risks cross-window coupling.

### Do not reuse GPL project code directly

Projects such as cmux are useful references for product shape, shortcuts, and architecture, but direct code reuse would pull licensing and product-boundary risk into TNT. TNT should implement a minimal native layer itself and keep external reuse limited to stable system APIs and libghostty through `TNTGhosttyBridge`.

## Risks / Trade-offs

- Native AppKit tabs may limit visual customization compared to Ghostty-style custom tabs → Accept this for the first implementation because lower maintenance is the priority.
- Split focus routing can become fragile across nested splits → Keep the first split model binary and explicit; add directional focus only after basic click focus and close behavior are stable.
- Closing panes can accidentally terminate user shells → Define close behavior clearly and terminate only the pane's own PTY/session.
- Session restore is intentionally omitted → Users get runtime organization first; persistence can be proposed later after the pane tree is stable.
- Existing AI overlay may need to attach to the focused pane/session rather than a single main session → Keep AI Mode single, but route it to the focused pane's `TerminalSession`.

## Migration Plan

1. Extract current single terminal ownership into `TerminalPaneController` without changing visible behavior.
2. Update `MainWindowController` to host one initial terminal layout root containing one pane.
3. Add app menu/window actions for new window and new tab.
4. Add split-right and split-down actions that replace a focused leaf with an `NSSplitViewController` branch.
5. Update focus, copy/paste, resize, close, and AI overlay session lookup to use the focused pane.
6. Keep rollback simple: the extracted pane controller can still be hosted as one pane if tabs/splits are disabled or backed out.

## Open Questions

- Should initial tab support rely entirely on native macOS window tabbing, or should TNT use an internal `NSTabViewController` if native tab APIs limit layout ownership?
- Should close commands require confirmation when closing panes with active foreground processes, or should TNT match default terminal behavior first?

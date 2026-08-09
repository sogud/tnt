## Why

TNT currently relies too heavily on keyboard shortcuts for AI Mode and future AI session switching, which makes the product hard to discover and hard to understand. TNT needs a minimal terminal-native visual affordance for AI status and AI session management without turning the terminal into a toolbar-driven app.

## What Changes

- Add a small terminal corner dock that exposes quiet icon-only controls for AI Mode, AI session status, AI session switching, and creating a new AI session.
- Add AI session management semantics so multiple AI conversations can exist independently from terminal panes while still being optionally bound to the focused terminal context.
- Keep the terminal as the primary surface: no persistent toolbar, sidebar, dashboard, bottom bar, or large panel is introduced.
- Use native macOS/AppKit affordances where practical for hover state, popover presentation, accessibility labels, and icon rendering.
- Keep AI Mode as the only visible AI surface; the corner dock is an entry/status affordance, not another AI mode.
- Do not change ACP protocol behavior, PermissionGate safety rules, PTY ownership, terminal emulation, or shell input routing.

## Capabilities

### New Capabilities

- `terminal-corner-dock`: Defines the terminal-native corner dock, icon controls, hover/active behavior, accessibility, and visual constraints.
- `ai-session-management`: Defines multiple AI conversation sessions, pane binding, creation, switching, closing, draft ownership, and status isolation.

### Modified Capabilities

- `minimal-ui`: Allows a quiet terminal corner dock as a minimal discoverability affordance while preserving the prohibition on dashboards, sidebars, bottom bars, and additional top-level AI modes.
- `agent-host`: Clarifies that multiple AI sessions select or bind ACP conversation state but do not create new agent execution bypasses or change PermissionGate requirements.

## Impact

- Affected app code: `TerminalSurfaceView`, `MainWindowController`, `TerminalLayoutController`, and new AppKit UI/coordinator types for the corner dock and AI session store.
- Affected AI state code: current single AI conversation state will move behind an AI session store/coordinator so drafts, transcript, status, and ACP session references are scoped to an AI session.
- Affected specs: new `terminal-corner-dock` and `ai-session-management` specs plus deltas for `minimal-ui` and `agent-host`.
- No new runtime dependency is required.
- No terminal output, AI transcript, or debug/status text may be written into PTY scrollback by this change.
- PermissionGate remains mandatory for agent-requested commands and file mutations.

## Context

TNT now treats the terminal as the primary surface and AI Mode as a terminal-native alternate screen. That direction reduces visual clutter, but it also makes AI Mode and future multi-AI-session behavior hard to discover because the user must remember shortcuts.

The product needs a small visual affordance that explains AI availability, status, and session switching without becoming a toolbar, dashboard, sidebar, bottom form, or second AI surface.

Current shape:

```text
Terminal pane
  -> TerminalSurfaceView
    -> one implicit AI conversation state
```

Target shape:

```text
Terminal pane
  -> TerminalSurfaceView
  -> CornerDockView / CornerDockController
       -> AIConversationCoordinator
            -> AIConversationStore
                 -> AISessionState[]
```

## Goals / Non-Goals

**Goals:**

- Add a quiet terminal corner dock with icon-only controls for AI status, AI Mode entry, new AI session, and AI session switching.
- Add an explicit in-memory AI session model so drafts, transcripts, status, and ACP session references do not bleed across conversations.
- Keep the dock discoverable through hover/focus and accessible through labels/tooltips.
- Keep AI Mode as the only visible AI interaction surface; the dock is an entry/status affordance.
- Keep terminal output and shell input dominant.
- Preserve ACP, PermissionGate, PTY, and renderer boundaries.

**Non-Goals:**

- No persistent sidebar, toolbar, bottom bar, dashboard, or custom app chrome.
- No session persistence, restore, cloud sync, or searchable AI history in this change.
- No tmux/zellij integration and no shell-command injection.
- No new agent protocol or ACP behavior.
- No change to Ghostty/libghostty bridge boundaries.

## Decisions

### Use a terminal corner dock instead of a toolbar

The dock is anchored to one terminal corner, with a small default footprint and expanded controls only on hover, keyboard focus, or AI active state.

```text
Default terminal:

┌───────────────────────────────┐
│ terminal output               │
│                               │
│ ●                             │
└───────────────────────────────┘

Hover / active:

┌───────────────────────────────┐
│ terminal output               │
│                               │
│ ●  sessions 3  +  sparkles    │
└───────────────────────────────┘
```

Alternative considered: top toolbar. It is more discoverable, but it changes the product from terminal-first to app-chrome-first and competes with native window/tab chrome.

Alternative considered: no visible controls. It preserves purity but repeats the current discoverability problem.

### Use SF Symbols and native AppKit affordances

The dock should use native symbol images, tooltips, accessibility labels, and AppKit popovers. TNT should not maintain a custom icon set or heavy custom menu system for this layer.

Recommended symbols:

```text
AI Mode       sparkles
Sessions      bubble.left.and.bubble.right
New session   plus
Status        circle.fill / circle.dotted
Error         exclamationmark.circle
Settings      gearshape only if needed later
```

### Model AI sessions outside `TerminalSurfaceView`

`TerminalSurfaceView` should draw the current AI state, but it should not own every AI session. Session state belongs in an `AIConversationStore`; pane/session binding belongs in a coordinator.

```text
AIConversationStore
  owns AISessionState records

AIConversationCoordinator
  maps terminal pane/session -> current AISession id

TerminalSurfaceView
  renders selected AI session and forwards prompt input
```

This keeps multiple conversations understandable and prevents UI rendering state from becoming the source of truth.

### Keep the first version in-memory only

Persisted AI sessions are intentionally out of scope. The immediate need is runtime clarity: users can see AI status, create sessions, switch sessions, and avoid context bleed. Persistence can be proposed later after the runtime model is stable.

### Scope ACP state to AI sessions

Each AI session owns or references its own ACP conversation/session state. Switching AI sessions must not accidentally continue another session's draft, transcript, or pending permission flow.

PermissionGate remains unchanged: agent-requested effects still require confirmation based on safety policy, regardless of which AI session requested them.

### Keep visual density close to the terminal grid

The dock should use terminal-adjacent sizing: small icons, quiet alpha, no large cards, no shadows by default, and no permanent text labels. Text may appear only in expanded or active states.

Default geometry target:

```text
icon size:      14-16 pt
hit target:     28 x 28 pt minimum
corner inset:   aligned to terminal content inset
inactive alpha: 35%-55%
active alpha:   75%-90%
```

## Risks / Trade-offs

- Corner dock overlaps terminal content -> Mitigation: align it to terminal padding, keep it translucent, and expand only on hover/focus/AI active state.
- Users miss the dock when it is too subtle -> Mitigation: keep one persistent status dot and provide tooltips/accessibility labels.
- Dock becomes a toolbar over time -> Mitigation: spec caps visible controls to AI status, sessions, new session, and AI Mode entry for this change.
- AI session model conflicts with ACP process lifetime -> Mitigation: start with session-scoped state and reuse existing backend startup only where safe; do not persist or multiplex ACP processes until the runtime model is stable.
- Multiple pending permission requests become confusing -> Mitigation: pending permission status is scoped to the owning AI session and reflected in the dock/session list.

## Migration Plan

1. Introduce AI session identity/state types and an in-memory store.
2. Add a coordinator that binds the focused terminal pane to a current AI session.
3. Move current single AI conversation state behind the store without changing initial user behavior.
4. Add the corner dock view/controller as a child of each terminal pane or terminal surface container.
5. Wire dock actions to enter AI Mode, create a session, and open a lightweight session popover.
6. Update AI Mode rendering to read from the selected session.
7. Add source/unit checks for session isolation, no PTY transcript writes, and PermissionGate boundaries.

Rollback is straightforward: keep the existing single AI session as the only store entry and hide the dock.

## Open Questions

- Should the default corner be bottom-left or bottom-right? Bottom-left is closer to terminal status language; bottom-right avoids shell prompt collision in some themes.
- Should the dock be per pane, per tab, or per window? The recommended first version is per focused terminal pane, visually anchored in that pane.
- Should AI sessions be explicitly named by the user in the first version, or auto-titled from the first prompt? Auto-title is lower friction and avoids a naming UI.

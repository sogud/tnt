## 1. AI Session Model

- [x] 1.1 Add AI session identity and state types for title, agent id, terminal binding, draft, transcript, status, and timestamps.
- [x] 1.2 Add an in-memory AI conversation store that can create, fetch, update, switch, and close AI sessions.
- [x] 1.3 Add a coordinator that maps focused terminal panes or terminal sessions to their current AI session.
- [x] 1.4 Move the existing single AI conversation state behind the store while preserving the default one-session behavior.

## 2. AI Mode State Routing

- [x] 2.1 Update AI Mode activation to select or create the focused pane's AI session.
- [x] 2.2 Scope AI drafts, transcript rendering, status updates, and ACP response handling to the selected AI session.
- [x] 2.3 Ensure switching terminal panes resolves AI state from the pane's session binding without merging conversation state.
- [x] 2.4 Ensure closing an AI session does not close the terminal pane, tab, window, or PTY-backed shell.

## 3. Terminal Corner Dock UI

- [x] 3.1 Add a small corner dock view/controller anchored inside each terminal pane or terminal surface container.
- [x] 3.2 Render an inactive minimal status affordance that is visually quieter than terminal output.
- [x] 3.3 Expand the dock on hover, keyboard focus, or AI active state to reveal icon controls for AI Mode, AI sessions, and new AI session.
- [x] 3.4 Wire the AI Mode icon to enter the selected AI session's terminal-native AI alternate screen.
- [x] 3.5 Wire the new-session icon to create and select a fresh AI session for the focused pane.

## 4. AI Session Popover

- [x] 4.1 Add a lightweight native AppKit popover for listing available AI sessions.
- [x] 4.2 Show compact session title, status, and selected state without adding a sidebar or dashboard.
- [x] 4.3 Allow selecting an existing AI session from the popover.
- [x] 4.4 Allow closing an AI session from the popover while preserving the terminal shell.
- [x] 4.5 Auto-title new AI sessions from the first prompt or a neutral fallback title.

## 5. Accessibility And Visual Polish

- [x] 5.1 Add tooltips and accessibility labels for each dock icon and popover action.
- [x] 5.2 Ensure dock controls are keyboard reachable and do not rely only on pointer hover.
- [x] 5.3 Tune icon size, hit target, alpha, and corner inset for light and dark terminal themes.
- [x] 5.4 Ensure the dock does not overlap or obscure terminal prompt/input more than the accepted minimal corner affordance.

## 6. Safety And Boundary Checks

- [x] 6.1 Add source or unit checks proving dock and AI session actions do not write AI text or session UI into PTY scrollback.
- [x] 6.2 Add checks proving agent-requested commands and file mutations still route through PermissionGate.
- [x] 6.3 Add checks proving switching AI sessions preserves separate drafts, transcripts, and status.
- [x] 6.4 Add checks proving closing an AI session leaves the terminal pane and shell running.

## 7. Documentation And Manual QA

- [x] 7.1 Update documentation for the corner dock, AI session switching, and the continued keyboard shortcut behavior.
- [x] 7.2 Document that AI sessions are in-memory only in this change.
- [x] 7.3 Manually verify default terminal launch, dock hover expansion, AI Mode entry, new AI session creation, session switching, and close-session behavior.
- [ ] 7.4 Manually verify light and dark mode visual density and terminal-first hierarchy.

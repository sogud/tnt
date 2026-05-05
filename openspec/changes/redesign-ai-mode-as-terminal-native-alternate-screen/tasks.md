## 1. Remove Cursor-Anchored AI Overlay Model

- [x] 1.1 Identify and isolate current AI overlay drawing paths in `TerminalSurfaceView`, including cursor-anchored block layout, passive shell blocks, tint rails, and shell-surface transcript rendering.
- [x] 1.2 Remove or disable shell-surface passive AI transcript rendering so AI replies no longer appear as blocks inside the shell surface after returning from AI Mode.
- [x] 1.3 Remove AI layout dependence on `TerminalFrameSnapshot.cursorX` and `cursorY` for conversation positioning.
- [x] 1.4 Keep normal shell drawing unchanged when AI Mode is inactive.

## 2. Introduce AI Alternate Screen State

- [x] 2.1 Add an explicit AI screen lifecycle for each terminal pane, covering inactive, composing, starting, thinking, typing, waiting for approval, failed, and done states.
- [x] 2.2 Keep AI conversation turns, draft text, status, and errors in a pane-owned AI screen model separate from PTY output and terminal frame snapshots.
- [x] 2.3 Preserve AI conversation state when leaving AI Mode and restore it when AI Mode is reopened in the same pane.
- [x] 2.4 Ensure `Esc` and the configured AI Mode keybinding return from AI screen to shell surface without resetting the shell session.

## 3. Render Terminal-Native AI Screen

- [x] 3.1 Implement AI alternate screen drawing in `TerminalSurfaceView` using existing `FontMetrics`, `TerminalRenderTheme`, terminal cell spacing, and cursor style.
- [x] 3.2 Design a minimal terminal-native layout with a compact mode/status line, conversation body, and prompt input area.
- [x] 3.3 Render user prompts and assistant replies as transcript turns inside the AI screen, not as shell output.
- [x] 3.4 Render structured status such as starting, thinking, typing, waiting for approval, failed, and done outside assistant body text.
- [x] 3.5 Keep the AI screen visually quiet: no cards, borders, blue rails, bottom bars, shortcut hints, AppKit text fields, placeholders, or floating panels.
- [x] 3.6 Support light and dark mode by deriving all AI screen colors from the existing terminal render theme.

## 4. Route Keyboard Input By Surface Mode

- [x] 4.1 Route normal key input and paste to PTY when shell surface is active.
- [x] 4.2 Route normal text input, paste, Backspace, and Return to AI draft handling when AI screen is active.
- [x] 4.3 Prevent AI draft input and assistant output from being written to PTY or shell scrollback.
- [x] 4.4 Keep IME marked text behavior functional for AI draft input.
- [x] 4.5 Keep mouse focus and first-responder behavior on the terminal surface when switching between shell and AI screen.

## 5. Connect ACP And Status Presentation

- [x] 5.1 Keep ACP request submission and streaming behavior behind the existing agent backend and external ACP agent boundary.
- [x] 5.2 Map ACP lifecycle events to product status states instead of transcript debug lines.
- [x] 5.3 Convert adapter startup, initialize timeout, transport, process-exit, and malformed-message failures into concise AI screen error messages.
- [x] 5.4 Keep ACP debug output and raw stderr hidden from normal AI screen unless debug mode is enabled.
- [x] 5.5 Preserve PermissionGate behavior for agent-requested commands and file edits, and show waiting-for-approval state while blocked.

## 6. Context Collection And Shell Return

- [x] 6.1 Capture or refresh bounded terminal context when entering AI Mode or submitting an AI prompt.
- [x] 6.2 Ensure context collection does not mutate shell state, execute commands, or write AI content to PTY scrollback.
- [x] 6.3 Continue updating shell session snapshots while AI screen is visible so returning to shell shows current terminal state.
- [x] 6.4 Ensure leaving AI screen returns to shell without passive answer blocks or lingering AI affordances on the shell surface.

## 7. Tests And Validation

- [x] 7.1 Add focused unit or source-level tests for AI model state transitions where practical.
- [x] 7.2 Add tests or QA coverage confirming AI text is not written to PTY output paths.
- [x] 7.3 Add manual QA steps covering default shell input, `Cmd+I` entry, prompt submit, loading state, streamed reply, error state, `Esc` return, and reopen conversation restore.
- [x] 7.4 Run `swift build --product tnt-app`: passed.
- [x] 7.5 Run `openspec validate redesign-ai-mode-as-terminal-native-alternate-screen --strict`: passed.

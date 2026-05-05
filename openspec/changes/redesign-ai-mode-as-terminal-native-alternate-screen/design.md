## Context

TNT is terminal-first: the shell surface is the default product UI, and AI Mode is the only visible agent interaction surface. The current AI Mode implementation tries to behave like terminal input by drawing prompt text, status, and replies at or near the live terminal cursor. In practice, this makes the shell surface and AI conversation compete for the same grid area. Shell output, cursor movement, window resizing, and passive transcript rendering all destabilize the user's mental model.

The selected direction is Option A from exploration: a Codex/Claude-Code-like terminal-native alternate screen. TNT remains shell-first by default, but `Cmd+I` switches the terminal view into an AI-owned screen that uses the same terminal font, metrics, theme, and cursor treatment. `Esc` or the configured AI keybinding returns to the shell surface without writing AI content into the PTY.

## Goals / Non-Goals

**Goals:**

- Make AI Mode understandable as a distinct input state without adding a dashboard, sidebar, bottom form, card, or floating overlay.
- Preserve the default shell behavior: normal typing and paste go to PTY unless AI Mode is active.
- Render AI conversation and input with terminal-native typography, spacing, and colors.
- Keep AI conversation state separate from PTY scrollback and terminal frame snapshots.
- Show clear structured status for starting, thinking, typing, permission wait, failure, and completion.
- Allow returning to shell without losing the current AI conversation.
- Keep Agent Host, ACP, PermissionGate, PTY, and terminal core ownership boundaries intact.

**Non-Goals:**

- Do not add Command, Explain, Fix, Agent, dashboard, or assistant side-panel modes.
- Do not implement a new agent brain inside TNT.
- Do not change ACP protocol semantics or the external Codex adapter integration.
- Do not write AI transcript content into the PTY or shell scrollback.
- Do not use AppKit text fields, bottom bars, floating panels, borders, cards, or persistent shortcut hints for AI input.
- Do not replace the terminal renderer technology or terminal core.

## Decisions

### Decision 1: AI Mode is an alternate screen, not a cursor-anchored overlay

When AI Mode is active, `TerminalSurfaceView` should switch from drawing the live shell snapshot to drawing an AI screen model. The shell session continues to exist, but AI Mode owns the visible surface until the user exits it.

Rationale: cursor-anchored overlays are unstable because terminal cursor position belongs to the shell process, not the AI UI. An alternate screen gives AI Mode predictable layout ownership while still feeling like a terminal application.

Alternative considered: keep inline passive AI blocks near the shell cursor. This preserves more visual continuity with shell output, but it causes layout collisions and makes multi-turn conversations difficult to read.

### Decision 2: Keep one terminal view, split the state model

The app should not add a second AppKit panel or separate visible control surface. Instead, `TerminalSurfaceView` should have separate renderable states:

```text
TerminalSurfaceView
├─ shell state
│  └─ latest TerminalFrameSnapshot from PTY/session
└─ ai screen state
   ├─ conversation turns
   ├─ draft input
   ├─ status
   ├─ permission/error presentation
   └─ active/inactive lifecycle
```

Rationale: this preserves terminal-first architecture and avoids creating an independent UI system, while making the AI state explicit enough to reason about and test.

Alternative considered: add a right-side assistant split. This is clearer than the current overlay, but it makes AI a persistent competing surface and drifts toward IDE/dashboard behavior.

### Decision 3: AI transcript never enters PTY scrollback

Assistant replies, user AI prompts, status messages, and errors should be rendered from the AI screen model only. They must not be written to the shell PTY or folded into terminal output history.

Rationale: PTY scrollback should reflect real shell output. Mixing synthetic AI transcript with shell output makes copy/paste, context collection, and user trust worse.

Alternative considered: write AI replies to terminal output for maximum simplicity. This would be easier to render but breaks the product boundary between terminal output and agent UI.

### Decision 4: Status is structured screen state, not transcript text

AI Mode should display status in a dedicated terminal-native status area, for example:

```text
codex thinking ⠙
codex typing
codex waiting for approval
codex failed: initialize timed out after 20s
```

The status must not be appended as assistant body text. Debug lines, ACP stderr, and transport events remain hidden from normal users except when converted into actionable failure text.

Rationale: the user needs to know what is happening without reading protocol noise or confusing lifecycle state with assistant prose.

Alternative considered: append `[status]` lines into the transcript. This helped debugging but made the product UI noisy and hard to trust.

### Decision 5: Exit returns to shell; reopen restores AI conversation

`Esc` or the configured AI keybinding returns to the shell surface. The AI conversation remains in memory for that terminal pane. Pressing the keybinding again restores the AI screen and current conversation.

Rationale: this gives users a clean way to move between shell work and agent conversation without losing context or contaminating shell output.

Alternative considered: leave a passive answer block on the shell surface. This was the current direction, but it still competes with shell output and creates ambiguity after the user resumes shell input.

## Risks / Trade-offs

- [Risk] Users may expect to see the shell while asking AI about it -> Mitigation: show a compact context line in AI Mode, such as `~/code/tnt · zsh · 200 lines captured`, and preserve the shell exactly on return.
- [Risk] Switching surfaces may feel less “inline” than the original idea -> Mitigation: use the same terminal font, colors, cell grid, and cursor so AI Mode still feels like a terminal program.
- [Risk] Long AI conversations can become a mini chat app -> Mitigation: keep layout minimal, terminal-native, and bound to the current terminal pane; do not add chat controls, sidebars, or top-level modes.
- [Risk] Agent errors may remain hard to diagnose if debug output is hidden -> Mitigation: map known ACP/adapter failures to concise product errors and keep opt-in debug logging separate.
- [Risk] Shell output arriving while AI Mode is active may surprise users on return -> Mitigation: continue updating shell snapshot in the background, and return to the latest shell surface without writing AI state into it.

## Why

The current AI Mode is difficult to use because it draws draft text, agent status, and assistant replies as cursor-anchored overlays on top of the live shell surface. This makes the user lose track of whether TNT is in shell input, AI input, or passive transcript display, and it creates unstable positioning when terminal output changes.

TNT should keep the terminal as the default product surface, but AI Mode needs its own terminal-native interaction space: a Codex/Claude-Code-like alternate screen that is visually terminal-like, stateful, and predictable.

## What Changes

- Replace the current cursor-anchored AI overlay model with a terminal-native AI alternate screen.
- Keep normal TNT startup and default keyboard input shell-first: all regular input continues to go to the PTY unless AI Mode is active.
- Use the configured AI Mode keybinding, default `Cmd+I`, to switch from shell surface to AI surface.
- Render the AI surface with the same terminal font, cell metrics, foreground/background theme, and cursor style as the terminal renderer.
- Keep AI conversation, draft input, loading state, errors, and permission status inside the AI alternate screen instead of drawing them as passive blocks inside the shell surface.
- Return to the exact shell surface with `Esc` or the configured AI Mode toggle, without writing AI transcript content to PTY scrollback.
- Preserve the latest AI conversation when returning to shell so reopening AI Mode restores the conversation.
- Productize AI states such as starting, thinking, typing, waiting for approval, failed, and done as structured screen state, not assistant body text.
- Remove visible shell-surface AI affordances that compete with terminal output, including bottom shortcut hints, cards, borders, and floating text fields.
- Do not add Command, Explain, Fix, Agent tabs, dashboards, or separate top-level modes.

## Capabilities

### New Capabilities
- `ai-mode-ui`: Defines the terminal-native AI alternate screen, AI conversation rendering, input behavior, status states, and shell return behavior.

### Modified Capabilities
- `minimal-ui`: Replace terminal cursor-anchored AI input requirements with the terminal-native alternate screen model while preserving terminal-first behavior.
- `agent-host`: Clarify that the single visible Agent Host surface is the AI alternate screen, not a shell overlay or separate dashboard.
- `context-collector`: Clarify when terminal context is captured as the user enters or submits from AI alternate screen, without blocking rendering or mutating shell state.

## Impact

- Affected code: `Sources/TNTApp/TerminalSurfaceView.swift`, `Sources/TNTApp/AIConversationModel.swift`, `Sources/TNTApp/MainWindowController.swift`, and related AI Mode event handling.
- Affected specs: `minimal-ui`, `agent-host`, `context-collector`, plus new `ai-mode-ui`.
- Runtime behavior changes: AI Mode becomes a surface switch inside the terminal view instead of an overlay drawn at the shell cursor.
- No changes to ACP protocol, agent registry, PermissionGate policy, PTY ownership, terminal core, Ghostty bridge, or terminal rendering technology.

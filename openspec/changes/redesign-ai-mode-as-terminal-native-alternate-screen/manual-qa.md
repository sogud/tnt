# Manual QA: AI Alternate Screen

1. Launch TNT and confirm default typing goes to the shell.
2. Press the configured AI Mode shortcut, default `Cmd+I`.
3. Confirm the shell surface is replaced by a terminal-native `codex` alternate screen.
4. Confirm there is no bottom bar, blue rail, card, border, AppKit text field, or shell-surface passive block.
5. Type a prompt and confirm the text appears on the AI screen prompt line, not in the shell.
6. Press Return and confirm `codex starting`, `codex thinking`, or `codex typing` is visible as status.
7. Confirm assistant text appears as conversation content inside the AI screen.
8. Press Esc and confirm TNT returns to the shell with no AI answer block left on the shell surface.
9. Type `pwd` in shell and confirm it goes to PTY.
10. Press `Cmd+I` again and confirm the previous AI conversation is restored.
11. Trigger or simulate an ACP startup failure and confirm the AI screen shows a concise product error instead of raw debug protocol lines.
12. Repeat in light and dark appearance and confirm AI colors are derived from the terminal theme.

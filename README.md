# TNT

TNT is Thinking Native Terminal: a minimal native macOS terminal and ACP client.

The terminal is the primary UI. AI is exposed through one small AI Mode surface, and external coding agents are hosted through ACP. TNT is an Agent Host, not a built-in coding-agent brain.

## Current Status

TNT currently provides a native AppKit terminal shell with macOS PTY execution, a CoreGraphics/CoreText renderer, editable Settings, one AI Mode surface, and minimal native terminal organization primitives.

Terminal organization is intentionally thin: TNT uses AppKit for native windows, tabs, and split panes, while terminal emulation remains behind `TNTGhosttyBridge`.

## MVP Scope

- Native macOS app using Swift and AppKit.
- Terminal-first default interface.
- One visible AI Mode, opened by the configured AI Mode keybinding.
- ACP client support for external coding agents.
- ACP registry-backed setup for external adapters such as Codex ACP, while keeping agents as separate stdio processes.
- PermissionGate enforcement for agent-requested commands and file edits.
- `libghostty` embedded through the `TNTGhosttyBridge` C boundary, with VT emulation and terminal state powered by `libghostty-vt`.
- macOS PTY APIs for local shell execution.
- CoreGraphics and CoreText for the first renderer.
- Native terminal windows, tabs, and split panes as terminal organization primitives.
- Two user-facing configuration files:
  - `~/.config/tnt/config.ghostty` for terminal appearance and behavior.
  - `~/.config/tnt/tnt.toml` for UI, keybindings, AI, ACP agents, and safety policy.

## Non-Goals

TNT is not:

- A Ghostty fork.
- A WezTerm fork.
- A Warp clone.
- An Electron app.
- An xterm.js app.
- A WebView terminal.
- A full coding-agent implementation in the MVP.
- A Metal renderer in the MVP.
- A custom terminal multiplexer UI when native AppKit primitives are sufficient.

## Terminal Organization

TNT keeps terminal organization native and minimal:

- `Cmd+N`: new terminal window.
- `Cmd+T`: new native terminal tab.
- `Cmd+D`: split the focused pane to the right.
- `Cmd+Shift+D`: split the focused pane down.
- `Cmd+W`: close the focused split pane, or close the window/tab when only one pane remains.

Each pane owns an independent `TerminalSurfaceView`, `TerminalSession`, PTY-backed shell, and Ghostty-backed terminal state through the existing TNT boundaries. TNT does not create tabs or splits by injecting `tmux`, `zellij`, or shell commands into the PTY.

## AI Mode And Sessions

AI Mode remains the only visible AI surface. It can still be opened with the configured AI Mode keybinding, and TNT also exposes a quiet terminal corner dock so the AI entry point is discoverable without adding a toolbar, sidebar, dashboard, or bottom shortcut bar.

The corner dock is anchored inside each terminal pane. By default it stays visually quiet; hover, keyboard focus, or active AI work expands it to show small icon controls for AI Mode, AI sessions, and creating a new AI session.

AI sessions are runtime-only in this change:

- Each AI session owns its own draft, transcript, status, and ACP conversation runtime.
- Switching AI sessions does not merge prompts or responses between sessions.
- Closing an AI session does not close the terminal pane, tab, window, or PTY-backed shell.
- Agent-requested command execution and file edits still route through PermissionGate.
- AI session UI and transcripts are not written into PTY scrollback.

## ACP Agents And Codex

TNT is an ACP client and Agent Host. It does not implement Codex, Claude, Gemini, or any other coding-agent brain.

Codex is supported through an external `codex-acp` stdio adapter. Settings can install or update the Codex adapter from ACP registry metadata, then writes a normal `[[agents]]` entry to `~/.config/tnt/tnt.toml`. TNT launches that configured adapter as an external ACP process.

Manual agent commands remain supported. Registry-installed agents and manually configured agents use the same runtime path and the same PermissionGate approval boundary for agent-requested commands and file edits.

Manual QA for registry-backed Codex:

- Open Settings, go to Agents, and use `Install/Update Codex`.
- Confirm Settings writes a normal `codex` `[[agents]]` entry to `~/.config/tnt/tnt.toml`.
- Disable network access after installation and confirm AI Mode still launches the installed adapter from the configured command path.
- Replace the agent command manually in `tnt.toml`, reload Settings, and confirm TNT preserves the manual command unless `Install/Update Codex` is explicitly used again.

## Repository Layout

- `Package.swift` reserves the intended Swift package target boundaries.
- `Sources/TNTApp` owns future AppKit app code.
- `Sources/TNTCore` owns future terminal core orchestration.
- `Sources/TNTGhosttyBridge` owns the future C bridge to the `libghostty` C API surface used by TNT, including VT emulation and terminal state powered by `libghostty-vt`.
- `Sources/TNTRenderer` owns future CoreGraphics/CoreText rendering.
- `Sources/TNTACP` owns future ACP client transport and lifecycle.
- `Sources/TNTConfig` owns future `config.ghostty` and `tnt.toml` loading.
- `Sources/TNTSafety` owns future PermissionGate and safety policy enforcement.
- `Sources/TNTCLI` owns future CLI support.
- `Tests/*` reserves future test ownership for the same boundaries.
- `shell/tnt.zsh` and `shell/install.sh` are placeholders for future shell integration.

## Bootstrap Constraints

The skeleton intentionally avoids runtime behavior. Future changes should add implementation behind the existing module boundaries and keep agent effects behind PermissionGate.


## Ghostty Embedding Architecture

TNT is not a Ghostty fork. TNT embeds Ghostty core through `libghostty` and keeps all Ghostty API access behind the TNT-owned C wrapper `TNTGhosttyBridge`.

Architecture flow:

```text
Swift / AppKit
  -> TNTGhosttyBridge
  -> libghostty C API
  -> libghostty-vt terminal emulation / state
  -> frame snapshot
  -> CoreText renderer
```

`libghostty` is the broader Ghostty embeddable terminal core library / C API surface used by TNT. `libghostty-vt` is the VT parsing, terminal emulation, and terminal state layer inside that Ghostty core. Swift code must not call `libghostty` or `libghostty-vt` APIs directly; Swift may only call `TNTGhosttyBridge`.

TNT owns the native AppKit UI, PTY/session management, ACP client, PermissionGate, and configuration. Ghostty/libghostty owns terminal emulation primitives.

# TNT

TNT is Thinking Native Terminal: a minimal native macOS terminal and ACP client.

The terminal is the primary UI. AI is exposed through one small AI Mode surface, and external coding agents are hosted through ACP. TNT is an Agent Host, not a built-in coding-agent brain.

## Current Status

This repository is currently a bootstrap skeleton. It defines the intended module boundaries and project rules before runtime implementation begins.

There is no working terminal, PTY session, renderer, ACP transport, AI loop, shell integration, or fake terminal UI in this change.

## MVP Scope

- Native macOS app using Swift and AppKit.
- Terminal-first default interface.
- One visible AI Mode, opened by the configured AI Mode keybinding.
- ACP client support for external coding agents.
- PermissionGate enforcement for agent-requested commands and file edits.
- `libghostty-vt` based terminal emulation through the `TNTGhosttyBridge` C boundary.
- macOS PTY APIs for local shell execution.
- CoreGraphics and CoreText for the first renderer.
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

## Repository Layout

- `Package.swift` reserves the intended Swift package target boundaries.
- `Sources/TNTApp` owns future AppKit app code.
- `Sources/TNTCore` owns future terminal core orchestration.
- `Sources/TNTGhosttyBridge` owns the future C bridge to `libghostty-vt`.
- `Sources/TNTRenderer` owns future CoreGraphics/CoreText rendering.
- `Sources/TNTACP` owns future ACP client transport and lifecycle.
- `Sources/TNTConfig` owns future `config.ghostty` and `tnt.toml` loading.
- `Sources/TNTSafety` owns future PermissionGate and safety policy enforcement.
- `Sources/TNTCLI` owns future CLI support.
- `Tests/*` reserves future test ownership for the same boundaries.
- `shell/tnt.zsh` and `shell/install.sh` are placeholders for future shell integration.

## Bootstrap Constraints

The skeleton intentionally avoids runtime behavior. Future changes should add implementation behind the existing module boundaries and keep agent effects behind PermissionGate.

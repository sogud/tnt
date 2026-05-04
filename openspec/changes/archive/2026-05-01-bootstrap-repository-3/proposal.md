## Why

TNT needs a clean repository foundation before implementation starts so the product constraints are explicit and enforceable. This change establishes the minimal native macOS terminal and ACP host shape without building terminal, renderer, PTY, ACP, or AI behavior yet.

## What Changes

- Add a repository skeleton for a Swift + AppKit macOS app named TNT, with placeholder source and test module directories.
- Add root project guidance that locks in the terminal-first UI, single AI Mode surface, ACP host boundary, PermissionGate safety boundary, Ghostty bridge boundary, and non-blocking rendering rule.
- Add placeholders for SwiftPM, shell integration, and install script files.
- Define OpenSpec capabilities for the product, UI, terminal core, Ghostty bridge, PTY session, renderer, configuration, ACP client, agent host, context collector, permission gate, safety policy, and CLI.
- Keep all implementation details as contracts and tasks only; this change does not implement terminal logic, libghostty integration, PTY, rendering, ACP, AI, or a fake terminal UI.

## Capabilities

### New Capabilities

- `product`: Defines TNT's product identity, MVP boundaries, and non-goals.
- `minimal-ui`: Defines terminal-first AppKit UI behavior with one visible AI Mode.
- `terminal-core`: Defines the terminal core boundary around embedded `libghostty`, with VT emulation and terminal state powered by `libghostty-vt`, without direct Swift access.
- `ghostty-bridge`: Defines the C wrapper boundary named `TNTGhosttyBridge`.
- `pty-session`: Defines macOS PTY shell execution boundaries.
- `renderer`: Defines the MVP CoreGraphics/CoreText renderer boundary and excludes Metal.
- `config`: Defines the two-file configuration model for `config.ghostty` and `tnt.toml`.
- `acp-client`: Defines ACP client connection requirements for external coding agents.
- `agent-host`: Defines TNT as an Agent Host rather than an agent brain.
- `context-collector`: Defines terminal-context collection for AI Mode without blocking rendering.
- `permission-gate`: Defines the command/file-edit approval boundary.
- `safety`: Defines safety policy requirements loaded from `tnt.toml`.
- `cli`: Defines the minimal CLI and shell integration skeleton boundary.

### Modified Capabilities

- None.

## Impact

- Creates root documentation and placeholder project files: `AGENTS.md`, `README.md`, `Package.swift`, `shell/tnt.zsh`, and `shell/install.sh`.
- Creates source module directories under `Sources/` for app, core, bridge, renderer, ACP, config, safety, and CLI boundaries.
- Creates test directories under `Tests/` for the bridge, core, renderer, ACP, config, and safety boundaries.
- Creates OpenSpec specs for all MVP capability boundaries.
- No runtime behavior, terminal emulation, PTY execution, rendering, ACP transport, AI loop, or UI implementation is added by this change.

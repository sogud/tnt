# TNT Project Rules

TNT is Thinking Native Terminal: a minimal native macOS terminal and ACP client. The terminal is the product's primary UI surface.

## Product Boundaries

- Build TNT as a native macOS app using Swift and AppKit.
- Treat the terminal as the default and primary UI.
- Expose only one visible AI Mode surface, opened by the configured AI Mode keybinding.
- Do not expose Command, Explain, Fix, or Agent as separate top-level UI modes, buttons, tabs, or panels in the MVP.
- Keep AI workflow complexity internal to AI Mode.
- TNT is an Agent Host for external ACP agents. It is not the agent brain in the MVP.
- Do not build TNT as a Ghostty fork, WezTerm fork, Warp clone, Electron app, xterm.js app, or WebView terminal.

## Terminal Core And Rendering

- Embed `libghostty` through `TNTGhosttyBridge` when terminal emulation is implemented. The VT emulation and terminal state are powered by `libghostty-vt`.
- Route every `libghostty` and `libghostty-vt` access through the TNT-owned C wrapper boundary named `TNTGhosttyBridge`.
- Swift modules must not import, bind, or call `libghostty` or `libghostty-vt` APIs directly. Swift may only call `TNTGhosttyBridge`.
- Use macOS PTY APIs for local shell execution.
- Keep PTY ownership separate from rendering, ACP transport, configuration, and safety policy ownership.
- Use CoreGraphics and CoreText for the MVP renderer.
- Do not implement Metal rendering in the MVP.
- Terminal rendering must never wait for AI, ACP, agent-host, context-collection, or PermissionGate work.

## ACP And Agent Hosting

- Use ACP as the only MVP protocol for external coding agents.
- Load ACP agents from `[[agents]]` entries in `~/.config/tnt/tnt.toml`.
- Support `stdio` transport when ACP transport is implemented.
- Treat registry-backed adapters such as Codex ACP as external ACP stdio processes, not TNT-owned agent logic.
- Use ACP registry metadata only for discovery, installation, update, and diagnostics; `tnt.toml` remains the runtime source of configured agents.
- Keep ACP client work independent from terminal rendering.
- Do not add a hidden full coding-agent loop inside TNT for the MVP.

## PermissionGate And Safety

- Route all agent-requested command execution through PermissionGate before execution.
- Agents must not execute commands directly (including by writing into the terminal PTY); all command execution MUST be approved by PermissionGate.
- Route all agent-requested file creation, modification, or deletion through PermissionGate before filesystem mutation.
- ACP agents must not bypass PermissionGate by writing commands directly into the terminal PTY.
- Read-only agent tools may skip confirmation only when safety policy permits it.
- High-risk actions must require confirmation when `confirm_high_risk` is enabled.
- Default to requiring confirmation for command execution, file edits, and high-risk actions when safety policy is missing or invalid.
- Future CLI or shell integration must not create an agent command or file-edit bypass around PermissionGate.

## Configuration Ownership

- Use `~/.config/tnt/config.ghostty` for terminal appearance, font, colors, cursor, scrollback, and terminal behavior.
- Use `~/.config/tnt/tnt.toml` for UI, keybindings, AI, ACP agents, and safety policy.
- Do not introduce additional user-facing configuration files for the MVP without an OpenSpec change.

## Bootstrap Rule

This bootstrap repository is a skeleton only. It must not implement terminal emulation, `libghostty` integration, PTY creation or I/O, rendering, ACP transport, AI behavior, shell integration, or a fake terminal UI.

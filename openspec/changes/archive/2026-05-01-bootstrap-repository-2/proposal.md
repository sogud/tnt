## Why

TNT needs a clean, enforceable starting point that captures its product boundaries (terminal-first, single AI Mode, ACP agent hosting, and PermissionGate safety) before any runtime implementation begins.

## What Changes

- Define the bootstrap repository layout (docs, placeholders, module directories, test directories).
- Add placeholders for SwiftPM manifest and shell integration entrypoints without introducing runnable behavior.
- Add OpenSpec capability specs covering product, UI, terminal core boundaries, ACP agent hosting, config ownership, and safety/PermissionGate.
- Remove any accidental non-bootstrap runtime implementation so the repo remains a true skeleton.

## Capabilities

### New Capabilities

- `product`: Product identity, non-goals, and MVP agent boundary.
- `minimal-ui`: Terminal-first default UI and single visible AI Mode surface.
- `terminal-core`: Terminal-core boundary rules and Swift isolation from libghostty.
- `ghostty-bridge`: The required `TNTGhosttyBridge` C-wrapper boundary for all `libghostty` access, including `libghostty-vt` terminal emulation/state.
- `pty-session`: PTY ownership boundary and non-blocking rendering constraints.
- `renderer`: CoreGraphics/CoreText renderer boundary and non-blocking constraints.
- `config`: Two-file config ownership (`config.ghostty` and `tnt.toml`) and responsibilities.
- `acp-client`: ACP-only agent protocol and stdio transport support requirements.
- `agent-host`: Agent hosting boundary (host, not brain) and lifecycle separation.
- `context-collector`: Context collection ownership and non-blocking constraints.
- `permission-gate`: Central approval boundary for agent-requested commands and filesystem mutations.
- `safety`: Safety policy defaults and confirmation requirements.
- `cli`: Future CLI ownership boundary and policy alignment.

### Modified Capabilities

<!-- None -->

## Impact

- Adds/updates only repository skeleton artifacts and OpenSpec documentation.
- Ensures no terminal emulation, libghostty integration, PTY, renderer, ACP, AI, or fake terminal UI is implemented in the bootstrap.

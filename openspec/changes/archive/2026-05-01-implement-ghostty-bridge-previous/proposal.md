## Why

TNT needs its first real terminal-core integration boundary before Swift terminal orchestration can be implemented safely. A TNT-owned C bridge API around the `libghostty` C API surface keeps Swift isolated from upstream `libghostty` and `libghostty-vt` headers and gives future Swift modules a stable contract even if the upstream library changes.

## What Changes

- Implement the `TNTGhosttyBridge` ownership layer only.
- Add the public bridge header at `Sources/TNTGhosttyBridge/include/TNTGhosttyBridge.h`.
- Add the C bridge implementation at `Sources/TNTGhosttyBridge/TNTGhosttyBridge.c`.
- Add a Swift terminal-core wrapper at `Sources/TNTCore/GhosttyTerminalCore.swift`.
- Add bridge-focused tests at `Tests/TNTGhosttyBridgeTests/TNTGhosttyBridgeTests.swift`.
- Expose a stable TNT-owned C API for terminal create/destroy, VT input, resize, frame snapshot building/freeing, key encoding, and paste encoding.
- Convert C `TNTFrame` data into immutable Swift `TerminalFrameSnapshot`, `TerminalCell`, and `TerminalColor` values without exposing raw C frame pointers to UI.
- If real `libghostty` cannot be linked immediately, including the `libghostty-vt` terminal emulation/state layer, use a clearly marked `TEMPORARY_MOCK_BACKEND` behind the same `TNTGhosttyBridge` API and document the remaining real-linking work.
- Do not implement UI, PTY, renderer, ACP, AI, or shell integration behavior.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `ghostty-bridge`: Replace the bootstrap placeholder with requirements for the stable TNT-owned C bridge API, Swift isolation, optional temporary mock backend, frame memory ownership, and bridge tests.
- `terminal-core`: Add requirements for `GhosttyTerminalCore` as the Swift wrapper around `TNTGhosttyBridge`, immutable frame snapshots, safe terminal lifetime management, and direct-import prevention.

## Impact

- Affected files:
  - `Sources/TNTGhosttyBridge/include/TNTGhosttyBridge.h`
  - `Sources/TNTGhosttyBridge/TNTGhosttyBridge.c`
  - `Sources/TNTCore/GhosttyTerminalCore.swift`
  - `Tests/TNTGhosttyBridgeTests/TNTGhosttyBridgeTests.swift`
- Affected specs: `ghostty-bridge`, `terminal-core`.
- The bridge API becomes the stable internal contract for future renderer, PTY, and app work, but this change does not implement those layers.
- If `TEMPORARY_MOCK_BACKEND` is used, the implementation remains testable but real `libghostty` wiring, including the `libghostty-vt` terminal emulation/state layer must be planned before UI or renderer work proceeds.

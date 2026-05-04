## 1. Bridge Public API

- [x] 1.1 Create `Sources/TNTGhosttyBridge/include/TNTGhosttyBridge.h` with the exact TNT-owned C types and function declarations from the design.
- [x] 1.2 Ensure the public bridge header includes only stable C/system headers needed for the API and does not include upstream `libghostty` headers.
- [x] 1.3 Add C/C++ interoperability guards to the public header without exposing implementation details.

## 2. Bridge Implementation

- [x] 2.1 Create `Sources/TNTGhosttyBridge/TNTGhosttyBridge.c` with opaque `TNTTerminal` ownership and safe create/destroy behavior.
- [x] 2.2 Implement `tnt_terminal_write_vt` behind the bridge API without exposing upstream `libghostty` symbols through the public header.
- [x] 2.3 Implement `tnt_terminal_resize` and preserve updated cols, rows, cell width, and cell height state through the bridge.
- [x] 2.4 Implement `tnt_terminal_build_frame` so it populates `TNTFrame` and bridge-owned `TNTCell` memory.
- [x] 2.5 Implement `tnt_frame_free` so every successful frame build can be released safely and idempotently for caller-owned frame structs.
- [x] 2.6 Implement `tnt_terminal_encode_key` and `tnt_terminal_encode_paste` behind the stable API.
- [x] 2.7 If real `libghostty` cannot be linked, including the `libghostty-vt` terminal emulation/state layer, add a clearly marked `TEMPORARY_MOCK_BACKEND` behind the same API and document the exact remaining real-backend wiring work in source comments.
- [x] 2.8 Verify the bridge implementation does not add UI, PTY, renderer, ACP, AI, or shell integration behavior.

## 3. Swift Terminal Core Wrapper

- [x] 3.1 Create `Sources/TNTCore/GhosttyTerminalCore.swift`.
- [x] 3.2 Define immutable `TerminalFrameSnapshot`, `TerminalCell`, and `TerminalColor` structs matching the design.
- [x] 3.3 Implement `GhosttyTerminalCore` so it privately owns a `TNTTerminal` pointer, creates it through `tnt_terminal_create`, and destroys it through `tnt_terminal_destroy`.
- [x] 3.4 Expose `writeVT(data:)`, `resize(cols:rows:cellWidth:cellHeight:)`, and `buildFrameSnapshot()`.
- [x] 3.5 Convert every `TNTFrame` into Swift snapshot values without exposing raw C frame pointers or bridge-owned cell buffers to callers.
- [x] 3.6 Ensure `buildFrameSnapshot()` calls `tnt_frame_free` after copying successful C frame data.
- [x] 3.7 Verify Swift files do not import upstream `libghostty` headers or modules directly.

## 4. Tests

- [x] 4.1 Create `Tests/TNTGhosttyBridgeTests/TNTGhosttyBridgeTests.swift`.
- [x] 4.2 Add a lifecycle test that creates and destroys a terminal.
- [x] 4.3 Add a VT write/frame test that writes `hello\r\n`, builds a frame, and asserts visible cells contain `hello`.
- [x] 4.4 Add a resize test that resizes the terminal and asserts the next frame has the new cols and rows.
- [x] 4.5 Add a source-scan test that fails if Swift files import `libghostty` headers or modules directly.

## 5. Verification

- [x] 5.1 Run the focused Swift package tests for the bridge/core change.
- [x] 5.2 Run `openspec validate implement-ghostty-bridge --strict`.
- [x] 5.3 Confirm the change only created the requested bridge, core wrapper, and bridge test files unless a minimal package metadata adjustment is required for tests.

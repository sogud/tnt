## 1. Package Setup

- [x] 1.1 Add `TNTGhosttyBridge` C target with public headers
- [x] 1.2 Add `TNTCore` Swift target depending on `TNTGhosttyBridge`
- [x] 1.3 Add `TNTGhosttyBridgeTests` test target depending on `TNTCore`

## 2. Bridge API

- [x] 2.1 Create `Sources/TNTGhosttyBridge/include/TNTGhosttyBridge.h` with the specified stable API
- [x] 2.2 Implement `Sources/TNTGhosttyBridge/TNTGhosttyBridge.c` with a `TEMPORARY_MOCK_BACKEND`
- [x] 2.3 Implement `tnt_terminal_encode_key` and `tnt_terminal_encode_paste` stubs with safe output sizing
- [x] 2.4 Implement `tnt_terminal_build_frame` and `tnt_frame_free` with explicit ownership rules

## 3. Swift Core Wrapper

- [x] 3.1 Create `Sources/TNTCore/GhosttyTerminalCore.swift` with `GhosttyTerminalCore` and snapshot value types
- [x] 3.2 Implement `writeVT(data:)`, `resize(...)`, and `buildFrameSnapshot()` bridging to C
- [x] 3.3 Ensure snapshot conversion frees C frame and never leaks raw pointers

## 4. Tests

- [x] 4.1 Add test: create and destroy terminal
- [x] 4.2 Add test: write `hello\\r\\n`, build frame, and assert visible cells contain `hello`
- [x] 4.3 Add test: resize terminal and assert new cols/rows in snapshot
- [x] 4.4 Add test: assert Swift sources do not import or reference `libghostty` directly

## 5. Validation

- [x] 5.1 Run `openspec validate implement-ghostty-bridge`
- [x] 5.2 Run `swift test` and ensure all tests pass

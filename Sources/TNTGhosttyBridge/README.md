# TNTGhosttyBridge

`TNTGhosttyBridge` is TNT’s stable C ABI boundary for terminal emulation services.

## TEMPORARY_MOCK_BACKEND

This target currently uses a `TEMPORARY_MOCK_BACKEND` implementation in `TNTGhosttyBridge.c` so the bridge ABI, Swift wrapper, and tests can land before `libghostty-vt` is linked.

## What remains to wire real `libghostty-vt`

- Add `libghostty-vt` as a linked dependency for the `TNTGhosttyBridge` target (SPM system library, binary target, or other packaging decision).
- Replace the mock `TNTTerminal` implementation with a thin wrapper over `libghostty-vt` state.
- Implement `tnt_terminal_write_vt`, `tnt_terminal_resize`, `tnt_terminal_build_frame`, and input encoding in terms of `libghostty-vt`.
- Keep the public header `include/TNTGhosttyBridge.h` stable so Swift callers (`TNTCore`) do not change.

No UI, PTY, renderer, ACP, or AI work should be built on top of the mock backend.


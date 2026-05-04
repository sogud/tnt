# TNTGhosttyBridge

`TNTGhosttyBridge` is TNT’s stable C ABI boundary to the `libghostty` C API surface used by TNT. VT emulation and terminal state are powered by `libghostty-vt` inside the Ghostty core.

## TEMPORARY_MOCK_BACKEND

This target currently uses a `TEMPORARY_MOCK_BACKEND` implementation in `TNTGhosttyBridge.c` so the bridge ABI, Swift wrapper, and tests can land before `libghostty-vt` is linked.

The mock backend is intentionally limited. It now preserves UTF-8 scalar output, consumes common ANSI/CSI/OSC control sequences, and supports basic clear/home/cursor movement well enough for stability tests, but it is not a full terminal emulator and must not become the product terminal core.

Bridge lifecycle stress coverage lives in `Tests/TNTGhosttyBridgeTests` and repeatedly exercises create, write, resize, frame build/free, and destroy cycles to catch obvious ownership regressions while the real `libghostty` integration, including `libghostty-vt` terminal emulation/state is pending.

## What remains to wire real `libghostty-vt`

- Build and install Ghostty's `lib-vt` target, then build TNT with `TNT_GHOSTTY_VT_PREFIX=/path/to/libghostty-vt/install`.
- `Package.swift` links `TNTGhosttyBridge` against `libghostty-vt` when `TNT_GHOSTTY_VT_PREFIX` is set.
- The bridge currently uses real `libghostty-vt` C APIs for paste safety and key encoding when linked.
- Replace the remaining `TNTTerminal` grid/frame implementation with a thin wrapper over a real `libghostty` C API surface once Ghostty exposes or TNT adds a stable C shim for terminal create/write/resize/frame state.
- Keep the public header `include/TNTGhosttyBridge.h` stable so Swift callers (`TNTCore`) do not change.

No UI, PTY, renderer, ACP, or AI work should be built on top of the mock backend.

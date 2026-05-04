## Why

TNT needs a stable, TNT-owned boundary around `libghostty-vt` so terminal emulation can evolve independently from Swift/AppKit and so Swift never imports or calls `libghostty` directly. This change establishes that boundary early, with tests, to de-risk later real integration work.

## What Changes

- Introduce a new C bridge module `TNTGhosttyBridge` that exposes a TNT-owned, stable C API for terminal state and input encoding.
- Add a Swift wrapper `GhosttyTerminalCore` that owns a `TNTTerminal*`, writes VT bytes, resizes, and converts C frames into immutable Swift snapshots.
- Add a TEMPORARY mock backend behind the same bridge API when real `libghostty` linking, including `libghostty-vt` is not yet wired.
- Add unit tests covering create/destroy, writing `hello\r\n`, frame snapshot contents, resize behavior, and that Swift does not import `libghostty` headers.

## Capabilities

### New Capabilities

<!-- none -->

### Modified Capabilities

- `ghostty-bridge`: Define the stable TNT-owned C bridge API surface and the Swift isolation rules around `libghostty-vt`.
- `terminal-core`: Define the Swift `TerminalFrameSnapshot` model and the `GhosttyTerminalCore` responsibilities over the bridge.

## Impact

- New SPM targets/modules: `TNTGhosttyBridge` (C) and `TNTCore` (Swift).
- Adds a C compilation path and a public header under `Sources/TNTGhosttyBridge/include/`.
- Adds unit tests that will run in CI/local development.
- Real `libghostty-vt` linking can be wired later without changing Swift callers, by swapping the bridge backend implementation.

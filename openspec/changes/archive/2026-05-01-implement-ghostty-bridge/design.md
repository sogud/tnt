## Context

TNT is a native macOS terminal app. The project embeds `libghostty` through `TNTGhosttyBridge`, with VT emulation and terminal state powered by `libghostty-vt`, but Swift modules must remain isolated from `libghostty` headers and APIs. The bootstrap repository has placeholder specs and no working integration yet.

This change implements the first real integration surface: a TNT-owned, stable C API (`TNTGhosttyBridge`) and a small Swift wrapper (`GhosttyTerminalCore`) that exposes an immutable frame snapshot model suitable for future rendering, without implementing UI, PTY, ACP, or AI.

## Goals / Non-Goals

**Goals:**
- Establish a stable C ABI owned by TNT for terminal emulation services.
- Ensure Swift modules never import or call `libghostty` or `libghostty-vt` directly.
- Provide a Swift-facing API that owns lifetime safely and returns immutable frame snapshots.
- Provide tests that lock in the boundary and basic expected behavior (write bytes → frame snapshot).
- Allow a temporary mock backend to unblock the bridge and Swift wrapper while real `libghostty` linking, including `libghostty-vt` is wired later.

**Non-Goals:**
- Implement UI, renderer, or any view layer.
- Implement PTY creation/I/O or shell execution.
- Implement ACP transport, agent hosting, AI behavior, context collection, or PermissionGate enforcement.
- Optimize terminal emulation correctness/performance beyond what is needed to validate the bridge boundary.

## Decisions

- **C-first bridge boundary (`TNTGhosttyBridge`)**: expose an opaque `TNTTerminal*` with operations for creation, destruction, VT writes, resize, and “build frame” snapshot extraction. This keeps Swift insulated from any upstream `libghostty` C API churn and makes linking decisions local to the bridge implementation.
- **Stable value model for frames**: the C API returns a `TNTFrame` containing a flat `cells` buffer of `TNTCell` values plus metadata (geometry, cursor state, colors). The bridge owns allocation for `cells`, and the caller frees via `tnt_frame_free`.
- **Swift immutable snapshot conversion**: `GhosttyTerminalCore` converts `TNTFrame` into `TerminalFrameSnapshot` (value types + `[TerminalCell]`) and frees the C frame immediately, ensuring no raw C pointers escape to higher layers.
- **Temporary mock backend**: when `libghostty-vt` is not yet linked, the bridge uses an internal, clearly named mock backend that stores the most recent visible text and paints it into the frame buffer. This preserves the bridge API and test contract, while making it explicit what remains for real integration.
- **Swift isolation enforcement by test**: add a guard test that scans Swift source files and asserts no `import libghostty` (or direct header/module references) are present.

## Risks / Trade-offs

- **[Risk] Mock backend diverges from real `libghostty` behavior, including `libghostty-vt` terminal emulation/state** → **Mitigation**: keep mock behavior minimal and clearly documented; treat it as a placeholder; ensure the bridge API is still compatible with a future real implementation.
- **[Risk] Memory ownership bugs (leaks / double-free)** → **Mitigation**: strict C ownership rules (`tnt_frame_free`), Swift `deinit` destroys terminal, unit tests exercise create/destroy and snapshot extraction.
- **[Risk] API instability pressure** → **Mitigation**: keep the bridge API conservative (opaque terminal, explicit options struct, explicit free), and treat it as the contract of record between Swift and `libghostty-vt`.

## Why

TNT needs a practical path to remove the temporary bridge backend without waiting for Ghostty to expose every terminal/frame primitive through a stable public C API. Vendoring a pinned Ghostty source snapshot lets TNT build a small TNT-owned shim around Ghostty's terminal core while preserving the Swift/AppKit product boundary.

## What Changes

- Add a pinned local Ghostty source dependency under a vendor-owned path.
- Add documentation for the exact Ghostty version/source URL, checksum or commit, and update procedure.
- Add build scripts or package wiring needed to build Ghostty's terminal-core artifacts for TNT.
- Prepare for a TNT-owned shim that exposes only the stable `TNTGhosttyBridge` C ABI to Swift.
- Keep TNT's UI, PTY/session management, ACP client, PermissionGate, and config ownership unchanged.
- Do not implement new UI, terminal features, plugins, Agent workflows, or runtime behavior in this change.
- Do not bind Swift directly to Ghostty headers, Zig modules, `libghostty`, or `libghostty-vt` internals.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `ghostty-bridge`: Clarify that vendored Ghostty source may be used behind `TNTGhosttyBridge`, and that any TNT-specific shim remains private to the bridge boundary.
- `terminal-core`: Clarify that the Swift terminal core continues to depend only on `TNTGhosttyBridge`, even when Ghostty source is vendored and built locally.

## Impact

- Affected paths: `vendor/ghostty` or equivalent vendored source path, `scripts/`, `Package.swift`, `Sources/TNTGhosttyBridge`, `Sources/TNTGhosttyBridge/include`, and bridge documentation.
- Affected dependencies: Ghostty source snapshot and the Zig/Xcode toolchain required to build the shim/artifacts.
- No user-facing config changes.
- No runtime behavior changes until a later change replaces the temporary bridge backend with the TNT-owned Ghostty shim.

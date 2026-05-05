## Context

TNT currently has a stable Swift-facing `TNTGhosttyBridge` API and a temporary bridge backend. Ghostty 1.3.1 provides a `lib-vt` build target and public C headers for some VT-related functions, but the public C API does not expose every primitive TNT needs for terminal create, VT stream processing, resize, render-state access, and frame snapshot extraction. TNT therefore needs a local, pinned Ghostty source dependency so a TNT-owned shim can be built around Ghostty's terminal core without making Swift depend on Ghostty internals.

This design is only the vendoring and build-foundation step. It does not replace the bridge backend, add UI, add plugin behavior, or add Agent behavior.

## Goals / Non-Goals

**Goals:**

- Add a pinned Ghostty source snapshot under a clearly owned vendor path.
- Document the exact source version, source URL or commit, checksum if available, and update procedure.
- Add scripts or package hooks that can build Ghostty terminal-core artifacts for TNT locally.
- Keep all Ghostty source and shim work behind `TNTGhosttyBridge`.
- Preserve the Swift/AppKit -> `TNTGhosttyBridge` -> Ghostty core -> frame snapshot -> CoreText renderer architecture.

**Non-Goals:**

- Do not replace `TEMPORARY_MOCK_BACKEND` in this change.
- Do not implement the TNT-owned Ghostty shim in this change beyond scaffolding/build preparation.
- Do not add terminal plugins, Agent UI, visual config UI, ACP changes, PermissionGate changes, or product UI changes.
- Do not make Swift import Ghostty headers, Zig modules, `libghostty`, or `libghostty-vt` internals directly.
- Do not fork Ghostty as a product or copy Ghostty UI/application behavior into TNT.

## Decisions

1. Vendor a pinned Ghostty source snapshot instead of relying on the installed Ghostty.app.

   Ghostty.app does not provide a stable development library layout for TNT. A vendored source snapshot gives TNT a reproducible source boundary, lets the bridge build a private shim, and makes dependency updates explicit in version metadata. The alternative was to depend on Homebrew/Cask artifacts, which do not expose the source/API shape TNT needs.

2. Keep the vendor under a dedicated path and document provenance.

   The preferred layout is `vendor/ghostty/` plus a small metadata file such as `vendor/ghostty/TNT_VENDOR.md` or `vendor/ghostty.version`. The metadata must record the upstream version or commit, source URL, date vendored, local build requirements, and update steps. This avoids hidden dependency drift.

3. Build Ghostty artifacts through scripts before wiring runtime behavior.

   A script such as `scripts/build-ghostty-vt.sh` should build the pinned Ghostty `lib-vt` artifact and produce a predictable local install prefix. TNT's `Package.swift` can then link through `TNT_GHOSTTY_VT_PREFIX` or equivalent. This keeps the build dependency explicit and avoids automatic network/toolchain work during normal Swift builds.

4. Defer the full terminal/frame shim to a later change.

   The current Ghostty 1.3.1 public C API exposes useful VT-related APIs such as key encoding and paste safety, but not the full terminal/frame API TNT needs. A later change should add a TNT-owned Zig/C shim that wraps Ghostty `Terminal`, VT stream processing, resize, render-state access, and frame snapshot extraction behind the existing `TNTGhosttyBridge.h` ABI.

5. Preserve TNT ownership boundaries.

   TNT owns UI, PTY/session management, ACP client, PermissionGate, config, plugins, Agent entry, and visual configuration. Ghostty source is used for terminal emulation primitives only. All access must stay behind `TNTGhosttyBridge` and all bridge calls must remain serialized by `TerminalSession.queue`.

## Risks / Trade-offs

- **[Risk] Vendored source drifts from upstream security or correctness fixes** -> Keep version metadata and update steps explicit, and review upstream changes before updating the pin.
- **[Risk] Ghostty's internal Zig API changes** -> Keep the TNT shim private behind `TNTGhosttyBridge` so only shim code changes when Ghostty internals change.
- **[Risk] Repository size grows** -> Vendor only the required source snapshot and document the trade-off; avoid generated build outputs in source control unless explicitly required.
- **[Risk] Build toolchain remains fragile on newer macOS/Xcode** -> Keep scripts isolated, allow explicit Zig/Xcode paths, and fail with actionable diagnostics rather than silently falling back to mock behavior.
- **[Risk] UI/plugin/Agent goals leak into the vendoring change** -> Keep this change limited to dependency provenance and build foundation; implement product surfaces in separate OpenSpec changes.

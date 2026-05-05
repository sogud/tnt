## 1. Vendor Source And Provenance

- [ ] 1.1 Create a dedicated vendored Ghostty source location such as `vendor/ghostty/` without committing generated build outputs.
- [ ] 1.2 Copy or fetch the pinned Ghostty source snapshot into the vendored location.
- [ ] 1.3 Add vendor metadata documenting upstream version or commit, source URL, vendoring date, required Zig/Xcode toolchain, and update procedure.
- [ ] 1.4 Ensure `.gitignore` excludes generated Ghostty build/cache/install outputs while preserving source and metadata files required for reproducible local builds.

## 2. Build Script And Local Artifact Layout

- [ ] 2.1 Add a script such as `scripts/build-ghostty-vt.sh` that builds Ghostty's `lib-vt` target from the vendored source.
- [ ] 2.2 Make the script accept explicit Zig, SDK, and install-prefix overrides for local toolchain compatibility.
- [ ] 2.3 Make the script emit a predictable install prefix containing `include/` and `lib/` for `TNTGhosttyBridge` linking.
- [ ] 2.4 Make failures actionable when Zig, Xcode SDK, or Ghostty dependency fetching is unavailable.

## 3. Bridge Build Wiring

- [ ] 3.1 Update `Package.swift` or bridge build documentation so `TNT_GHOSTTY_VT_PREFIX` points to the local Ghostty install prefix.
- [ ] 3.2 Keep temporary backend usage explicit and documented when real Ghostty artifacts are not available.
- [ ] 3.3 Ensure Swift targets still depend only on `TNTGhosttyBridge` and never directly on Ghostty headers or modules.
- [ ] 3.4 Document that full terminal/frame replacement belongs to a later TNT-owned shim change.

## 4. Verification

- [ ] 4.1 Validate OpenSpec with `openspec validate --all --strict`.
- [ ] 4.2 Scan Swift sources to confirm there are no direct `libghostty` or `libghostty-vt` references outside the bridge guard tests.
- [ ] 4.3 Confirm the vendored source and build scripts do not add UI, PTY/session, ACP, Agent, plugin, PermissionGate, or config runtime behavior.

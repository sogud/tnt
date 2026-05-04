## 1. Root Repository Files

- [x] 1.1 Create `AGENTS.md` with the project rules for terminal-first UI, single AI Mode, ACP agent hosting, PermissionGate enforcement, Ghostty bridge isolation, and non-blocking rendering.
- [x] 1.2 Create `README.md` describing TNT as Thinking Native Terminal, a minimal native macOS terminal and ACP client, including MVP scope and non-goals.
- [x] 1.3 Create a placeholder `Package.swift` that names the Swift package and reserves the intended module targets without implementing runtime behavior.
- [x] 1.4 Create placeholder shell files at `shell/tnt.zsh` and `shell/install.sh` without implementing shell integration behavior.

## 2. Source Module Skeleton

- [x] 2.1 Create `Sources/TNTApp` as the AppKit app ownership directory.
- [x] 2.2 Create `Sources/TNTCore` as the terminal core orchestration ownership directory.
- [x] 2.3 Create `Sources/TNTGhosttyBridge` as the C bridge ownership directory for future `libghostty` access, including VT emulation/state powered by `libghostty-vt`.
- [x] 2.4 Create `Sources/TNTRenderer` as the CoreGraphics/CoreText renderer ownership directory.
- [x] 2.5 Create `Sources/TNTACP` as the ACP client ownership directory.
- [x] 2.6 Create `Sources/TNTConfig` as the `config.ghostty` and `tnt.toml` configuration ownership directory.
- [x] 2.7 Create `Sources/TNTSafety` as the PermissionGate and safety policy ownership directory.
- [x] 2.8 Create `Sources/TNTCLI` as the CLI ownership directory.

## 3. Test Skeleton

- [x] 3.1 Create `Tests/TNTGhosttyBridgeTests` for future bridge tests.
- [x] 3.2 Create `Tests/TNTCoreTests` for future terminal core tests.
- [x] 3.3 Create `Tests/TNTRendererTests` for future renderer tests.
- [x] 3.4 Create `Tests/TNTACPTests` for future ACP tests.
- [x] 3.5 Create `Tests/TNTConfigTests` for future configuration tests.
- [x] 3.6 Create `Tests/TNTSafetyTests` for future PermissionGate and safety tests.

## 4. Verification

- [x] 4.1 Verify `AGENTS.md` includes every required project rule from the bootstrap proposal.
- [x] 4.2 Verify the skeleton does not implement terminal logic, `libghostty` integration, PTY, renderer, ACP, AI, or a fake terminal UI.
- [x] 4.3 Run OpenSpec validation/status for `bootstrap-repository` and confirm the proposal, design, specs, and task checklist are apply-ready.

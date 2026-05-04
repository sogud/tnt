## Context

TNT is a new macOS-native product. The repository must start with clear module boundaries and safety/product constraints, without accidentally drifting into implementation before the spec surface is agreed on.

This bootstrap repo is the contract-first foundation: it defines ownership boundaries (App, Core, Renderer, ACP, Config, Safety/PermissionGate, Ghostty bridge) and documents the key constraints:

- Terminal is the primary UI.
- Only one visible AI Mode surface exists (opened via keybinding).
- TNT hosts external ACP agents (it is not the agent brain in MVP).
- All agent command execution and filesystem mutations must go through PermissionGate.
- Swift must never call `libghostty` or `libghostty-vt` directly; all Ghostty access must go through the `TNTGhosttyBridge` C wrapper boundary.
- Terminal rendering must never wait for AI/ACP/context/safety work.

## Goals / Non-Goals

**Goals:**
- Provide a repository skeleton with the intended module boundaries and placeholders.
- Provide OpenSpec capability specs that define the product contract before implementation.
- Ensure the bootstrap contains no runnable terminal, PTY, renderer, ACP transport, AI loop, shell integration, or fake terminal UI implementation.

**Non-Goals:**
- Implement terminal emulation, `libghostty-vt` wiring, PTY creation/I/O, rendering, ACP protocol/transport, AI behavior, context collection, or PermissionGate runtime logic.
- Create a usable terminal UI (including any “fake terminal” UI surface).
- Add extra user-facing configuration files beyond `config.ghostty` and `tnt.toml`.

## Decisions

- **SwiftPM as a boundary map (placeholder only).**
  - Decision: Keep a `Package.swift` placeholder that reserves target names and dependency directions without requiring the package to build or run.
  - Alternative: Omit SwiftPM entirely. Rejected because target names and boundaries are useful as a stable map for future work.

- **Directories-only module layout (no runtime code).**
  - Decision: Create the `Sources/*` and `Tests/*` directories listed in the bootstrap request, but do not add functional code.
  - Alternative: Add placeholder types to satisfy compilation. Rejected because compilation readiness is not required for this skeleton and risks accidental implementation creep.

- **OpenSpec as the single contract surface for MVP constraints.**
  - Decision: Put product boundary, UI constraints, agent-host/ACP, config ownership, and PermissionGate/safety requirements into OpenSpec capability specs under `openspec/specs/`.
  - Alternative: Put all constraints only in README/AGENTS. Rejected because requirements need testable scenarios and traceable capabilities.

## Risks / Trade-offs

- **[Risk] Skeleton drifts into implementation** → Mitigation: keep sources empty/placeholder-only and codify constraints in `AGENTS.md` + OpenSpec scenarios.
- **[Risk] Confusion between terminal core vs renderer vs PTY ownership** → Mitigation: enforce boundaries in specs (non-blocking rendering, PTY ownership separation, PermissionGate routing).
- **[Risk] Early coupling to a specific agent or AI workflow** → Mitigation: specify ACP + `tnt.toml` agent configuration; keep “AI complexity internal” and avoid multiple visible modes.

## Context

TNT starts as an empty repository for a new native macOS app. The product direction is constrained: the terminal is the primary UI, AI is exposed as one minimal Cmd+K mode, and external coding agents are reached through ACP. TNT is an Agent Host, not an Agent brain.

The first change establishes the repository and OpenSpec contracts only. It creates placeholders for the Swift/AppKit app, terminal core boundary, C bridge, renderer, ACP client, configuration, safety, and CLI modules. It must not implement terminal emulation, PTY execution, rendering, ACP transport, AI, or a fake terminal UI.

## Goals / Non-Goals

**Goals:**

- Create a minimal repository skeleton that future implementation can fill in without changing the intended module boundaries.
- Keep Swift/AppKit as the macOS application stack.
- Reserve `TNTGhosttyBridge` as the only access point to `libghostty`; VT emulation and terminal state remain powered by `libghostty-vt` inside the Ghostty core.
- Reserve macOS PTY APIs as the shell execution path.
- Reserve CoreGraphics/CoreText as the MVP renderer path.
- Reserve ACP as the only MVP integration path for external coding agents.
- Define the two-file configuration model: `config.ghostty` for terminal appearance/behavior and `tnt.toml` for product, keybinding, AI, ACP, and safety policy.
- Make PermissionGate the required path for agent command execution and file edits.

**Non-Goals:**

- Do not fork Ghostty or WezTerm.
- Do not build TNT as Electron, xterm.js, or a WebView terminal.
- Do not implement a full coding agent loop in TNT for MVP.
- Do not expose Command, Explain, Fix, or Agent as top-level visible UI modes.
- Do not implement Metal rendering in MVP.
- Do not implement terminal, PTY, renderer, ACP, AI, or shell behavior in this change.
- Do not create a fake terminal UI for placeholder purposes.

## Decisions

1. Use Swift Package layout as the repository skeleton.

   The skeleton uses `Package.swift`, `Sources/*`, and `Tests/*` so module boundaries are visible from the first commit. The placeholder package must not claim working runtime behavior until implementations are added.

   Alternative considered: an Xcode-only project skeleton. That would hide module boundaries inside project metadata too early and make OpenSpec-driven implementation harder to review.

2. Keep the app boundary in `Sources/TNTApp`.

   AppKit application code belongs in `TNTApp`. Terminal logic, ACP, safety, and config parsing remain in separate modules so future UI work cannot accidentally own core behavior.

   Alternative considered: a single app target for the MVP. That would be faster to start but would blur the safety, rendering, and bridge boundaries that are central to the product definition.

3. Route all `libghostty` access through `Sources/TNTGhosttyBridge`; do not bind Swift directly to `libghostty-vt` internals.

   Swift code must never import or call `libghostty` or `libghostty-vt` APIs directly. Swift may only call `TNTGhosttyBridge`. The C wrapper creates a narrow ABI boundary and keeps libghostty integration replaceable and testable.

   Alternative considered: direct Swift interop with libghostty headers. That would violate the hard constraint and spread terminal-core coupling into Swift modules.

4. Separate terminal execution, terminal state, and drawing.

   `TNTCore` owns terminal-core orchestration, `TNTGhosttyBridge` owns C bridging, PTY behavior is specified separately, and `TNTRenderer` owns CoreGraphics/CoreText drawing. This keeps rendering independent from AI and ACP work.

   Alternative considered: combine PTY, VT, and renderer in one terminal module. That would make it harder to enforce the "AI and ACP work never block terminal rendering" rule.

5. Use two configuration files with strict ownership.

   `~/.config/tnt/config.ghostty` is reserved for terminal appearance, font, colors, cursor, scrollback, and terminal behavior. `~/.config/tnt/tnt.toml` is reserved for UI, keybindings, AI, ACP agents, and safety policy.

   Alternative considered: a single TOML file for everything. That would be simpler but would mix terminal appearance semantics with TNT product policy.

6. Keep TNT as an ACP Agent Host.

   `TNTACP` handles external ACP agent transport and lifecycle. `TNTCore` and `TNTApp` consume this through host-facing abstractions. TNT must not grow a hidden full agent loop in MVP.

   Alternative considered: implement built-in coding-agent behaviors first and adapt ACP later. That would contradict the MVP boundary and make safety harder to reason about.

7. Put all privileged agent effects behind `TNTSafety`.

   Agent-requested command execution and file edits must pass through PermissionGate before reaching local execution or filesystem mutation. Read-only tools can be allowed without confirmation only when policy permits.

   Alternative considered: let each ACP agent adapter decide when confirmation is needed. That would duplicate policy and make enforcement inconsistent.

## Risks / Trade-offs

- Bridge ABI drift -> Keep `TNTGhosttyBridge` narrow and add bridge tests before any real libghostty integration.
- Placeholder package may look runnable before it is -> Keep README and placeholder files explicit that no terminal behavior is implemented yet.
- Configuration ownership can blur over time -> Add config specs now and require future changes to place settings in the correct file.
- AI work can accidentally touch rendering paths -> Keep ACP, context collection, and safety modules separate from `TNTRenderer` and specify non-blocking behavior.
- ACP command/file-edit requests can bypass policy if adapters are careless -> Require PermissionGate as the only allowed path in both agent-host and safety specs.

## Migration Plan

This is a new repository bootstrap with no existing runtime behavior to migrate. Rollback is deleting the `bootstrap-repository` change artifacts before implementation or reverting the resulting skeleton commit after apply.

## Open Questions

- Which exact `libghostty` version, C API surface, and build/linking strategy will TNT use, including the `libghostty-vt` terminal emulation/state layer?
- Which ACP protocol version and schema package will be pinned for the first client implementation?
- Will the first SwiftPM package later generate an Xcode project, or will TNT keep SwiftPM as the primary build surface?
- What minimal app launch target and macOS deployment version should be selected for the first runnable AppKit app?

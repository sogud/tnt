## Context

Today TNT is a bootstrap app with a terminal-first window and a Cmd+K placeholder overlay (`AIPlaceholderOverlay`). The repository also contains placeholder ownership modules (`TNTACP`, `TNTConfig`, `TNTSafety`, `TNTCLI`) that intentionally do not implement ACP, TOML parsing, safety policy, or CLI behavior yet.

This change introduces the first real “AI Mode” by turning TNT into a minimal ACP Agent Host:
- One user-facing AI surface (Cmd+K) that accepts natural language and renders agent output.
- External agents only, via ACP over `stdio`.
- Any agent-requested command execution or file mutation is mediated by PermissionGate.
- Terminal rendering remains responsive and must not wait on ACP, context collection, or permission prompts.

## Goals / Non-Goals

**Goals:**
- Implement a minimal AppKit AI overlay (Cmd+K open/close; Esc dismiss; Enter submit).
- Implement a minimal ACP stdio client with background IO and event streaming.
- Implement agent configuration loading from `~/.config/tnt/tnt.toml` and selection of an active agent.
- Implement ContextCollector producing a bounded `TerminalContextSnapshot` and running SecretRedactor before any outbound context.
- Implement PermissionGate + RiskClassifier enforcement for agent-requested command/file operations.
- Implement `tnt doctor` to validate config and agent availability.

**Non-Goals:**
- No built-in “agent brain”, no custom tool loop, no multi-mode UI (Command/Explain/Fix/Agent).
- No voice input, tabs/splits, plugins, cloud sync, settings UI, browser preview, or dashboard.
- No attempt to implement every ACP feature; only the subset required to start an agent, send a prompt, and render events.

## Decisions

- **Keep ownership boundaries aligned with existing modules**
  - Implement ACP transport/protocol glue in `Sources/TNTACP` (replace placeholder).
  - Implement TOML config models + loader in `Sources/TNTConfig` (replace placeholder).
  - Implement safety primitives in `Sources/TNTSafety` (SecretRedactor, RiskClassifier, PermissionGate policy).
  - Implement `tnt doctor` in `Sources/TNTCLI`.
  - Keep AppKit UI wiring in `Sources/TNTApp` and keep renderer/terminal core independent.

- **ACP transport framing: support LSP-style and NDJSON**
  - Implement a `MessageFramer` that can parse:
    - LSP-style `Content-Length:` framed JSON-RPC messages, and
    - newline-delimited JSON as a fallback when no headers are observed.
  - Rationale: ACP is JSON-RPC; different agent implementations may choose different stdio framing.
  - Alternative: assume one framing; rejected as brittle for “gemini --acp” vs “opencode acp”.

- **Event model: normalize ACP notifications into a small `AgentEvent` stream**
  - `ACPClient` maps inbound ACP messages/notifications into a compact `AgentEvent` enum (message/plan/tool request/command request/file edit request/diff/done/error).
  - UI only depends on `AgentEvent`, not raw ACP.
  - Alternative: let UI parse ACP directly; rejected to keep protocol complexity out of UI.

- **PermissionGate as an async approval boundary**
  - `PermissionGate` exposes `func approve(_ request: PermissionRequest) async -> PermissionDecision`.
  - Default behavior: require confirmation for `terminal.run` and any file mutation; allow only explicitly-configured read-only calls without confirmation.
  - `RiskClassifier` is applied before prompting; if `confirm_high_risk` is enabled, high-risk requests require explicit “strong confirm” UI affordance.
  - Alternative: auto-approve low-risk commands; rejected for MVP safety defaults.

- **Context collection: bounded snapshot + redaction**
  - `ContextCollector` produces `TerminalContextSnapshot` with fields from the prompt, defaulting to 200 output lines and never copying full scrollback by default.
  - Apply `SecretRedactor` before sending snapshot content to the agent.
  - Explicitly exclude full environment variables and never read `.env` files.

- **Config parsing: introduce a TOML library rather than hand-rolled parsing**
  - Use a small TOML decoder to map `[ai]`, `[[agents]]`, and `[safety]` into strongly-typed models with validation.
  - Rationale: correctness + error reporting + less bespoke parsing.
  - Alternative: minimal custom parser; rejected due to edge cases and poor diagnostics.

## Risks / Trade-offs

- **[Risk] ACP framing mismatch** → Mitigation: dual-framing support + debug logging of raw IO in `tnt doctor` / diagnostics view.
- **[Risk] UI stalls due to IO or parsing** → Mitigation: run all ACP IO and parsing on background queues/tasks; UI only consumes `AsyncStream<AgentEvent>`.
- **[Risk] Secret leakage in context** → Mitigation: deny-by-default redaction rules, limit context size, and add tests for redaction coverage.
- **[Risk] Permission fatigue** → Mitigation: allow policy-driven read-only auto-allow, but keep command/file edits confirmed by default for MVP.
- **[Risk] Dependency weight** → Mitigation: prefer a minimal TOML library; keep dependencies scoped to parsing only.

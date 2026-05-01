## Why

TNT currently only reserves Cmd+K for a placeholder overlay and does not yet provide a real external-agent workflow. This change makes TNT a minimal ACP Agent Host with a single AI Mode surface, while keeping the terminal as the primary UI and enforcing PermissionGate for any agent-requested local effects.

## What Changes

- Replace the Cmd+K placeholder overlay with a minimal native AI overlay that accepts a natural-language prompt and renders agent output.
- Load ACP agents from `~/.config/tnt/tnt.toml` and allow selecting an active agent (with a compact selector in AI Mode).
- Implement a minimal ACP stdio client (process transport + JSON-RPC message IO) sufficient to talk to configured agents.
- Add a ContextCollector that builds a `TerminalContextSnapshot` and redacts secrets before sending context to external agents.
- Route agent-requested command execution and file edits through PermissionGate; default to confirmation for commands and edits, with high-risk escalation when enabled.
- Add `tnt doctor` to validate configuration and agent availability (e.g., commands on PATH).

## Capabilities

### New Capabilities
- `ai-mode`: Defines the single visible AI Mode (Cmd+K overlay), submission/dismissal behavior, minimal agent selection UI, and native rendering of agent events.

### Modified Capabilities
- `minimal-ui`: Cmd+K requirement moves from placeholder to a real minimal AI overlay; overlay behavior (Esc/Enter) and “single visible AI Mode” becomes normative, not aspirational.
- `agent-host`: Tighten requirements around hosting external ACP agents via AI Mode, session lifecycle, and non-blocking behavior; clarify that all agent effects must use PermissionGate.
- `acp-client`: Replace “no ACP implementation in bootstrap” with requirements for a minimal ACP stdio client + process transport, including cancellation and background IO.
- `config`: Replace “no parsing/validation in bootstrap” with requirements for loading `tnt.toml` (ai settings + `[[agents]]`) and reporting validation errors to the user.
- `context-collector`: Specify `TerminalContextSnapshot` fields, default context size (200 lines), and mandatory secret redaction rules.
- `permission-gate`: Extend requirements to cover agent tool/command/file-edit requests, default confirmations, and high-risk confirmation when configured.
- `safety`: Add requirements for `SecretRedactor` and `RiskClassifier` used before outbound context and before executing any agent-requested effects.
- `cli`: Add `tnt doctor` requirements for config diagnostics and agent availability reporting.

## Impact

- New or expanded modules under `Sources/` for AI overlay UI, ACP client/transport, agent registry/session store, context collection, and safety/policy enforcement.
- Adds a dependency on a TOML parsing approach for `tnt.toml` (implementation detail to be decided in design).
- Introduces background concurrency for ACP IO and event streaming; must not block terminal rendering.

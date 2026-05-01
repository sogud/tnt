## 1. Config + Agent Registry

- [x] 1.1 Implement `TNTConfig` models for `[ai]`, `[[agents]]`, and `[safety]` with defaults (`ai.context_lines = 200`)
- [x] 1.2 Add TOML parsing dependency and implement `TNTConfigLoader` for `~/.config/tnt/tnt.toml` with validation errors
- [x] 1.3 Implement `AgentRegistry` to enumerate configured agents and detect command availability on `PATH`
- [x] 1.4 Surface config/agent diagnostics needed by UI and `tnt doctor`

## 2. AI Overlay UI (AppKit)

- [x] 2.1 Replace `AIPlaceholderOverlay` with `AIOverlay` containing prompt input, submit handling, and an events view
- [x] 2.2 Wire Cmd+K to toggle AI overlay open/close and ensure Esc dismisses and restores terminal focus
- [x] 2.3 Implement compact agent selector UI bound to `AgentRegistry` and `ai.default_agent`
- [x] 2.4 Implement native rendering for streamed `AgentEvent` messages (markdown/plaintext), keeping terminal rendering responsive

## 3. ACP Transport + Client

- [x] 3.1 Implement `ACPProcessTransport` (launch `Process`, background stdout/stderr reading, stdin writing, kill support)
- [x] 3.2 Implement JSON-RPC message framing (Content-Length and newline-delimited fallback) and parsing on background execution contexts
- [x] 3.3 Implement minimal `ACPClient` flow: initialize, start/create session if required, send prompt, receive notifications/events
- [x] 3.4 Implement cancel support for in-flight prompts and session termination

## 4. Agent Host Session + Event Normalization

- [x] 4.1 Implement `AgentBackend` abstraction and `ACPAgentBackend` with `AsyncStream<AgentEvent>`
- [x] 4.2 Implement `AgentSessionStore` for session lifecycle and mapping prompts to a session until cancel/end
- [x] 4.3 Map ACP notifications/responses into normalized `AgentEvent` cases used by UI (message/plan/tool request/command request/file edit request/done/error)

## 5. Context Collector + Redaction

- [x] 5.1 Implement `TerminalContextSnapshot` and `ContextCollector` to gather `cwd`, `gitBranch`, selection, last command/exit, and output tail
- [x] 5.2 Implement bounded output tail collection respecting `ai.context_lines` and defaulting to 200 lines
- [x] 5.3 Implement `SecretRedactor` and integrate it so outbound context is always redacted before sending to agents
- [x] 5.4 Add explicit guardrails to avoid sending full environment variables and avoid reading `.env` files for context

## 6. PermissionGate + Risk Classification

- [x] 6.1 Implement `RiskClassifier` with high-risk pattern matching (e.g., `rm -rf`, `curl | sh`, `git reset --hard`)
- [x] 6.2 Implement `PermissionGate` policy evaluation from `[safety]` config with safe defaults when missing/invalid
- [x] 6.3 Implement UI approval prompts for agent-requested command execution and file edits (deny-by-default)
- [x] 6.4 Ensure approved commands execute via the TNT-owned execution path (not by agent writing to PTY) and capture output for potential agent reply

## 7. CLI: `tnt doctor`

- [x] 7.1 Implement `tnt doctor` command entrypoint in `TNTCLI`
- [x] 7.2 Add checks for `tnt.toml` parse/validation errors and report actionable diagnostics
- [x] 7.3 Add agent availability reporting (per-agent command missing/present) and exit status semantics

## 8. Tests + Verification

- [x] 8.1 Add `TNTSafetyTests` covering `SecretRedactor` and `RiskClassifier` (including representative redaction and high-risk patterns)
- [x] 8.2 Add `TNTConfigTests` covering TOML parsing, defaults, and validation errors
- [x] 8.3 Add `TNTACP` tests for message framing/parsing (Content-Length and newline-delimited)
- [ ] 8.4 Manual smoke test: open AI overlay, submit prompt to a stdio ACP agent, verify streaming output and PermissionGate prompts

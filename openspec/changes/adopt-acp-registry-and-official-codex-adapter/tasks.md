## 1. Registry Metadata Layer

- [x] 1.1 Add registry metadata models for agent ID, name, version, repository, distribution, platform binary targets, and optional `npx` fallback metadata.
- [x] 1.2 Implement a registry metadata reader/fetcher that can load the latest registry index and individual agent metadata without blocking terminal rendering.
- [x] 1.3 Implement macOS platform target detection for Apple Silicon and Intel builds.
- [x] 1.4 Implement distribution selection that prefers a matching platform binary and reports unavailable agents when no supported target exists.
- [x] 1.5 Add registry diagnostics for fetch failures, parse failures, missing platform distributions, and unsupported distribution types.

## 2. Adapter Installation And Update

- [x] 2.1 Define app-managed install paths under Application Support for registry-backed adapters without adding a new user-facing config file.
- [x] 2.2 Implement adapter download and extraction for registry binary distributions.
- [x] 2.3 Validate installed adapter executability before marking installation successful.
- [x] 2.4 Preserve any previously working adapter when a new install or update fails.
- [x] 2.5 Record internal install metadata needed for update checks and diagnostics while keeping `tnt.toml` as runtime truth.

## 3. Config And Settings Integration

- [x] 3.1 Add Settings agent setup actions for installing or updating Codex from ACP registry metadata.
- [x] 3.2 Write successful registry-backed installs as normal `[[agents]]` entries in `~/.config/tnt/tnt.toml`.
- [x] 3.3 Preserve existing manual agent commands unless the user explicitly chooses to replace or update them.
- [x] 3.4 Show registry install, update, and command-resolution diagnostics in Settings.
- [x] 3.5 Keep `config.ghostty` untouched by registry-backed agent setup.

## 4. Runtime ACP Integration

- [x] 4.1 Extend agent command resolution to locate registry-installed adapter executables while retaining manual commands, bundled resources, project-local paths, and `PATH` lookup.
- [x] 4.2 Ensure Codex launches through the configured `codex-acp` adapter as an external stdio ACP process.
- [x] 4.3 Ensure TNT does not call Codex CLI internals or parse Codex CLI terminal output directly.
- [x] 4.4 Ensure already installed registry-backed agents can launch while offline without fetching registry metadata.
- [x] 4.5 Surface startup, initialize, session, and command-resolution failures as productized AI Mode statuses instead of silent failures.

## 5. PermissionGate And Safety

- [x] 5.1 Verify registry-installed agents use the same PermissionGate path as manually configured agents for command execution.
- [x] 5.2 Verify registry-installed agents use the same PermissionGate path as manually configured agents for file creation, modification, and deletion.
- [x] 5.3 Add guardrails so adapter installation source cannot mark agent-requested effects as trusted or auto-approved.

## 6. Documentation And Validation

- [x] 6.1 Update README/AGENTS/docs to describe Codex as an external registry-backed ACP adapter, not TNT-owned agent logic.
- [x] 6.2 Add unit coverage for registry metadata parsing, platform selection, unavailable-platform diagnostics, and config writing.
- [x] 6.3 Add unit coverage for install failure preserving an existing working command.
- [x] 6.4 Add manual QA notes for installing Codex, launching AI Mode offline after install, and preserving manual agent overrides.
- [ ] 6.5 Run `openspec validate adopt-acp-registry-and-official-codex-adapter --strict`.

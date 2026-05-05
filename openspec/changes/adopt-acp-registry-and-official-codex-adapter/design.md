## Context

TNT already has a native Swift/AppKit terminal surface, a lightweight Swift ACP client, an `ACPAgentBackend`, and an `AgentRegistry` that resolves configured `[[agents]]` commands from `tnt.toml`, local project paths, bundled resources, and `PATH`. The current Codex path is brittle because TNT vendors/searches a `codex-acp` executable directly and Settings defaults to `command = "codex-acp"` without a first-class install/update source.

ACP now has a registry for authenticated ACP agents and an official Codex adapter entry. TNT should use that ecosystem boundary instead of owning per-agent adapter behavior. The registry should improve installation and diagnostics while preserving the existing product boundaries: TNT is the terminal and ACP host; external agents remain external processes; PermissionGate remains the approval boundary; runtime config remains `tnt.toml`.

## Goals / Non-Goals

**Goals:**

- Discover supported ACP agents from registry metadata, including Codex CLI.
- Resolve the current macOS platform target and install or locate the matching adapter binary.
- Make Settings able to install/update registry-backed agents and write normal `[[agents]]` entries to `tnt.toml`.
- Keep app launch and AI Mode usable offline when an agent is already installed.
- Preserve existing manual agent configuration for users who want custom commands.
- Surface useful diagnostics when registry fetch, download, install, command resolution, or ACP startup fails.

**Non-Goals:**

- Do not implement Codex, Claude, Gemini, or any other coding agent inside TNT.
- Do not replace TNT's Swift ACP client with TypeScript, Rust, Kotlin, Java, or Python SDK code in this change.
- Do not add a new user-facing config file beyond `tnt.toml` and `config.ghostty`.
- Do not change terminal rendering, PTY/session management, Ghostty integration, AI Mode layout, or multiplexing behavior.
- Do not bypass PermissionGate for registry-installed agents.

## Decisions

### Registry is install-time/discovery input, not runtime truth

TNT SHALL treat the ACP registry as the source for discovering agent IDs, versions, names, distribution metadata, and platform targets. After installation, TNT SHALL continue to launch agents from `tnt.toml` `[[agents]]` entries.

Rationale: app startup should not require network access, and `tnt.toml` remains the user's explicit runtime config.

Alternatives considered:

- **Use registry dynamically on every AI Mode start**: rejected because it makes AI Mode network-dependent and harder to debug.
- **Keep only manual command configuration**: rejected because it keeps Codex setup brittle and does not leverage ACP's distribution metadata.

### Add a registry-backed installer/resolver around existing AgentRegistry

Introduce a small registry domain around the existing config layer rather than replacing `AgentRegistry`:

```text
Settings / Agent setup
        │
        ▼
ACPRegistryClient ── fetch registry JSON / agent JSON
        │
        ▼
ACPAgentInstaller ── resolve platform, download/extract/install adapter
        │
        ▼
TNTConfigWriter ── write normal [[agents]] entry to tnt.toml
        │
        ▼
Existing AgentRegistry ── resolve command path at runtime
        │
        ▼
ACPAgentBackend ── stdio ACP process
```

Rationale: this isolates install/update concerns from runtime ACP request handling and keeps existing manual agent entries working.

Alternatives considered:

- **Teach `ACPClient` to fetch registry data**: rejected because protocol transport should not own installation or configuration.
- **Teach `TerminalSurfaceView` to install agents**: rejected because UI surface should not own network/download/package logic.

### Prefer official Codex ACP adapter metadata but allow explicit user override

Codex should be installed through registry metadata when available. If a user explicitly configures `command` and `args`, TNT should continue to respect that manual entry.

Rationale: TNT should reduce default setup friction without taking away escape hatches for local development, pinned builds, or custom wrappers.

Alternatives considered:

- **Bundle one fixed Codex adapter forever**: rejected because it creates update drift and puts adapter maintenance on TNT.
- **Require `npx` for Codex**: rejected as the only path because macOS users may not have Node/npm configured in GUI app environments.

### Store downloaded adapters as app-managed data, not user-facing config

Downloaded registry-backed adapters should live under an app-managed support/cache directory, for example `~/Library/Application Support/TNT/Agents/<agent-id>/<version>/<platform>/`. TNT may store internal install metadata there, but this MUST NOT be documented as a user-facing configuration file.

Rationale: users should edit `tnt.toml`, not binary install manifests. App-managed install state is operational data, not product configuration.

Alternatives considered:

- **Write adapters into the app bundle**: rejected because app bundles may be read-only, signed, or replaced during upgrades.
- **Write adapters into `~/.config/tnt/`**: rejected because it blurs config ownership and makes the config directory contain executable payloads.

### Keep PermissionGate independent from adapter source

Whether an ACP agent is manually configured, bundled, or registry-installed, all agent-requested commands and file edits MUST pass through PermissionGate.

Rationale: installation source is not a safety boundary. A registry-installed agent is still an external agent process.

Alternatives considered:

- **Trust registry-installed agents more than manual agents**: rejected because agent identity does not eliminate local effect risk.

## Risks / Trade-offs

- Registry metadata or distribution URLs change → Keep manual `command` overrides and show install/update diagnostics instead of breaking existing `tnt.toml` entries.
- Downloaded adapter binary trust is unclear → Display source metadata, require explicit install/update action, and prefer registry-provided checksums/signatures if available.
- GUI app environment lacks `PATH`, Node, or shell init files → Prefer platform binary distributions over `npx` when available; keep `npx` as fallback only.
- Internal install metadata becomes another hidden source of truth → Treat `tnt.toml` as runtime truth and use install metadata only to locate/update managed binaries.
- Registry fetch makes Settings feel slow → Run registry fetch asynchronously, cache last successful metadata for display, and never block terminal rendering.
- Adapter protocol versions drift from TNT's ACP client → Keep explicit startup/handshake diagnostics and add compatibility checks before writing a registry-installed agent as ready.

## Migration Plan

1. Keep existing manually configured `[[agents]]` entries working unchanged.
2. Add registry-backed Codex install/update as an optional Settings action.
3. When Codex is installed through registry metadata, write or update a normal `[[agents]]` entry with the resolved local command path and stdio transport.
4. Keep the existing vendored/local search path as a fallback during transition.
5. If registry install fails, keep the previous agent entry and show diagnostics; do not overwrite a working manual configuration.

Rollback is simple: remove or ignore the registry-installed agent entry and continue using an explicit manual `command` in `tnt.toml`.

## Open Questions

- Does the ACP registry guarantee checksums/signatures for binary distributions, or does TNT need a temporary trust prompt until that metadata exists?
- Should TNT auto-check for adapter updates in Settings only, or also expose a manual `Update` button per agent?
- Should the first MVP support only Codex installation, or expose all registry agents whose distribution metadata supports the current macOS platform?

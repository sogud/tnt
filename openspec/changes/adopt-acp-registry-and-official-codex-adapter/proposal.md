## Why

TNT currently relies on a locally vendored `codex-acp` binary and manual agent command configuration, which makes Codex setup brittle and pushes adapter-version decisions into TNT. ACP now has an official registry and a first-party `codex-acp` entry, so TNT can reduce maintenance by treating Codex and other agents as registry-discovered external ACP processes instead of TNT-owned integrations.

## What Changes

- Add ACP registry support for discovering supported agents and their platform-specific distribution metadata.
- Prefer official registry metadata for Codex adapter installation and update decisions instead of hard-coding a single vendored path as the only path.
- Keep `codex-acp` as an external stdio ACP agent process launched by TNT; TNT will not implement or fork Codex agent behavior.
- Extend Settings/agent setup to create or update `[[agents]]` entries from installed registry agents while preserving the existing `tnt.toml` ownership boundary.
- Preserve the existing PermissionGate requirement for all agent-requested commands, file edits, and high-risk actions.
- Do not change terminal rendering, PTY ownership, Ghostty integration, or AI Mode UI behavior in this change.

## Capabilities

### New Capabilities
- `acp-agent-registry`: ACP registry discovery, platform distribution resolution, local adapter installation/update tracking, and user-visible diagnostics for registry-backed agents.

### Modified Capabilities
- `acp-client`: ACP agent command resolution can use registry-installed adapter binaries, including the official Codex ACP adapter, while retaining stdio process transport.
- `agent-host`: TNT continues to host external ACP agents and treats registry-installed adapters as external agent processes, not internal agent implementations.
- `config`: Settings can create or update `tnt.toml` agent entries from registry-installed agents without introducing additional user-facing configuration files.
- `permission-gate`: Registry-installed agents remain subject to the same PermissionGate boundary as manually configured agents.

## Impact

- Affected modules: `Sources/TNTConfig`, `Sources/TNTACP`, `Sources/TNTApp` Settings agent setup, and packaging/install scripts for bundled or downloaded adapters.
- New data flow: fetch/read ACP registry metadata, select the current macOS platform target, install or locate the adapter binary, then write the resulting ACP agent entry to `tnt.toml`.
- Existing behavior preserved: TNT still launches ACP agents over stdio, terminal rendering remains independent, and `tnt.toml` remains the runtime source of configured agents.
- Dependencies: network access is only needed for registry fetch/install/update flows; normal app launch should continue to work with already installed agents.

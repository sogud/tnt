# cli Specification

## Purpose
TBD - created by archiving change bootstrap-repository. Update Purpose after archive.
## Requirements
### Requirement: CLI Placeholder
The bootstrap repository SHALL include `Sources/TNTCLI` as the ownership location for future command-line support.

#### Scenario: Repository skeleton is inspected
- **WHEN** the bootstrap skeleton is applied
- **THEN** the CLI source directory exists at `Sources/TNTCLI`
- **AND** no working CLI behavior is implemented by the bootstrap change

### Requirement: Shell Integration Placeholders
The bootstrap repository SHALL include `shell/tnt.zsh` and `shell/install.sh` as placeholders for future shell integration.

#### Scenario: Shell files are inspected
- **WHEN** the bootstrap skeleton is applied
- **THEN** `shell/tnt.zsh` exists as a placeholder
- **AND** `shell/install.sh` exists as a placeholder
- **AND** neither file implements shell integration behavior yet

### Requirement: CLI Does Not Bypass PermissionGate
Future CLI or shell integration MUST NOT provide an agent command execution or file-edit bypass around PermissionGate.

#### Scenario: CLI requests agent effect
- **WHEN** future CLI or shell integration requests command execution or file edits on behalf of an agent
- **THEN** the request is routed through PermissionGate
- **AND** the CLI does not execute the agent-requested effect directly

### Requirement: CLI Does Not Implement Terminal UI
The MVP CLI placeholder MUST NOT implement a fake terminal UI or WebView terminal surface.

#### Scenario: Bootstrap CLI files are inspected
- **WHEN** the initial skeleton is reviewed
- **THEN** no fake terminal UI is present
- **AND** no WebView, xterm.js, or Electron terminal surface is introduced


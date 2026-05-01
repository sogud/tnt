# product Specification

## Purpose
TBD - created by archiving change bootstrap-repository. Update Purpose after archive.
## Requirements
### Requirement: Product Identity
TNT SHALL be defined as Thinking Native Terminal, a minimal native macOS terminal and ACP client.

#### Scenario: Product definition is inspected
- **WHEN** a maintainer reads the project documentation
- **THEN** the documentation identifies TNT as a native macOS terminal and ACP client
- **AND** the documentation identifies the terminal as the primary UI

### Requirement: MVP Agent Boundary
TNT SHALL be an Agent Host for external ACP agents and MUST NOT implement its own full coding agent loop in MVP.

#### Scenario: MVP architecture is inspected
- **WHEN** a maintainer reviews the product and agent-host specs
- **THEN** TNT is described as hosting external ACP agents
- **AND** TNT is not described as implementing a built-in full coding agent brain

### Requirement: Product Non-Goals
TNT SHALL document that it is not a Ghostty fork, not a WezTerm fork, not a Warp clone, not an Electron app, not an xterm.js app, and not a WebView terminal.

#### Scenario: Non-goals are inspected
- **WHEN** a maintainer reads the project guidance
- **THEN** each product non-goal is listed explicitly
- **AND** the guidance prevents future work from treating those options as MVP implementation paths

### Requirement: Repository Skeleton
The initial repository SHALL include only documentation, placeholders, source directories, test directories, and OpenSpec artifacts needed to start implementation.

#### Scenario: Bootstrap output is inspected
- **WHEN** the bootstrap change is applied
- **THEN** the repository contains `AGENTS.md`, `README.md`, `Package.swift`, `shell/tnt.zsh`, and `shell/install.sh`
- **AND** the repository contains the specified `Sources/` and `Tests/` module directories
- **AND** the repository does not contain working terminal, PTY, renderer, ACP, AI, or fake terminal UI implementation


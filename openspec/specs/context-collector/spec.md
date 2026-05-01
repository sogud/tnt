# context-collector Specification

## Purpose
TBD - created by archiving change bootstrap-repository. Update Purpose after archive.
## Requirements
### Requirement: Terminal Context Source
AI Mode SHALL collect context from the terminal session and configured scrollback bounds.

#### Scenario: AI Mode opens
- **WHEN** the user opens AI Mode
- **THEN** TNT prepares terminal context for the selected ACP agent
- **AND** the amount of terminal context respects the configured `ai.context_lines`

### Requirement: Context Collection Is Bounded
Context collection SHALL be bounded so it does not scan unbounded terminal history for a single AI Mode request.

#### Scenario: Large scrollback exists
- **WHEN** the terminal has more scrollback than `ai.context_lines`
- **THEN** the context collector limits collected context to the configured bound
- **AND** it does not collect the full scrollback by default

### Requirement: Context Collection Does Not Mutate State
Context collection SHALL read terminal context without executing commands or editing files.

#### Scenario: Context is prepared
- **WHEN** TNT gathers context for an ACP agent
- **THEN** no local command is executed
- **AND** no file is edited as part of context collection

### Requirement: Context Collection Does Not Block Rendering
Context collection SHALL NOT block terminal rendering.

#### Scenario: Context collection is in progress
- **WHEN** TNT is collecting context for AI Mode
- **THEN** terminal rendering continues independently
- **AND** context collection work does not run on the renderer's critical path


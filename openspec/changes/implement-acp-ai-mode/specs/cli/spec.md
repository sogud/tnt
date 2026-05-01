## MODIFIED Requirements

### Requirement: CLI Placeholder
TNT SHALL provide a minimal CLI implementation that includes `tnt doctor` for diagnostics.

#### Scenario: `tnt doctor` is invoked
- **WHEN** the user runs `tnt doctor`
- **THEN** TNT performs configuration and agent availability checks
- **AND** the command exits successfully when no issues are found

## ADDED Requirements

### Requirement: Doctor Reports Agent Availability
`tnt doctor` SHALL report whether each configured agent command is available on `PATH`.

#### Scenario: Some agents are unavailable
- **WHEN** `tnt.toml` references one or more agent commands not found on `PATH`
- **THEN** `tnt doctor` reports those agents as unavailable
- **AND** the report includes which command was missing

### Requirement: Doctor Reports Config Validation Errors
`tnt doctor` SHALL report validation errors when `tnt.toml` cannot be parsed or does not meet the expected schema.

#### Scenario: Config is invalid
- **WHEN** `tnt.toml` contains invalid TOML or missing required fields
- **THEN** `tnt doctor` prints a clear validation error
- **AND** the command exits with a non-zero status

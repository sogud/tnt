## MODIFIED Requirements

### Requirement: Terminal Context Source
AI Mode SHALL collect context from the terminal session into a bounded `TerminalContextSnapshot` and respect configured scrollback bounds.

#### Scenario: AI Mode opens
- **WHEN** the user opens AI Mode
- **THEN** TNT prepares a `TerminalContextSnapshot` for the selected ACP agent
- **AND** the amount of terminal output included respects the configured `ai.context_lines`

## ADDED Requirements

### Requirement: TerminalContextSnapshot Fields
TNT SHALL construct a `TerminalContextSnapshot` that includes only the approved terminal-derived fields needed for agent context.

#### Scenario: Snapshot is constructed
- **WHEN** TNT gathers context for an AI request
- **THEN** the snapshot includes `cwd`, `gitBranch`, `selectedText`, `lastCommand`, `lastExitCode`, and `recentOutputTail`
- **AND** `recentOutputTail` is a bounded tail of terminal output

### Requirement: Default Context Size
If `ai.context_lines` is not configured, the context collector SHALL default to 200 lines of recent terminal output.

#### Scenario: Context lines are not configured
- **WHEN** `tnt.toml` does not specify `ai.context_lines`
- **THEN** the context collector includes at most 200 lines in `recentOutputTail`
- **AND** the full scrollback is not sent by default

### Requirement: Secret Redaction Before Sending Context
TNT SHALL run SecretRedactor over any collected terminal context before sending it to an external agent.

#### Scenario: Context is sent to agent
- **WHEN** TNT is about to send `TerminalContextSnapshot` to an external ACP agent
- **THEN** TNT redacts secrets from `selectedText` and `recentOutputTail`
- **AND** unredacted context is not sent over ACP

### Requirement: No Environment Variable Exfiltration
TNT MUST NOT send full environment variables or read `.env` files for the purpose of building agent context.

#### Scenario: Agent context is prepared
- **WHEN** TNT builds context for an AI request
- **THEN** TNT does not include full process environment variables in the context payload
- **AND** TNT does not read `.env` files, private keys, tokens, or credentials to build context

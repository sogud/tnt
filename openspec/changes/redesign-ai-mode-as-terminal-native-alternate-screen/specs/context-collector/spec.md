## MODIFIED Requirements

### Requirement: Terminal Context Source
AI Mode SHALL collect context from the terminal session and configured scrollback bounds when the AI alternate screen is entered or a prompt is submitted.

#### Scenario: AI Mode opens
- **WHEN** the user opens AI Mode
- **THEN** TNT prepares terminal context for the selected ACP agent
- **AND** the amount of terminal context respects the configured `ai.context_lines`
- **AND** the shell session state is not mutated by entering the AI alternate screen

#### Scenario: AI prompt is submitted
- **WHEN** the user submits a prompt from the AI alternate screen
- **THEN** TNT may refresh the terminal context for the selected ACP agent
- **AND** refreshed context respects the configured `ai.context_lines`
- **AND** context collection does not write AI prompt or assistant text into PTY scrollback

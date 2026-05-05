# Zed Codex ACP adapter

This directory reserves the runtime-local location for the Zed
`@zed-industries/codex-acp` executable used by TNT's ACP host.

TNT does not implement or fork the Codex agent. TNT launches this adapter over stdio and speaks ACP.

Source package: `@zed-industries/codex-acp`
Local binary path: `darwin-arm64/codex-acp`

The executable is obtained through ACP registry installation and is ignored by
Git. Do not commit platform binaries to this repository.

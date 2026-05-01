## 1. Bootstrap Artifacts

- [x] 1.1 Ensure `AGENTS.md` contains the TNT bootstrap rules and non-goals
- [x] 1.2 Ensure `README.md` defines MVP scope, non-goals, and skeleton status
- [x] 1.3 Ensure `Package.swift` is a placeholder boundary map only
- [x] 1.4 Ensure `shell/tnt.zsh` and `shell/install.sh` are non-mutating placeholders

## 2. Skeleton-Only Repo

- [x] 2.1 Ensure all requested `Sources/*` module directories exist
- [x] 2.2 Ensure all requested `Tests/*` module directories exist
- [x] 2.3 Remove any accidental runtime implementation under `Sources/` (Swift/C) that violates the bootstrap rule
- [x] 2.4 Remove any accidental runtime implementation under `Tests/` that violates the bootstrap rule
- [x] 2.5 Remove or archive any non-bootstrap OpenSpec change artifacts not intended for the skeleton

## 3. OpenSpec Specs

- [x] 3.1 Ensure capability specs exist for: product, minimal-ui, terminal-core, ghostty-bridge, pty-session, renderer, config, acp-client, agent-host, context-collector, permission-gate, safety, cli
- [x] 3.2 Ensure bootstrap-repository change includes proposal, design, tasks, and matching delta specs for all listed capabilities

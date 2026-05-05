---
name: tnt-ai-real-device-qa
description: Run real macOS TNT AI Mode QA with actual app launch, Computer Use keyboard interaction, multi-turn ACP conversation, screenshots, logs, and visual pass/fail evidence. Use when changing or debugging TNT terminal UI, AI Mode, ACP startup, multi-turn Codex conversation behavior, loading states, focus/keyboard routing, light/dark rendering, app launch packaging, or any issue where a screenshot is needed to prove the real UI works.
---

# TNT AI Real Device QA

Use this skill to verify TNT AI Mode on the actual macOS app window. Do not treat build success, code inspection, or simulated state as enough. The output must include screenshot evidence or explicitly say real-device QA could not be completed.

## Hard Rules

- Test the real app window through Computer Use.
- Use bundle id `com.sogud.tnt` for Computer Use.
- Capture screenshots at every important state.
- Do not pass a change unless at least one multi-turn Codex ACP conversation succeeds visually.
- Do not use destructive shell commands in prompts.
- Do not use `!command`; TNT AI Mode currently treats AI input as AI prompt, not shell escape.
- Do not claim a visual issue is fixed from code alone.
- If Computer Use is unavailable, stop and report that true real-device QA cannot be performed.
- If ACP hangs, times out, or only shows internal debug text, mark the run failed.

## Prepare The App

From repo root:

```bash
QA_DIR=".qa/tnt-ai-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$QA_DIR"

swift build --product tnt-app 2>&1 | tee "$QA_DIR/build.log"

pkill -x tnt-app 2>/dev/null || true
pkill -x TNT 2>/dev/null || true

cp .build/arm64-apple-macosx/debug/tnt-app TNT.app/Contents/MacOS/TNT
open TNT.app
```

Then verify there is only one TNT process:

```bash
pgrep -af "tnt-app|TNT.app/Contents/MacOS/TNT" | tee "$QA_DIR/processes-after-launch.log"
```

If there are duplicate windows or duplicate processes, mark the run failed before testing AI.

## Screenshot Capture

Use Computer Use first to bring TNT frontmost:

```text
mcp__computer_use__.get_app_state app=com.sogud.tnt
```

Save an image after each state. Prefer `screencapture` after Computer Use focuses the app:

```bash
screencapture -x "$QA_DIR/00-launch.png"
```

Name screenshots with stable numeric prefixes:

```text
00-launch.png
01-ai-active-empty.png
02-ai-round1-draft.png
03-ai-round1-loading.png
04-ai-round1-reply.png
05-ai-round2-loading.png
06-ai-round2-reply.png
07-ai-round3-reply.png
08-esc-shell-ready.png
09-shell-input-after-ai.png
```

If `screencapture` is not possible, use the screenshot returned by Computer Use and state that screenshots are embedded in the run transcript rather than saved as files.

## Multi-Turn Test Flow

Start from a fresh app launch.

Step 1: Capture launch state.

- Use `get_app_state`.
- Save `00-launch.png`.
- Expected: normal shell prompt is visible; no persistent AI bar, panel, placeholder, or shortcut footer.

Step 2: Enter AI Mode.

- Press `super+i`.
- Save `01-ai-active-empty.png`.
- Expected: focus remains in terminal; AI affordance is visible near the current terminal cursor; shell prompt is not overwritten; no AppKit text field appears.

Step 3: Round 1.

- Type `hi`.
- Save `02-ai-round1-draft.png`.
- Press `Return`.
- Within 1 second, save `03-ai-round1-loading.png`.
- Wait for reply and save `04-ai-round1-reply.png`.
- Expected: loading state is visible as `codex starting`, `codex thinking`, or equivalent; reply appears as terminal-native text, not a card or bottom input panel.

Step 4: Round 2.

- Press `super+i`.
- Type `用一句话总结当前目录上下文，不要执行命令。`
- Press `Return`.
- Save `05-ai-round2-loading.png`.
- Wait for reply and save `06-ai-round2-reply.png`.
- Expected: previous answer does not corrupt shell scrollback; new prompt and answer align with the same AI visual language.

Step 5: Round 3.

- Press `super+i`.
- Type `给我一个下一步建议，保持简短。`
- Press `Return`.
- Wait for reply and save `07-ai-round3-reply.png`.
- Expected: ACP session remains usable across multiple turns; no restart-only behavior, duplicate "starting ACP" spam, or timeout.

Step 6: Exit AI Mode and verify shell.

- Press `Esc`.
- Save `08-esc-shell-ready.png`.
- Type `pwd`.
- Press `Return`.
- Save `09-shell-input-after-ai.png`.
- Expected: `pwd` goes to the shell PTY, not ACP; AI passive block does not block normal terminal input.

## Visual Acceptance Criteria

Mark fail if any item is true:

- Shell prompt or command output is overwritten by AI UI.
- AI input appears as a native AppKit text field, bottom bar, card, modal, or placeholder.
- There is no visible loading state before a response.
- Multi-turn conversation requires restarting the app or ACP process each time.
- ACP debug/status noise is shown as normal assistant content.
- AI reply is visually indistinguishable from shell output in a way that makes mode ownership unclear.
- Left/right terminal padding is missing or terminal content touches the window edge.
- Light/dark mode colors make text unreadable.
- There are multiple TNT app instances from one launch command.

Mark pass only if all are true:

- Build succeeds.
- One TNT app instance is running.
- `Cmd+I` opens AI Mode without changing to a separate visible panel.
- Draft input, loading, reply, passive state, Esc, and shell input are all captured.
- At least three AI prompts are sent in one app session.
- Screenshots prove the UI state and alignment.

## Failure Evidence

On failure, collect:

```bash
pgrep -af "tnt-app|TNT.app/Contents/MacOS/TNT" > "$QA_DIR/processes-on-failure.log"
tail -200 "$QA_DIR/build.log" > "$QA_DIR/build-tail.log"
log show --last 5m --predicate 'process == "TNT" OR process == "tnt-app"' > "$QA_DIR/macos-log-tail.log" 2>/dev/null || true
```

Also capture one final screenshot:

```bash
screencapture -x "$QA_DIR/failure-final.png"
```

Do not hide ugly screenshots. Attach or reference them in the final report.

## Report Format

Use this exact structure:

```markdown
## TNT AI Real Device QA

Build: PASS/FAIL
Launch/process: PASS/FAIL
AI round 1: PASS/FAIL - screenshot path
AI round 2: PASS/FAIL - screenshot path
AI round 3: PASS/FAIL - screenshot path
Shell after AI: PASS/FAIL - screenshot path

Findings:
- [P0/P1/P2] concrete issue with screenshot evidence

Artifacts:
- .qa/...

Decision:
- PASS / FAIL
```

If the decision is FAIL, propose the smallest next fix. Do not keep editing without a clear fix target.

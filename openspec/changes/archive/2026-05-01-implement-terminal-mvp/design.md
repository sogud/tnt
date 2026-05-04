## Context

- TNT is currently a bootstrap SwiftPM package with placeholder modules and a temporary `TNTGhosttyBridge` mock backend.
- This change implements the first usable macOS terminal surface: start a real shell via PTY, feed shell output into the terminal core (via `TNTGhosttyBridge`), render immutable frame snapshots via CoreGraphics/CoreText, and route keyboard input back to the PTY.
- Constraints (hard rules): Swift + AppKit, macOS PTY APIs, `TNTGhosttyBridge` boundary (no direct `libghostty` use from Swift), CoreGraphics/CoreText renderer (no Metal), terminal-first UI, and rendering must not block on future AI/ACP work.

## Goals / Non-Goals

**Goals:**
- Spawn and manage a real login shell using a PTY (`openpty` + `fork`/`exec`).
- Maintain a single authoritative terminal state via `GhosttyTerminalCore` accessed only through `TNTGhosttyBridge`.
- Publish immutable `TerminalFrameSnapshot` updates to the UI on a predictable cadence without blocking the render thread.
- Render the snapshot using CoreGraphics/CoreText, including background, cell backgrounds, text, and cursor.
- Provide a minimal macOS window shell with a subtle top bar and a bottom hint: "Press Cmd+K for AI".
- Reserve Cmd+K for a future AI overlay; in this milestone it may show a placeholder overlay that can be dismissed with Esc.

**Non-Goals:**
- ACP transport, agent hosting, AI behavior, PermissionGate, context collection, multi-tab/split UI, and complex settings.
- Metal rendering.
- A full production-grade terminal UX (selection model, search, scrollback UI, etc.).

## Decisions

### 1) PTY ownership is isolated in `PTYController`

- **Decision:** Implement `PTYController` as the single owner of PTY creation, child process lifecycle, and master-fd I/O.
- **Rationale:** Keeps PTY concerns separate from rendering, terminal emulation state, configuration, ACP, and safety policy ownership.
- **Alternatives considered:**
  - Put PTY logic inside `TerminalSession` directly → blurs ownership and makes testing harder.

### 2) Terminal orchestration lives in `TerminalSession` with a single serialization queue

- **Decision:** Implement `TerminalSession` to own `PTYController`, `GhosttyTerminalCore`, and `OutputRingBuffer`, and to serialize all terminal-core/bridge calls on `TerminalSession.queue`.
- **Rationale:** Ensures thread-safe interaction with the bridge and makes it explicit that UI only consumes immutable snapshots.
- **Alternatives considered:**
  - Call `GhosttyTerminalCore` from the view directly → violates the snapshot immutability rule and risks concurrency bugs.

### 3) Snapshot pipeline: PTY bytes -> terminal core -> immutable `TerminalFrameSnapshot` -> UI

- **Decision:** On PTY output, `TerminalSession` writes VT bytes into `GhosttyTerminalCore`, then builds a snapshot and publishes it to the view layer.
- **Rationale:** Establishes a clean data flow and enables rendering independence from future AI work.
- **Alternatives considered:**
  - Render directly from incremental PTY text buffers → would reimplement terminal state outside the terminal core.

### 4) Renderer: CoreGraphics + CoreText in `TerminalSurfaceView`

- **Decision:** Implement a minimal renderer in `Sources/TNTRenderer` and an AppKit `NSView` (`TerminalSurfaceView`) that draws from `TerminalFrameSnapshot` using CoreGraphics/CoreText.
- **Rationale:** Matches MVP constraints, keeps rendering fast, and avoids Metal complexity.
- **Alternatives considered:**
  - Metal renderer → explicitly out of scope.

### 5) Keyboard + paste: direct PTY write with a narrow encoding helper

- **Decision:** Regular text input and paste events write UTF-8 bytes to the PTY. If special keys need encoding, use the bridge helpers (`tnt_terminal_encode_key` / `tnt_terminal_encode_paste`) from the session layer.
- **Rationale:** Keeps input routing simple and maintains the terminal-core boundary for encoding decisions.
- **Alternatives considered:**
  - Build a key-encoding layer in Swift → risks terminal emulation divergence.

## Risks / Trade-offs

- **[VT feature coverage]** A temporary/mock `TNTGhosttyBridge` backend may not support full-screen TUI apps (e.g., `vim`, `top`) → Keep the MVP functional for basic shell usage and structure the integration so a real `libghostty` backend using `libghostty-vt` for terminal emulation/state can replace the mock without changing Swift call sites.
- **[Concurrency]** Incorrect queue usage could cause data races between PTY read callbacks and snapshot building → Enforce that all bridge/core calls run on `TerminalSession.queue` and UI receives only immutable snapshots.
- **[Performance]** Redrawing full grids on every update could be slow → Start with correctness; introduce basic coalescing (e.g., debounce to display refresh cadence) if needed without changing the core API.
- **[Resize correctness]** PTY window size and core grid size can drift → Always drive both: `PTYController.resize` (TIOCSWINSZ) and `GhosttyTerminalCore.resize` on the same session queue.

## Context

TNT currently has a bootstrap Swift package skeleton and archived MVP specs. `Sources/TNTGhosttyBridge` is reserved as the only boundary that may access the `libghostty` C API surface used by TNT, including `libghostty-vt` terminal emulation/state, while `Sources/TNTCore` is reserved for Swift-side terminal orchestration. This change turns that boundary from a placeholder into the first implementation layer without adding UI, PTY, renderer, ACP, AI, or shell integration.

The core constraint is ABI and ownership isolation: Swift must depend on TNT-owned bridge types and functions, not upstream `libghostty` headers, symbols, or data structures. The bridge API must stay stable for Swift even if the upstream `libghostty` C API changes later.

## Goals / Non-Goals

**Goals:**

- Add a public TNT-owned C header for the bridge API.
- Add a C implementation file for bridge ownership, lifetime, frame construction, resize, input encoding, and VT writing.
- Add a Swift `GhosttyTerminalCore` wrapper that owns a `TNTTerminal` pointer safely.
- Convert C frame data into immutable Swift `TerminalFrameSnapshot`, `TerminalCell`, and `TerminalColor` values.
- Add focused tests for create/destroy, VT writing, frame building, resize, and Swift import isolation.
- Allow a clearly marked `TEMPORARY_MOCK_BACKEND` only if real `libghostty` cannot be linked in this change, including the `libghostty-vt` terminal emulation/state layer.
- Document the remaining work to replace the temporary mock with real `libghostty` wiring, including the `libghostty-vt` terminal emulation/state layer before UI or renderer work proceeds.

**Non-Goals:**

- Do not implement AppKit UI.
- Do not implement PTY creation, shell spawning, or PTY I/O.
- Do not implement CoreGraphics/CoreText rendering.
- Do not implement ACP transport, agent hosting behavior, or AI Mode.
- Do not expose raw C frame pointers outside the Swift terminal-core wrapper.
- Do not make Swift import or call `libghostty` or `libghostty-vt` APIs directly.

## Decisions

1. Expose a stable TNT-owned C API in `TNTGhosttyBridge.h`.

   The public header defines opaque terminal ownership, color, cell, frame, options, lifecycle, VT input, resize, frame build/free, key encoding, and paste encoding. Swift imports this header as the stable contract and never imports upstream `libghostty` headers.

   Alternative considered: expose upstream `libghostty-vt` types through Swift interop. That would make Swift source dependent on upstream ABI and violate the isolation requirement.

2. Keep upstream `libghostty` and `libghostty-vt` details private to `TNTGhosttyBridge.c`.

   `TNTTerminal` is an opaque struct. Its internal fields may hold real `libghostty` state, including `libghostty-vt` terminal emulation/state, or a temporary mock state, but callers only receive a `TNTTerminal *`. All frame memory returned through `TNTFrame.cells` is owned by the bridge and released with `tnt_frame_free`.

   Alternative considered: store terminal state in Swift and call C functions only for parsing. That would blur terminal-core ownership and risk reimplementing terminal emulation outside the `libghostty`/`libghostty-vt` ownership boundary.

3. Use the exact bridge API below as the implementation contract.

   ```c
   typedef struct TNTTerminal TNTTerminal;

   typedef struct {
       uint8_t r;
       uint8_t g;
       uint8_t b;
       uint8_t a;
   } TNTColor;

   typedef struct {
       uint32_t codepoints[8];
       uint8_t codepoint_count;

       TNTColor fg;
       TNTColor bg;

       bool bold;
       bool italic;
       bool underline;
       bool inverse;

       bool is_empty;
       bool is_wide;
       bool is_wide_tail;
   } TNTCell;

   typedef struct {
       uint16_t cols;
       uint16_t rows;

       uint16_t cursor_x;
       uint16_t cursor_y;
       bool cursor_visible;

       TNTColor background;
       TNTColor foreground;
       TNTColor cursor_color;

       TNTCell *cells;
   } TNTFrame;

   typedef struct {
       uint16_t cols;
       uint16_t rows;
       uint32_t cell_width_px;
       uint32_t cell_height_px;
       uint32_t max_scrollback;
   } TNTTerminalOptions;

   TNTTerminal *tnt_terminal_create(TNTTerminalOptions options);
   void tnt_terminal_destroy(TNTTerminal *terminal);
   void tnt_terminal_write_vt(TNTTerminal *terminal, const uint8_t *data, size_t len);
   bool tnt_terminal_resize(TNTTerminal *terminal, uint16_t cols, uint16_t rows, uint32_t cell_width_px, uint32_t cell_height_px);
   bool tnt_terminal_build_frame(TNTTerminal *terminal, TNTFrame *out_frame);
   void tnt_frame_free(TNTFrame *frame);
   size_t tnt_terminal_encode_key(TNTTerminal *terminal, int key, int action, uint16_t mods, char *out_buf, size_t out_buf_len);
   size_t tnt_terminal_encode_paste(const char *input, size_t input_len, bool bracketed, char *out_buf, size_t out_buf_len);
   ```

   Alternative considered: design a smaller create/write/snapshot API and defer key/paste encoding. That would postpone required input boundary decisions and make later API changes more likely.

4. Add `GhosttyTerminalCore` as the Swift owner of terminal lifetime.

   The Swift wrapper creates a terminal with `TNTTerminalOptions`, stores the pointer privately, destroys it in `deinit`, and exposes `writeVT(data:)`, `resize(cols:rows:cellWidth:cellHeight:)`, and `buildFrameSnapshot()`. It converts each `TNTCell` into Swift values and always calls `tnt_frame_free` after copying.

   Alternative considered: expose C frames directly to future UI or renderer code. That would leak bridge memory ownership and make renderer code depend on C pointer lifetimes.

5. Define immutable Swift snapshot models in `GhosttyTerminalCore.swift`.

   ```swift
   struct TerminalFrameSnapshot {
       let cols: Int
       let rows: Int
       let cursorX: Int
       let cursorY: Int
       let cursorVisible: Bool
       let cells: [TerminalCell]
   }

   struct TerminalCell {
       let text: String
       let foreground: TerminalColor
       let background: TerminalColor
       let bold: Bool
       let italic: Bool
       let underline: Bool
       let inverse: Bool
       let isEmpty: Bool
       let isWide: Bool
       let isWideTail: Bool
   }

   struct TerminalColor {
       let r: UInt8
       let g: UInt8
       let b: UInt8
       let a: UInt8
   }
   ```

   Alternative considered: return raw UTF-8 rows or attributed strings. That would mix renderer concerns into terminal-core and make cell attributes harder to test.

6. Permit `TEMPORARY_MOCK_BACKEND` only behind the same C API.

   If real `libghostty` cannot be linked immediately, including the `libghostty-vt` terminal emulation/state layer, the bridge may compile with a clearly marked temporary mock backend. The mock must live behind `TNTGhosttyBridge.h`, support the required tests, and include comments documenting exactly what remains to wire real `libghostty` and the `libghostty-vt` layer. UI, PTY, renderer, ACP, and AI work must not proceed on the assumption that the mock is production terminal emulation.

   Alternative considered: block the change until real linking is available. That would preserve purity but prevent testing the Swift/C ownership boundary and package wiring.

## Risks / Trade-offs

- Temporary mock backend becomes sticky -> Mark it with `TEMPORARY_MOCK_BACKEND`, test the public API rather than mock internals, and document real `libghostty` wiring, including the `libghostty-vt` terminal emulation/state layer as required follow-up.
- C frame memory leaks -> Require `tnt_frame_free` for every successful `tnt_terminal_build_frame` and have Swift free after copying.
- Swift accidentally imports upstream headers -> Add a test that scans Swift files and fails on direct `libghostty` imports.
- Bridge API mismatches future renderer needs -> Use cell-level snapshots with text, color, style, width, cursor, and dimensions so renderer can consume immutable state later without owning C pointers.
- Upstream `libghostty-vt` API changes -> Keep upstream types out of the public header and adapt only `TNTGhosttyBridge.c`.

## Migration Plan

1. Add the public bridge header and implementation file behind the `TNTGhosttyBridge` target.
2. Use real `libghostty` if linkable in the current package; otherwise add the `TEMPORARY_MOCK_BACKEND` with explicit comments and no public API difference.
3. Add `GhosttyTerminalCore.swift` and copy C frames into immutable Swift snapshots.
4. Add bridge tests for lifecycle, VT write, frame content, resize, and Swift import isolation.
5. Run Swift package tests for the affected targets.

Rollback is deleting the new bridge/core/test files and reverting this change's spec updates. No persisted user data or configuration migration is involved.

## Open Questions

- Which exact upstream `libghostty` version, C API surface, and `libghostty-vt` terminal emulation/state layer will be pinned for the real backend?
- Will the real backend be linked through SwiftPM system libraries, vendored sources, or generated build artifacts?
- What key/action/modifier numeric constants should `tnt_terminal_encode_key` normalize around when real key encoding is wired?

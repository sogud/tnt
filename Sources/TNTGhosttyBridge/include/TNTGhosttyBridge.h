#pragma once

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

// Stable TNT-owned C ABI for Ghostty embedding.
//
// TNT embeds libghostty through this bridge. VT parsing, terminal emulation,
// and terminal state are powered by libghostty-vt inside the Ghostty core.
// Swift callers must not import or call libghostty or libghostty-vt directly;
// Swift may only use the TNT-owned types and functions declared in this header.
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

void tnt_terminal_write_vt(
    TNTTerminal *terminal,
    const uint8_t *data,
    size_t len
);

bool tnt_terminal_resize(
    TNTTerminal *terminal,
    uint16_t cols,
    uint16_t rows,
    uint32_t cell_width_px,
    uint32_t cell_height_px
);

bool tnt_terminal_build_frame(
    TNTTerminal *terminal,
    TNTFrame *out_frame
);

void tnt_frame_free(TNTFrame *frame);

size_t tnt_terminal_encode_key(
    TNTTerminal *terminal,
    int key,
    int action,
    uint16_t mods,
    char *out_buf,
    size_t out_buf_len
);

size_t tnt_terminal_encode_paste(
    const char *input,
    size_t input_len,
    bool bracketed,
    char *out_buf,
    size_t out_buf_len
);

#ifdef __cplusplus
}
#endif

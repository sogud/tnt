#include "TNTGhosttyBridge.h"

#include <stdlib.h>
#include <string.h>

#define TEMPORARY_MOCK_BACKEND 1

struct TNTTerminal {
    TNTTerminalOptions options;

    uint16_t cols;
    uint16_t rows;

    uint16_t cursor_x;
    uint16_t cursor_y;
    bool cursor_visible;

    TNTColor foreground;
    TNTColor background;
    TNTColor cursor_color;

    TNTCell *grid;
};

static TNTColor tnt_color_rgba(uint8_t r, uint8_t g, uint8_t b, uint8_t a) {
    TNTColor c;
    c.r = r;
    c.g = g;
    c.b = b;
    c.a = a;
    return c;
}

static void tnt_cell_make_empty(TNTCell *cell, TNTColor fg, TNTColor bg) {
    memset(cell, 0, sizeof(*cell));
    cell->fg = fg;
    cell->bg = bg;
    cell->is_empty = true;
}

static size_t tnt_grid_len(uint16_t cols, uint16_t rows) {
    return (size_t)cols * (size_t)rows;
}

static TNTCell *tnt_alloc_grid(uint16_t cols, uint16_t rows, TNTColor fg, TNTColor bg) {
    size_t len = tnt_grid_len(cols, rows);
    if (len == 0) {
        return NULL;
    }
    TNTCell *grid = (TNTCell *)calloc(len, sizeof(TNTCell));
    if (!grid) {
        return NULL;
    }
    for (size_t i = 0; i < len; i++) {
        tnt_cell_make_empty(&grid[i], fg, bg);
    }
    return grid;
}

static void tnt_scroll_up(TNTTerminal *terminal) {
    if (!terminal || !terminal->grid || terminal->rows == 0 || terminal->cols == 0) {
        return;
    }
    size_t row_bytes = (size_t)terminal->cols * sizeof(TNTCell);
    if (terminal->rows > 1) {
        memmove(
            terminal->grid,
            terminal->grid + terminal->cols,
            row_bytes * (size_t)(terminal->rows - 1)
        );
    }
    TNTCell *last_row = terminal->grid + (size_t)terminal->cols * (size_t)(terminal->rows - 1);
    for (uint16_t x = 0; x < terminal->cols; x++) {
        tnt_cell_make_empty(&last_row[x], terminal->foreground, terminal->background);
    }
}

static void tnt_put_ascii(TNTTerminal *terminal, uint8_t ch) {
    if (!terminal || !terminal->grid || terminal->cols == 0 || terminal->rows == 0) {
        return;
    }
    if (terminal->cursor_x >= terminal->cols) {
        terminal->cursor_x = 0;
        terminal->cursor_y++;
    }
    if (terminal->cursor_y >= terminal->rows) {
        terminal->cursor_y = terminal->rows - 1;
        tnt_scroll_up(terminal);
    }

    size_t idx = (size_t)terminal->cursor_y * (size_t)terminal->cols + (size_t)terminal->cursor_x;
    TNTCell *cell = &terminal->grid[idx];
    tnt_cell_make_empty(cell, terminal->foreground, terminal->background);
    cell->codepoints[0] = (uint32_t)ch;
    cell->codepoint_count = 1;
    cell->is_empty = (ch == ' ');

    terminal->cursor_x++;
    if (terminal->cursor_x >= terminal->cols) {
        terminal->cursor_x = 0;
        terminal->cursor_y++;
        if (terminal->cursor_y >= terminal->rows) {
            terminal->cursor_y = terminal->rows - 1;
            tnt_scroll_up(terminal);
        }
    }
}

TNTTerminal *tnt_terminal_create(TNTTerminalOptions options) {
    TNTTerminal *terminal = (TNTTerminal *)calloc(1, sizeof(TNTTerminal));
    if (!terminal) {
        return NULL;
    }

    terminal->options = options;
    terminal->cols = options.cols;
    terminal->rows = options.rows;
    terminal->cursor_x = 0;
    terminal->cursor_y = 0;
    terminal->cursor_visible = true;

    terminal->foreground = tnt_color_rgba(255, 255, 255, 255);
    terminal->background = tnt_color_rgba(0, 0, 0, 255);
    terminal->cursor_color = terminal->foreground;

    terminal->grid = tnt_alloc_grid(terminal->cols, terminal->rows, terminal->foreground, terminal->background);
    if (!terminal->grid) {
        free(terminal);
        return NULL;
    }

    return terminal;
}

void tnt_terminal_destroy(TNTTerminal *terminal) {
    if (!terminal) {
        return;
    }
    free(terminal->grid);
    terminal->grid = NULL;
    free(terminal);
}

void tnt_terminal_write_vt(
    TNTTerminal *terminal,
    const uint8_t *data,
    size_t len
) {
    if (!terminal || !data || len == 0) {
        return;
    }

    for (size_t i = 0; i < len; i++) {
        uint8_t b = data[i];
        switch (b) {
            case '\r':
                terminal->cursor_x = 0;
                break;
            case '\n':
                terminal->cursor_y++;
                if (terminal->cursor_y >= terminal->rows) {
                    terminal->cursor_y = terminal->rows == 0 ? 0 : (terminal->rows - 1);
                    tnt_scroll_up(terminal);
                }
                break;
            case '\t':
                for (int s = 0; s < 4; s++) {
                    tnt_put_ascii(terminal, (uint8_t)' ');
                }
                break;
            default:
                if (b >= 0x20 && b < 0x80) {
                    tnt_put_ascii(terminal, b);
                } else {
                    tnt_put_ascii(terminal, (uint8_t)'?');
                }
                break;
        }
    }
}

bool tnt_terminal_resize(
    TNTTerminal *terminal,
    uint16_t cols,
    uint16_t rows,
    uint32_t cell_width_px,
    uint32_t cell_height_px
) {
    if (!terminal) {
        return false;
    }
    if (cols == 0 || rows == 0) {
        return false;
    }

    TNTCell *new_grid = tnt_alloc_grid(cols, rows, terminal->foreground, terminal->background);
    if (!new_grid) {
        return false;
    }

    uint16_t copy_cols = terminal->cols < cols ? terminal->cols : cols;
    uint16_t copy_rows = terminal->rows < rows ? terminal->rows : rows;
    for (uint16_t y = 0; y < copy_rows; y++) {
        memcpy(
            new_grid + (size_t)y * (size_t)cols,
            terminal->grid + (size_t)y * (size_t)terminal->cols,
            (size_t)copy_cols * sizeof(TNTCell)
        );
    }

    free(terminal->grid);
    terminal->grid = new_grid;

    terminal->cols = cols;
    terminal->rows = rows;
    terminal->options.cols = cols;
    terminal->options.rows = rows;
    terminal->options.cell_width_px = cell_width_px;
    terminal->options.cell_height_px = cell_height_px;

    if (terminal->cursor_x >= cols) terminal->cursor_x = (cols > 0) ? (cols - 1) : 0;
    if (terminal->cursor_y >= rows) terminal->cursor_y = (rows > 0) ? (rows - 1) : 0;
    return true;
}

bool tnt_terminal_build_frame(
    TNTTerminal *terminal,
    TNTFrame *out_frame
) {
    if (!terminal || !out_frame) {
        return false;
    }
    if (terminal->cols == 0 || terminal->rows == 0) {
        return false;
    }

    memset(out_frame, 0, sizeof(*out_frame));
    out_frame->cols = terminal->cols;
    out_frame->rows = terminal->rows;
    out_frame->cursor_x = terminal->cursor_x;
    out_frame->cursor_y = terminal->cursor_y;
    out_frame->cursor_visible = terminal->cursor_visible;
    out_frame->background = terminal->background;
    out_frame->foreground = terminal->foreground;
    out_frame->cursor_color = terminal->cursor_color;

    size_t len = tnt_grid_len(terminal->cols, terminal->rows);
    out_frame->cells = (TNTCell *)malloc(len * sizeof(TNTCell));
    if (!out_frame->cells) {
        return false;
    }
    memcpy(out_frame->cells, terminal->grid, len * sizeof(TNTCell));
    return true;
}

void tnt_frame_free(TNTFrame *frame) {
    if (!frame) {
        return;
    }
    free(frame->cells);
    frame->cells = NULL;
}

size_t tnt_terminal_encode_key(
    TNTTerminal *terminal,
    int key,
    int action,
    uint16_t mods,
    char *out_buf,
    size_t out_buf_len
) {
    (void)terminal;
    (void)key;
    (void)action;
    (void)mods;

    if (!out_buf || out_buf_len == 0) {
        return 0;
    }
    out_buf[0] = '\0';
    return 0;
}

size_t tnt_terminal_encode_paste(
    const char *input,
    size_t input_len,
    bool bracketed,
    char *out_buf,
    size_t out_buf_len
) {
    if (!out_buf || out_buf_len == 0) {
        return 0;
    }

    const char *prefix = "\x1b[200~";
    const char *suffix = "\x1b[201~";
    size_t prefix_len = 6;
    size_t suffix_len = 6;

    size_t written = 0;
    if (bracketed) {
        if (out_buf_len <= prefix_len + suffix_len) {
            out_buf[0] = '\0';
            return 0;
        }
        memcpy(out_buf, prefix, prefix_len);
        written += prefix_len;
    }

    size_t remaining = out_buf_len - written;
    size_t copy_len = input_len < (remaining - 1) ? input_len : (remaining - 1);
    if (copy_len > 0 && input) {
        memcpy(out_buf + written, input, copy_len);
        written += copy_len;
    }

    if (bracketed) {
        remaining = out_buf_len - written;
        if (remaining <= suffix_len) {
            out_buf[0] = '\0';
            return 0;
        }
        memcpy(out_buf + written, suffix, suffix_len);
        written += suffix_len;
    }

    if (written >= out_buf_len) {
        out_buf[out_buf_len - 1] = '\0';
        return out_buf_len - 1;
    }
    out_buf[written] = '\0';
    return written;
}


#include "TNTGhosttyBridge.h"

#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#if defined(TNT_GHOSTTY_VT_ENABLED)
#include <ghostty/vt.h>
#endif

// TNTGhosttyBridge is the only implementation boundary that may touch Ghostty
// APIs. The real backend will wrap the libghostty C API surface used by TNT,
// including libghostty-vt for VT parsing, terminal emulation, and terminal
// state. Swift must only call the stable TNTGhosttyBridge API in the public
// header and must never bind directly to libghostty or libghostty-vt.
#if !defined(TNT_GHOSTTY_VT_ENABLED) && !defined(TNT_ALLOW_TEMPORARY_MOCK_BACKEND)
#error "TNTGhosttyBridge requires TNT_GHOSTTY_VT_ENABLED or explicit TNT_ALLOW_TEMPORARY_MOCK_BACKEND."
#endif

#if defined(TNT_ALLOW_TEMPORARY_MOCK_BACKEND)
#define TEMPORARY_MOCK_BACKEND 1
#endif

typedef enum {
    TNT_PARSE_NORMAL = 0,
    TNT_PARSE_ESCAPE,
    TNT_PARSE_CSI,
    TNT_PARSE_OSC,
    TNT_PARSE_OSC_ESCAPE
} TNTParseState;

struct TNTTerminal {
    TNTTerminalOptions options;

    uint16_t cols;
    uint16_t rows;

    uint16_t cursor_x;
    uint16_t cursor_y;
    bool cursor_visible;

    TNTColor foreground;
    TNTColor background;
    TNTColor default_foreground;
    TNTColor default_background;
    TNTColor cursor_color;

    bool bold;
    bool italic;
    bool underline;
    bool inverse;

    TNTCell *grid;

    TNTParseState parse_state;
    char control_buffer[64];
    size_t control_len;

    uint32_t utf8_codepoint;
    uint32_t utf8_min;
    uint8_t utf8_remaining;
};

static TNTColor tnt_color_rgba(uint8_t r, uint8_t g, uint8_t b, uint8_t a) {
    TNTColor c;
    c.r = r;
    c.g = g;
    c.b = b;
    c.a = a;
    return c;
}

static TNTColor tnt_ansi_color(int code, bool bright) {
    static const TNTColor normal[8] = {
        {0, 0, 0, 255},
        {205, 49, 49, 255},
        {13, 188, 121, 255},
        {229, 229, 16, 255},
        {36, 114, 200, 255},
        {188, 63, 188, 255},
        {17, 168, 205, 255},
        {229, 229, 229, 255}
    };
    static const TNTColor bright_colors[8] = {
        {102, 102, 102, 255},
        {241, 76, 76, 255},
        {35, 209, 139, 255},
        {245, 245, 67, 255},
        {59, 142, 234, 255},
        {214, 112, 214, 255},
        {41, 184, 219, 255},
        {255, 255, 255, 255}
    };
    if (code < 0 || code > 7) {
        return tnt_color_rgba(255, 255, 255, 255);
    }
    return bright ? bright_colors[code] : normal[code];
}

static TNTColor tnt_xterm_256_color(int code) {
    if (code < 0) {
        return tnt_color_rgba(255, 255, 255, 255);
    }
    if (code < 16) {
        return tnt_ansi_color(code % 8, code >= 8);
    }
    if (code >= 16 && code <= 231) {
        int v = code - 16;
        int r = v / 36;
        int g = (v / 6) % 6;
        int b = v % 6;
        static const uint8_t levels[6] = {0, 95, 135, 175, 215, 255};
        return tnt_color_rgba(levels[r], levels[g], levels[b], 255);
    }
    if (code >= 232 && code <= 255) {
        uint8_t level = (uint8_t)(8 + (code - 232) * 10);
        return tnt_color_rgba(level, level, level, 255);
    }
    return tnt_color_rgba(255, 255, 255, 255);
}

static void tnt_reset_style(TNTTerminal *terminal) {
    if (!terminal) {
        return;
    }
    terminal->foreground = terminal->default_foreground;
    terminal->background = terminal->default_background;
    terminal->bold = false;
    terminal->italic = false;
    terminal->underline = false;
    terminal->inverse = false;
}

static void tnt_cell_make_empty(TNTCell *cell, TNTColor fg, TNTColor bg) {
    memset(cell, 0, sizeof(*cell));
    cell->fg = fg;
    cell->bg = bg;
    cell->is_empty = true;
}

static void tnt_apply_current_style(TNTTerminal *terminal, TNTCell *cell) {
    if (!terminal || !cell) {
        return;
    }
    cell->fg = terminal->foreground;
    cell->bg = terminal->background;
    cell->bold = terminal->bold;
    cell->italic = terminal->italic;
    cell->underline = terminal->underline;
    cell->inverse = terminal->inverse;
}

static bool tnt_grid_len(uint16_t cols, uint16_t rows, size_t *out_len) {
    if (!out_len || cols == 0 || rows == 0) {
        return false;
    }
    size_t c = (size_t)cols;
    size_t r = (size_t)rows;
    if (c > SIZE_MAX / r) {
        return false;
    }
    *out_len = c * r;
    return true;
}

static bool tnt_grid_bytes(uint16_t cols, uint16_t rows, size_t *out_len, size_t *out_bytes) {
    size_t len = 0;
    if (!tnt_grid_len(cols, rows, &len) || !out_len || !out_bytes) {
        return false;
    }
    if (len > SIZE_MAX / sizeof(TNTCell)) {
        return false;
    }
    *out_len = len;
    *out_bytes = len * sizeof(TNTCell);
    return true;
}

static TNTCell *tnt_alloc_grid(uint16_t cols, uint16_t rows, TNTColor fg, TNTColor bg) {
    size_t len = 0;
    size_t bytes = 0;
    if (!tnt_grid_bytes(cols, rows, &len, &bytes)) {
        return NULL;
    }
    TNTCell *grid = (TNTCell *)calloc(1, bytes);
    if (!grid) {
        return NULL;
    }
    for (size_t i = 0; i < len; i++) {
        tnt_cell_make_empty(&grid[i], fg, bg);
    }
    return grid;
}

static void tnt_reset_utf8(TNTTerminal *terminal) {
    if (!terminal) {
        return;
    }
    terminal->utf8_codepoint = 0;
    terminal->utf8_min = 0;
    terminal->utf8_remaining = 0;
}

static void tnt_reset_control_buffer(TNTTerminal *terminal) {
    if (!terminal) {
        return;
    }
    terminal->control_len = 0;
    terminal->control_buffer[0] = '\0';
}

static void tnt_append_control_byte(TNTTerminal *terminal, uint8_t b) {
    if (!terminal) {
        return;
    }
    if (terminal->control_len + 1 < sizeof(terminal->control_buffer)) {
        terminal->control_buffer[terminal->control_len++] = (char)b;
        terminal->control_buffer[terminal->control_len] = '\0';
    }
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

static void tnt_clear_screen(TNTTerminal *terminal) {
    if (!terminal || !terminal->grid) {
        return;
    }
    size_t len = 0;
    if (!tnt_grid_len(terminal->cols, terminal->rows, &len)) {
        return;
    }
    for (size_t i = 0; i < len; i++) {
        tnt_cell_make_empty(&terminal->grid[i], terminal->foreground, terminal->background);
    }
    terminal->cursor_x = 0;
    terminal->cursor_y = 0;
}

static void tnt_erase_display_from_cursor(TNTTerminal *terminal) {
    if (!terminal || !terminal->grid || terminal->cursor_y >= terminal->rows) {
        return;
    }
    for (uint16_t y = terminal->cursor_y; y < terminal->rows; y++) {
        uint16_t start_x = (y == terminal->cursor_y) ? terminal->cursor_x : 0;
        for (uint16_t x = start_x; x < terminal->cols; x++) {
            size_t idx = (size_t)y * (size_t)terminal->cols + (size_t)x;
            tnt_cell_make_empty(&terminal->grid[idx], terminal->foreground, terminal->background);
        }
    }
}

static void tnt_erase_display_to_cursor(TNTTerminal *terminal) {
    if (!terminal || !terminal->grid || terminal->cursor_y >= terminal->rows) {
        return;
    }
    for (uint16_t y = 0; y <= terminal->cursor_y; y++) {
        uint16_t end_x = (y == terminal->cursor_y) ? terminal->cursor_x : (uint16_t)(terminal->cols - 1);
        for (uint16_t x = 0; x <= end_x && x < terminal->cols; x++) {
            size_t idx = (size_t)y * (size_t)terminal->cols + (size_t)x;
            tnt_cell_make_empty(&terminal->grid[idx], terminal->foreground, terminal->background);
        }
    }
}

static void tnt_erase_line_from_cursor(TNTTerminal *terminal) {
    if (!terminal || !terminal->grid || terminal->cursor_y >= terminal->rows) {
        return;
    }
    for (uint16_t x = terminal->cursor_x; x < terminal->cols; x++) {
        size_t idx = (size_t)terminal->cursor_y * (size_t)terminal->cols + (size_t)x;
        tnt_cell_make_empty(&terminal->grid[idx], terminal->foreground, terminal->background);
    }
}

static void tnt_erase_line_to_cursor(TNTTerminal *terminal) {
    if (!terminal || !terminal->grid || terminal->cursor_y >= terminal->rows) {
        return;
    }
    for (uint16_t x = 0; x <= terminal->cursor_x && x < terminal->cols; x++) {
        size_t idx = (size_t)terminal->cursor_y * (size_t)terminal->cols + (size_t)x;
        tnt_cell_make_empty(&terminal->grid[idx], terminal->foreground, terminal->background);
    }
}

static void tnt_erase_whole_line(TNTTerminal *terminal) {
    if (!terminal || !terminal->grid || terminal->cursor_y >= terminal->rows) {
        return;
    }
    for (uint16_t x = 0; x < terminal->cols; x++) {
        size_t idx = (size_t)terminal->cursor_y * (size_t)terminal->cols + (size_t)x;
        tnt_cell_make_empty(&terminal->grid[idx], terminal->foreground, terminal->background);
    }
}

static int tnt_first_param_or_default(const char *s, int fallback) {
    if (!s || s[0] == '\0') {
        return fallback;
    }
    int value = 0;
    if (sscanf(s, "%d", &value) == 1 && value > 0) {
        return value;
    }
    return fallback;
}

static bool tnt_codepoint_is_wide(uint32_t cp) {
    return
        (cp >= 0x1100 && cp <= 0x115F) ||
        (cp >= 0x2329 && cp <= 0x232A) ||
        (cp >= 0x2E80 && cp <= 0xA4CF) ||
        (cp >= 0xAC00 && cp <= 0xD7A3) ||
        (cp >= 0xF900 && cp <= 0xFAFF) ||
        (cp >= 0xFE10 && cp <= 0xFE19) ||
        (cp >= 0xFE30 && cp <= 0xFE6F) ||
        (cp >= 0xFF00 && cp <= 0xFF60) ||
        (cp >= 0xFFE0 && cp <= 0xFFE6) ||
        (cp >= 0x1F300 && cp <= 0x1FAFF);
}

static void tnt_put_codepoint(TNTTerminal *terminal, uint32_t cp) {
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
    tnt_apply_current_style(terminal, cell);
    cell->codepoints[0] = cp;
    cell->codepoint_count = 1;
    cell->is_empty = (cp == ' ');

    bool wide = tnt_codepoint_is_wide(cp);
    if (wide && terminal->cursor_x + 1 >= terminal->cols) {
        terminal->cursor_x = 0;
        terminal->cursor_y++;
        if (terminal->cursor_y >= terminal->rows) {
            terminal->cursor_y = terminal->rows - 1;
            tnt_scroll_up(terminal);
        }

        idx = (size_t)terminal->cursor_y * (size_t)terminal->cols + (size_t)terminal->cursor_x;
        cell = &terminal->grid[idx];
        tnt_cell_make_empty(cell, terminal->foreground, terminal->background);
        tnt_apply_current_style(terminal, cell);
        cell->codepoints[0] = cp;
        cell->codepoint_count = 1;
        cell->is_empty = false;
    }

    cell->is_wide = wide;
    terminal->cursor_x++;
    if (wide && terminal->cursor_x < terminal->cols) {
        size_t tail_idx = (size_t)terminal->cursor_y * (size_t)terminal->cols + (size_t)terminal->cursor_x;
        TNTCell *tail = &terminal->grid[tail_idx];
        tnt_cell_make_empty(tail, terminal->foreground, terminal->background);
        tnt_apply_current_style(terminal, tail);
        tail->is_wide_tail = true;
        terminal->cursor_x++;
    }
    if (terminal->cursor_x >= terminal->cols) {
        terminal->cursor_x = 0;
        terminal->cursor_y++;
        if (terminal->cursor_y >= terminal->rows) {
            terminal->cursor_y = terminal->rows - 1;
            tnt_scroll_up(terminal);
        }
    }
}

static int tnt_parse_sgr_params(const char *params, int *out, int max_params) {
    if (!out || max_params <= 0) {
        return 0;
    }
    if (!params || params[0] == '\0') {
        out[0] = 0;
        return 1;
    }

    int count = 0;
    const char *p = params;
    while (*p != '\0' && count < max_params) {
        int value = 0;
        bool has_digit = false;
        while (*p >= '0' && *p <= '9') {
            has_digit = true;
            value = value * 10 + (*p - '0');
            p++;
        }
        out[count++] = has_digit ? value : 0;
        if (*p == ';' || *p == ':') {
            p++;
        } else {
            while (*p != '\0' && *p != ';' && *p != ':') {
                p++;
            }
            if (*p == ';' || *p == ':') {
                p++;
            }
        }
    }
    return count;
}

static void tnt_apply_sgr(TNTTerminal *terminal, const char *params) {
    if (!terminal) {
        return;
    }

    int values[32];
    int count = tnt_parse_sgr_params(params, values, 32);
    for (int i = 0; i < count; i++) {
        int value = values[i];
        switch (value) {
            case 0:
                tnt_reset_style(terminal);
                break;
            case 1:
                terminal->bold = true;
                break;
            case 3:
                terminal->italic = true;
                break;
            case 4:
                terminal->underline = true;
                break;
            case 7:
                terminal->inverse = true;
                break;
            case 22:
                terminal->bold = false;
                break;
            case 23:
                terminal->italic = false;
                break;
            case 24:
                terminal->underline = false;
                break;
            case 27:
                terminal->inverse = false;
                break;
            case 39:
                terminal->foreground = terminal->default_foreground;
                break;
            case 49:
                terminal->background = terminal->default_background;
                break;
            case 38:
            case 48: {
                bool is_foreground = (value == 38);
                if (i + 2 < count && values[i + 1] == 5) {
                    TNTColor c = tnt_xterm_256_color(values[i + 2]);
                    if (is_foreground) {
                        terminal->foreground = c;
                    } else {
                        terminal->background = c;
                    }
                    i += 2;
                } else if (i + 4 < count && values[i + 1] == 2) {
                    TNTColor c = tnt_color_rgba(
                        (uint8_t)(values[i + 2] < 0 ? 0 : values[i + 2] > 255 ? 255 : values[i + 2]),
                        (uint8_t)(values[i + 3] < 0 ? 0 : values[i + 3] > 255 ? 255 : values[i + 3]),
                        (uint8_t)(values[i + 4] < 0 ? 0 : values[i + 4] > 255 ? 255 : values[i + 4]),
                        255
                    );
                    if (is_foreground) {
                        terminal->foreground = c;
                    } else {
                        terminal->background = c;
                    }
                    i += 4;
                }
                break;
            }
            default:
                if (value >= 30 && value <= 37) {
                    terminal->foreground = tnt_ansi_color(value - 30, false);
                } else if (value >= 40 && value <= 47) {
                    terminal->background = tnt_ansi_color(value - 40, false);
                } else if (value >= 90 && value <= 97) {
                    terminal->foreground = tnt_ansi_color(value - 90, true);
                } else if (value >= 100 && value <= 107) {
                    terminal->background = tnt_ansi_color(value - 100, true);
                }
                break;
        }
    }
}

static void tnt_process_utf8_byte(TNTTerminal *terminal, uint8_t b);

static void tnt_put_replacement(TNTTerminal *terminal) {
    tnt_put_codepoint(terminal, 0xFFFD);
}

static bool tnt_is_surrogate(uint32_t cp) {
    return cp >= 0xD800 && cp <= 0xDFFF;
}

static void tnt_process_utf8_byte(TNTTerminal *terminal, uint8_t b) {
    if (!terminal) {
        return;
    }

    if (terminal->utf8_remaining == 0) {
        if (b < 0x80) {
            tnt_put_codepoint(terminal, b);
        } else if ((b & 0xE0) == 0xC0) {
            terminal->utf8_codepoint = (uint32_t)(b & 0x1F);
            terminal->utf8_min = 0x80;
            terminal->utf8_remaining = 1;
        } else if ((b & 0xF0) == 0xE0) {
            terminal->utf8_codepoint = (uint32_t)(b & 0x0F);
            terminal->utf8_min = 0x800;
            terminal->utf8_remaining = 2;
        } else if ((b & 0xF8) == 0xF0) {
            terminal->utf8_codepoint = (uint32_t)(b & 0x07);
            terminal->utf8_min = 0x10000;
            terminal->utf8_remaining = 3;
        } else {
            tnt_put_replacement(terminal);
        }
        return;
    }

    if ((b & 0xC0) != 0x80) {
        tnt_put_replacement(terminal);
        tnt_reset_utf8(terminal);
        if (b >= 0x20) {
            tnt_process_utf8_byte(terminal, b);
        }
        return;
    }

    terminal->utf8_codepoint = (terminal->utf8_codepoint << 6) | (uint32_t)(b & 0x3F);
    terminal->utf8_remaining--;
    if (terminal->utf8_remaining == 0) {
        uint32_t cp = terminal->utf8_codepoint;
        uint32_t min = terminal->utf8_min;
        tnt_reset_utf8(terminal);
        if (cp < min || cp > 0x10FFFF || tnt_is_surrogate(cp)) {
            tnt_put_replacement(terminal);
        } else {
            tnt_put_codepoint(terminal, cp);
        }
    }
}

static void tnt_handle_csi_final(TNTTerminal *terminal, uint8_t final) {
    if (!terminal) {
        return;
    }

    const char *params = terminal->control_buffer;
    int amount = tnt_first_param_or_default(params, 1);

    switch (final) {
        case 'A':
            terminal->cursor_y = (uint16_t)((amount > terminal->cursor_y) ? 0 : terminal->cursor_y - amount);
            break;
        case 'B':
            terminal->cursor_y = (uint16_t)((terminal->cursor_y + amount >= terminal->rows) ? terminal->rows - 1 : terminal->cursor_y + amount);
            break;
        case 'C':
            terminal->cursor_x = (uint16_t)((terminal->cursor_x + amount >= terminal->cols) ? terminal->cols - 1 : terminal->cursor_x + amount);
            break;
        case 'D':
            terminal->cursor_x = (uint16_t)((amount > terminal->cursor_x) ? 0 : terminal->cursor_x - amount);
            break;
        case 'G':
            terminal->cursor_x = (uint16_t)((amount <= 1) ? 0 : amount - 1);
            if (terminal->cursor_x >= terminal->cols) {
                terminal->cursor_x = terminal->cols - 1;
            }
            break;
        case 'H':
        case 'f': {
            int row = 1;
            int col = 1;
            (void)sscanf(params, "%d;%d", &row, &col);
            if (row < 1) row = 1;
            if (col < 1) col = 1;
            terminal->cursor_y = (uint16_t)((row - 1 >= terminal->rows) ? terminal->rows - 1 : row - 1);
            terminal->cursor_x = (uint16_t)((col - 1 >= terminal->cols) ? terminal->cols - 1 : col - 1);
            break;
        }
        case 'J':
            if (params[0] == '\0' || strcmp(params, "0") == 0) {
                tnt_erase_display_from_cursor(terminal);
            } else if (strcmp(params, "1") == 0) {
                tnt_erase_display_to_cursor(terminal);
            } else if (strcmp(params, "2") == 0 || strcmp(params, "3") == 0) {
                tnt_clear_screen(terminal);
            }
            break;
        case 'K':
            if (params[0] == '\0' || strcmp(params, "0") == 0) {
                tnt_erase_line_from_cursor(terminal);
            } else if (strcmp(params, "1") == 0) {
                tnt_erase_line_to_cursor(terminal);
            } else if (strcmp(params, "2") == 0) {
                tnt_erase_whole_line(terminal);
            }
            break;
        case 'm':
            tnt_apply_sgr(terminal, params);
            break;
        default:
            break;
    }
}

static void tnt_process_byte(TNTTerminal *terminal, uint8_t b) {
    if (!terminal) {
        return;
    }

    switch (terminal->parse_state) {
        case TNT_PARSE_ESCAPE:
            if (b == '[') {
                terminal->parse_state = TNT_PARSE_CSI;
                tnt_reset_control_buffer(terminal);
            } else if (b == ']') {
                terminal->parse_state = TNT_PARSE_OSC;
                tnt_reset_control_buffer(terminal);
            } else {
                terminal->parse_state = TNT_PARSE_NORMAL;
            }
            return;
        case TNT_PARSE_CSI:
            if (b >= 0x40 && b <= 0x7E) {
                tnt_handle_csi_final(terminal, b);
                terminal->parse_state = TNT_PARSE_NORMAL;
                tnt_reset_control_buffer(terminal);
            } else {
                tnt_append_control_byte(terminal, b);
            }
            return;
        case TNT_PARSE_OSC:
            if (b == 0x07) {
                terminal->parse_state = TNT_PARSE_NORMAL;
            } else if (b == 0x1B) {
                terminal->parse_state = TNT_PARSE_OSC_ESCAPE;
            }
            return;
        case TNT_PARSE_OSC_ESCAPE:
            terminal->parse_state = TNT_PARSE_NORMAL;
            return;
        case TNT_PARSE_NORMAL:
            break;
    }

    switch (b) {
        case 0x1B:
            tnt_reset_utf8(terminal);
            terminal->parse_state = TNT_PARSE_ESCAPE;
            break;
        case '\r':
            tnt_reset_utf8(terminal);
            terminal->cursor_x = 0;
            break;
        case '\n':
            tnt_reset_utf8(terminal);
            terminal->cursor_y++;
            if (terminal->cursor_y >= terminal->rows) {
                terminal->cursor_y = terminal->rows == 0 ? 0 : (terminal->rows - 1);
                tnt_scroll_up(terminal);
            }
            break;
        case '\b':
            tnt_reset_utf8(terminal);
            if (terminal->cursor_x > 0) {
                terminal->cursor_x--;
            }
            break;
        case '\t':
            tnt_reset_utf8(terminal);
            for (int s = 0; s < 4; s++) {
                tnt_put_codepoint(terminal, (uint32_t)' ');
            }
            break;
        default:
            if (b < 0x20) {
                tnt_reset_utf8(terminal);
                return;
            }
            tnt_process_utf8_byte(terminal, b);
            break;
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
    terminal->parse_state = TNT_PARSE_NORMAL;
    tnt_reset_control_buffer(terminal);
    tnt_reset_utf8(terminal);

    terminal->default_foreground = tnt_color_rgba(255, 255, 255, 255);
    terminal->default_background = tnt_color_rgba(0, 0, 0, 255);
    terminal->foreground = terminal->default_foreground;
    terminal->background = terminal->default_background;
    terminal->cursor_color = terminal->foreground;
    terminal->bold = false;
    terminal->italic = false;
    terminal->underline = false;
    terminal->inverse = false;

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
        tnt_process_byte(terminal, data[i]);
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

    size_t len = 0;
    size_t bytes = 0;
    if (!tnt_grid_bytes(terminal->cols, terminal->rows, &len, &bytes)) {
        return false;
    }
    out_frame->cells = (TNTCell *)malloc(len * sizeof(TNTCell));
    if (!out_frame->cells) {
        return false;
    }
    memcpy(out_frame->cells, terminal->grid, bytes);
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

    if (!out_buf || out_buf_len == 0) {
        return 0;
    }

#if defined(TNT_GHOSTTY_VT_ENABLED)
    GhosttyKeyEncoder encoder = NULL;
    GhosttyKeyEvent event = NULL;
    GhosttyResult result = ghostty_key_encoder_new(NULL, &encoder);
    if (result != GHOSTTY_SUCCESS || !encoder) {
        out_buf[0] = '\0';
        return 0;
    }

    result = ghostty_key_event_new(NULL, &event);
    if (result != GHOSTTY_SUCCESS || !event) {
        ghostty_key_encoder_free(encoder);
        out_buf[0] = '\0';
        return 0;
    }

    GhosttyKeyAction ghostty_action = GHOSTTY_KEY_ACTION_PRESS;
    if (action == GHOSTTY_KEY_ACTION_RELEASE) {
        ghostty_action = GHOSTTY_KEY_ACTION_RELEASE;
    } else if (action == GHOSTTY_KEY_ACTION_REPEAT) {
        ghostty_action = GHOSTTY_KEY_ACTION_REPEAT;
    }

    ghostty_key_event_set_action(event, ghostty_action);
    ghostty_key_event_set_key(event, (GhosttyKey)key);
    ghostty_key_event_set_mods(event, (GhosttyMods)mods);

    size_t written = 0;
    result = ghostty_key_encoder_encode(encoder, event, out_buf, out_buf_len, &written);

    ghostty_key_event_free(event);
    ghostty_key_encoder_free(encoder);

    if (result != GHOSTTY_SUCCESS || written >= out_buf_len) {
        out_buf[0] = '\0';
        return 0;
    }
    out_buf[written] = '\0';
    return written;
#else
    (void)key;
    (void)action;
    (void)mods;

    out_buf[0] = '\0';
    return 0;
#endif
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
    if (input_len > 0 && !input) {
        out_buf[0] = '\0';
        return 0;
    }

#if defined(TNT_GHOSTTY_VT_ENABLED)
    if (!ghostty_paste_is_safe(input ? input : "", input_len)) {
        out_buf[0] = '\0';
        return 0;
    }
#endif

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

import Foundation
import TNTGhosttyBridge

public struct TerminalColor: Equatable, Sendable {
    public let r: UInt8
    public let g: UInt8
    public let b: UInt8
    public let a: UInt8

    public init(r: UInt8, g: UInt8, b: UInt8, a: UInt8) {
        self.r = r
        self.g = g
        self.b = b
        self.a = a
    }

    init(_ c: TNTColor) {
        self.init(r: c.r, g: c.g, b: c.b, a: c.a)
    }
}

public struct TerminalCell: Equatable, Sendable {
    public let text: String
    public let foreground: TerminalColor
    public let background: TerminalColor
    public let bold: Bool
    public let italic: Bool
    public let underline: Bool
    public let inverse: Bool
    public let isEmpty: Bool
    public let isWide: Bool
    public let isWideTail: Bool
}

public struct TerminalFrameSnapshot: Equatable, Sendable {
    public let cols: Int
    public let rows: Int
    public let cursorX: Int
    public let cursorY: Int
    public let cursorVisible: Bool
    public let cells: [TerminalCell]
}

public final class GhosttyTerminalCore {
    private var terminal: OpaquePointer?

    public init(
        cols: Int,
        rows: Int,
        cellWidth: Int,
        cellHeight: Int,
        maxScrollback: Int = 10_000
    ) {
        let options = TNTTerminalOptions(
            cols: UInt16(clamping: cols),
            rows: UInt16(clamping: rows),
            cell_width_px: UInt32(clamping: cellWidth),
            cell_height_px: UInt32(clamping: cellHeight),
            max_scrollback: UInt32(clamping: maxScrollback)
        )
        self.terminal = tnt_terminal_create(options)
    }

    deinit {
        if let terminal {
            tnt_terminal_destroy(terminal)
        }
        terminal = nil
    }

    public func writeVT(data: Data) {
        guard let terminal, !data.isEmpty else { return }
        data.withUnsafeBytes { rawBuffer in
            guard let base = rawBuffer.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return }
            tnt_terminal_write_vt(terminal, base, rawBuffer.count)
        }
    }

    @discardableResult
    public func resize(cols: Int, rows: Int, cellWidth: Int, cellHeight: Int) -> Bool {
        guard let terminal else { return false }
        return tnt_terminal_resize(
            terminal,
            UInt16(clamping: cols),
            UInt16(clamping: rows),
            UInt32(clamping: cellWidth),
            UInt32(clamping: cellHeight)
        )
    }

    public func buildFrameSnapshot() -> TerminalFrameSnapshot? {
        guard let terminal else { return nil }
        var frame = TNTFrame()
        guard tnt_terminal_build_frame(terminal, &frame) else { return nil }
        defer { tnt_frame_free(&frame) }

        let cols = Int(frame.cols)
        let rows = Int(frame.rows)
        guard cols > 0, rows > 0, cols <= Int.max / rows else { return nil }
        let cellCount = cols * rows
        guard let base = frame.cells else { return nil }

        var cells: [TerminalCell] = []
        cells.reserveCapacity(max(0, cellCount))
        for index in 0..<max(0, cellCount) {
            let c = base.advanced(by: index).pointee
            cells.append(TerminalCell(
                text: Self.cellText(c),
                foreground: TerminalColor(c.fg),
                background: TerminalColor(c.bg),
                bold: c.bold,
                italic: c.italic,
                underline: c.underline,
                inverse: c.inverse,
                isEmpty: c.is_empty,
                isWide: c.is_wide,
                isWideTail: c.is_wide_tail
            ))
        }

        return TerminalFrameSnapshot(
            cols: cols,
            rows: rows,
            cursorX: Int(frame.cursor_x),
            cursorY: Int(frame.cursor_y),
            cursorVisible: frame.cursor_visible,
            cells: cells
        )
    }

    private static func cellText(_ cell: TNTCell) -> String {
        if cell.codepoint_count == 0 {
            return ""
        }
        let count = Int(min(cell.codepoint_count, 8))
        let scalars = withUnsafePointer(to: cell.codepoints) { tuplePtr in
            tuplePtr.withMemoryRebound(to: UInt32.self, capacity: 8) { rawPtr in
                (0..<count).compactMap { idx -> UnicodeScalar? in
                    UnicodeScalar(rawPtr[idx])
                }
            }
        }
        return String(String.UnicodeScalarView(scalars))
    }
}

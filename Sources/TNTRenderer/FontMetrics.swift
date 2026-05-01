import AppKit

public struct FontMetrics: Sendable {
    public let font: NSFont
    public let cellWidthPx: Int
    public let cellHeightPx: Int
    public let baselineOffsetPx: CGFloat

    public static func defaultMetrics() -> FontMetrics {
        let font = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
        return FontMetrics(font: font)
    }

    public init(font: NSFont) {
        self.font = font

        let sample = "W" as NSString
        let size = sample.size(withAttributes: [.font: font])

        let width = max(1, Int(ceil(size.width)))
        let height = max(1, Int(ceil(font.ascender - font.descender + font.leading)))

        self.cellWidthPx = width
        self.cellHeightPx = height
        self.baselineOffsetPx = ceil(font.ascender)
    }
}


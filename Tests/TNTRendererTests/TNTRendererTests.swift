import XCTest
import AppKit
import TNTCore
import TNTRenderer

final class TNTRendererTests: XCTestCase {
    func testRendererCanDrawSnapshotWithoutCrashing() throws {
        let metrics = FontMetrics.defaultMetrics()
        let renderer = TerminalRenderer(metrics: metrics)

        let core = GhosttyTerminalCore(cols: 20, rows: 4, cellWidth: metrics.cellWidthPx, cellHeight: metrics.cellHeightPx)
        core.writeVT(data: Data("hello\r\n".utf8))
        guard let snapshot = core.buildFrameSnapshot() else {
            XCTFail("Expected snapshot")
            return
        }

        let width = 400
        let height = 120
        let bytesPerRow = width * 4
        var data = Data(count: height * bytesPerRow)

        try data.withUnsafeMutableBytes { raw in
            guard let base = raw.baseAddress else { return }
            guard let ctx = CGContext(
                data: base,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: bytesPerRow,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else {
                XCTFail("Failed to create CGContext")
                return
            }

            renderer.draw(snapshot: snapshot, in: CGRect(x: 0, y: 0, width: width, height: height), ctx: ctx)
        }
    }
}

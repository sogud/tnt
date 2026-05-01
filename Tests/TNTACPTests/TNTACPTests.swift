import XCTest
import TNTACP

final class TNTACPTests: XCTestCase {
    func testContentLengthFramingSingleMessage() throws {
        var framer = ACPMessageFramer()
        let body = #"{"jsonrpc":"2.0","method":"ping"}"#
        let bytes = Data("Content-Length: \(body.utf8.count)\r\n\r\n".utf8) + Data(body.utf8)
        let out = framer.ingest(bytes)
        XCTAssertEqual(out.count, 1)
        XCTAssertEqual(String(decoding: out[0], as: UTF8.self), body)
    }

    func testContentLengthFramingAcrossChunksMultipleMessages() throws {
        var framer = ACPMessageFramer()
        let body1 = #"{"jsonrpc":"2.0","id":1,"method":"a"}"#
        let body2 = #"{"jsonrpc":"2.0","id":2,"method":"b"}"#
        let msg1 = Data("Content-Length: \(body1.utf8.count)\r\n\r\n".utf8) + Data(body1.utf8)
        let msg2 = Data("Content-Length: \(body2.utf8.count)\r\n\r\n".utf8) + Data(body2.utf8)
        let combined = msg1 + msg2

        let first = combined.prefix(17)
        let second = combined.dropFirst(17).prefix(9)
        let third = combined.dropFirst(26)

        XCTAssertEqual(framer.ingest(first).count, 0)
        XCTAssertEqual(framer.ingest(second).count, 0)
        let out = framer.ingest(third)
        XCTAssertEqual(out.count, 2)
        XCTAssertEqual(String(decoding: out[0], as: UTF8.self), body1)
        XCTAssertEqual(String(decoding: out[1], as: UTF8.self), body2)
    }

    func testNDJSONFraming() throws {
        var framer = ACPMessageFramer()
        let line1 = #"{"jsonrpc":"2.0","method":"m1"}"#
        let line2 = #"{"jsonrpc":"2.0","method":"m2"}"#
        let bytes = Data((line1 + "\n" + line2 + "\n").utf8)
        let out = framer.ingest(bytes)
        XCTAssertEqual(out.count, 2)
        XCTAssertEqual(String(decoding: out[0], as: UTF8.self), line1)
        XCTAssertEqual(String(decoding: out[1], as: UTF8.self), line2)
    }

    func testJSONRPCDecodeRequestAndResponse() throws {
        let reqData = Data(#"{"jsonrpc":"2.0","id":3,"method":"initialize","params":{"client":"tnt"}}"#.utf8)
        let req = try JSONRPC.decode(reqData)
        if case .request(let r) = req {
            XCTAssertEqual(r.id, .int(3))
            XCTAssertEqual(r.method, "initialize")
        } else {
            XCTFail("Expected request")
        }

        let respData = Data(#"{"jsonrpc":"2.0","id":3,"result":{"ok":true}}"#.utf8)
        let resp = try JSONRPC.decode(respData)
        if case .response(let r) = resp {
            XCTAssertEqual(r.id, .int(3))
            XCTAssertNil(r.error)
        } else {
            XCTFail("Expected response")
        }

        let req2Data = Data(#"{"jsonrpc":"2.0","id":"req-1","method":"session/new","params":{"cwd":"/tmp","mcpServers":[]}}"#.utf8)
        let req2 = try JSONRPC.decode(req2Data)
        if case .request(let r) = req2 {
            XCTAssertEqual(r.id, .string("req-1"))
            XCTAssertEqual(r.method, "session/new")
        } else {
            XCTFail("Expected request with string id")
        }
    }
}

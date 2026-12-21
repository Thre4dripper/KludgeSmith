import XCTest
@testable import S98Kit

final class ProtocolTests: XCTestCase {
    func hex(_ b: [UInt8]) -> String { b.map { String(format: "%02x", $0) }.joined(separator: " ") }

    func testFullReportIsPadded() {
        let r = S98Protocol.report(S98Protocol.getInfo())
        XCTAssertEqual(r.count, 520)
        XCTAssertEqual(r[0], 9)
        XCTAssertEqual(r[1], 0x82)
    }

    func testAck() {
        XCTAssertEqual(S98Protocol.ackStatus([9, 0x0a, 0x06, 0x01, 0x01, 0, 0, 0]), 1)
        XCTAssertEqual(S98Protocol.ackStatus([9, 0x0a, 0x06, 0x00, 0x02, 0, 0, 0]), 0)
        XCTAssertNil(S98Protocol.ackStatus([3, 0xe9, 0]))
    }

}

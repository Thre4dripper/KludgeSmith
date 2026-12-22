import XCTest
@testable import S98Kit

final class ProtocolTests: XCTestCase {
    func hex(_ b: [UInt8]) -> String { b.map { String(format: "%02x", $0) }.joined(separator: " ") }

    func testReadRequests() {
        XCTAssertEqual(hex(S98Protocol.getInfo()), "82 01 00 01 00 0a 00")
        XCTAssertEqual(hex(S98Protocol.getProfile()), "84 00 00 01 00 80 00")
    }

    func testClockPacket() {
        // 2026-10-25 21:50:43, Sunday
        let p = S98Protocol.systemInfo(year: 2026, month: 10, day: 25, hour: 21, minute: 50, second: 43, weekday: 0)
        XCTAssertEqual(hex(p), "0b 00 00 01 00 0e 00 00 00 00 ea 07 0a 19 15 32 2b 00 00 00 00")
    }

    func testFullReportIsPadded() {
        let r = S98Protocol.report(S98Protocol.getInfo())
        XCTAssertEqual(r.count, 520)
        XCTAssertEqual(r[0], 9)
        XCTAssertEqual(r[1], 0x82)
    }

    func testKeymatrixArgAndEncoding() {
        var m = [UInt32](repeating: 0, count: 126)
        m[0] = 0x0000_0029
        m[59] = 0x0D00_0000
        let p = S98Protocol.setKeymatrix(m, table: 1, layer: 2)
        XCTAssertEqual(Array(p.prefix(7)), [0x03, 0x06, 0, 1, 0, 0xF8, 0x01])
        XCTAssertEqual(Array(p[7..<11]), [0, 0, 0, 0x29])
        XCTAssertEqual(Array(p[(7 + 59 * 4)..<(7 + 60 * 4)]), [0x0D, 0, 0, 0])
    }

    func testAnswerValidationRejectsStatusPackets() {
        let req = S98Protocol.getProfile()
        // What this firmware returns for unsupported reads: a status packet.
        let status: [UInt8] = [9, 0x0a, 0x06, 0x00, 0x02, 0, 0, 0] + [UInt8](repeating: 0x55, count: 93)
        XCTAssertNil(S98Protocol.answerPayload(status, request: req, length: 128))
        // A bare header is not data either.
        XCTAssertNil(S98Protocol.answerPayload([9] + req, request: req, length: 128))
        let good = [9] + req + [UInt8](repeating: 1, count: 128)
        XCTAssertEqual(S98Protocol.answerPayload(good, request: req, length: 128)?.count, 128)
    }

    func testAck() {
        XCTAssertEqual(S98Protocol.ackStatus([9, 0x0a, 0x06, 0x01, 0x01, 0, 0, 0]), 1)
        XCTAssertEqual(S98Protocol.ackStatus([9, 0x0a, 0x06, 0x00, 0x02, 0, 0, 0]), 0)
        XCTAssertNil(S98Protocol.ackStatus([3, 0xe9, 0]))
    }

    func testScreenPackets() {
        XCTAssertEqual(hex(S98Protocol.screenControl(.start, frames: 2, delayMs: 300)), "0d 00 00 01 00 05 00 40 02 00 2c 01")
        let data: [UInt8] = [1, 2, 3, 250]
        XCTAssertEqual(hex(S98Protocol.screenChunk(frame: 1, chunk: 3, data: data[...])),
                       "0c 00 01 03 00 04 00 01 02 03 fa")
    }

    func testProfileAccessors() {
        var bytes = [UInt8](repeating: 0, count: 128)
        bytes[126] = 0x5A; bytes[127] = 0xA5
        var p = Profile(bytes: bytes)!
        p.effect = .breathing
        p.setBrightness(5, for: .breathing)
        p.setSpeed(3, for: .breathing)
        p.setColourSlot(7, for: .breathing)
        XCTAssertEqual(p.bytes[10], 2)
        XCTAssertEqual(p.bytes[56 + 4], 20)
        XCTAssertEqual(p.bytes[57 + 4], 0x37)
        XCTAssertEqual(p.brightness(for: .breathing), 5)
        XCTAssertEqual(p.speed(for: .breathing), 3)
        XCTAssertEqual(p.colourSlot(for: .breathing), 7)
        p.effect = .custom
        XCTAssertEqual(p.bytes[9], 1)
        XCTAssertNil(Profile(bytes: [UInt8](repeating: 0, count: 128)), "profile without 5a a5 marker must be rejected")
    }

    func testTablesSizes() {
        XCTAssertEqual(EffectColorTable().bytes.count, 420)
        XCTAssertEqual(PerKeyColors().bytes.count, 378)
    }

    func testLayout() {
        let l = KeyLayout.s98
        XCTAssertEqual(l.keys.count, 98)
        XCTAssertEqual(l.key(at: KeyLayout.fnIndex)?.label, "Fn")
        XCTAssertEqual(l.defaultMatrix(.windows, .base)[KeyLayout.fnIndex], 0x0D00_0000)
        XCTAssertEqual(l.defaultMatrix(.windows, .base)[11], 0x0008_0000) // Win
        XCTAssertEqual(l.defaultMatrix(.mac, .base)[11], 0x0004_0000)     // Mac table swaps Win/Alt
        XCTAssertEqual(KeyAction(l.defaultMatrix(.windows, .fn1)[12]).label, "My Computer")
    }

    func testRGB565() {
        let ctx = CGContext(data: nil, width: 320, height: 172, bitsPerComponent: 8, bytesPerRow: 1280,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        ctx.setFillColor(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: 320, height: 172))
        let out = ScreenImage.rgb565(ctx.makeImage()!)!
        XCTAssertEqual(out.count, 110_080)
        XCTAssertEqual(Array(out.prefix(2)), [0xF8, 0x00])
    }

    func testPickFrames() {
        let fast = ScreenImage.pickFrames(Array(repeating: 40, count: 50)) // 2 s of 40 ms frames
        XCTAssertEqual(fast.indices.count, 11)
        XCTAssertGreaterThanOrEqual(fast.msPerFrame, 180)
        let slow = ScreenImage.pickFrames([500, 500, 500])
        XCTAssertEqual(slow.indices, [0, 1, 2])
    }
}

final class MusicFrameTests: XCTestCase {
    func testMusicFrameIsGRBInterleaved() {
        var c = PerKeyColors(fill: .black)
        c[0] = RGB(10, 20, 30)
        c[125] = RGB(255, 0, 7)
        let p = S98Protocol.musicFrame(c)
        XCTAssertEqual(Array(p.prefix(7)), [0x08, 0, 0, 1, 0, 0x7A, 0x01])   // 378 bytes
        XCTAssertEqual(Array(p[7..<10]), [20, 10, 30])                      // G, R, B
        XCTAssertEqual(Array(p[(7 + 375)..<(7 + 378)]), [0, 255, 7])
    }
}

final class IdentityTests: XCTestCase {
    private func info(_ id: [UInt8]) -> DeviceInfo { DeviceInfo(raw: id + [0, 0, 0x21, 0x17]) }

    func testUSS98AcceptsOnlyItsOwnID() {
        let s98 = S98Model.forProduct(0x01AF)
        XCTAssertTrue(s98.accepts(info([6, 0, 0, 0, 0, 0x23])))        // read from a real S98 (fw 2117)
        XCTAssertFalse(s98.accepts(info([6, 0, 0, 0, 0, 0x2C])))       // the ISO S98's ID
        XCTAssertFalse(s98.accepts(info([3, 0, 0, 0, 0, 0x23])))       // another RK family
        XCTAssertFalse(s98.accepts(DeviceInfo(raw: [6, 0, 0])))         // short answer
    }

    func testUnlistedModelNeedsTheS98FamilyPrefix() {
        let unknown = S98Model.forProduct(0x021E)                       // no ID in RK's tables
        XCTAssertTrue(unknown.accepts(info([6, 0, 0, 0, 0, 0x99])))
        XCTAssertFalse(unknown.accepts(info([0x0A, 0, 0, 0, 0, 0x99])))
        XCTAssertFalse(unknown.accepts(info([6, 1, 0, 0, 0, 0x99])))
    }

    func testEveryListedModelHasADistinctID() {
        let ids = S98Model.all.compactMap(\.identity)
        XCTAssertEqual(Set(ids.map { $0.map(String.init).joined(separator: ",") }).count, ids.count)
    }
}

// SPDX-License-Identifier: GPL-3.0-or-later
import XCTest
@testable import AuraCore

final class AuraCoreTests: XCTestCase {
    func testRGBPackets() throws {
        for (hex, rgb) in [("FF0000", [255,0,0]), ("00FF00", [0,255,0]), ("0000FF", [0,0,255])] {
            let bytes = try P303Protocol.packet(color: RGB(hex: hex))
            XCTAssertEqual(bytes, [0x51,0x28,0,0,0,4] + rgb.map(UInt8.init) + Array(repeating: 0, count: 55))
        }
    }
    func testOff() throws {
        let packet = try P303Protocol.packet(color: RGB(hex: "000000"), brightness: 0)
        XCTAssertEqual(packet, [0x51,0x28] + Array(repeating: 0, count: 62))
    }
    func testHex() throws {
        XCTAssertEqual(try RGB(hex: "#aAbB00"), try RGB(hex: "AABB00"))
        for value in ["", "FFF", "FFFF0000", "GG0000", " FF0000", "##FFFF00", "１２３４５６"] { XCTAssertThrowsError(try RGB(hex: value)) }
    }
    func testFilter() {
        XCTAssertTrue(DeviceIdentity(vendor: 0xB05, product: 0x1847, page: 0xFF01, usage: 1, transport: "USB").compatible)
        for (v,p,page,u,t) in [(0xB05,0x1847,1,2,"USB"),(0xB05,0x1847,1,6,"USB"),(0xB05,0x18E1,0xFF01,1,"USB"),(0,0x1847,0xFF01,1,"USB"),(0xB05,0x1847,0xFF01,2,"USB"),(0xB05,0x1847,0xFF01,1,"Bluetooth")] {
            XCTAssertFalse(DeviceIdentity(vendor: v, product: p, page: page, usage: u, transport: t).compatible)
        }
    }
    func testUnsupported() throws {
        let rgb = try RGB(hex: "FF0000")
        for brightness in [-1,5,255] { XCTAssertThrowsError(try P303Protocol.packet(color: rgb, brightness: brightness)) }
        XCTAssertThrowsError(try P303Protocol.packet(color: rgb, speed: 1))
        XCTAssertFalse(P303Protocol.supportsSpeed)
    }
    func testConnectionAndErrors() throws {
        let mock = MockTransport()
        let controller = LightingController(transport: mock, connected: false)
        let rgb = try RGB(hex: "FF0000")
        XCTAssertThrowsError(try controller.set(color: rgb)); XCTAssertEqual(mock.packets.count, 0)
        controller.connectionChanged(true)
        try controller.set(color: rgb); XCTAssertEqual(mock.packets.count, 1)
        mock.fail = true
        XCTAssertThrowsError(try controller.set(color: rgb))
        controller.connectionChanged(false)
        XCTAssertThrowsError(try controller.set(color: rgb)); XCTAssertEqual(mock.packets.count, 1)
    }
}
private final class MockTransport: HIDTransport {
    var packets: [[UInt8]] = []
    var fail = false
    func sendLightingReport(_ bytes: [UInt8]) throws {
        if fail { throw AuraError.hid("Simulated disconnect/write failure") }
        packets.append(bytes)
    }
}

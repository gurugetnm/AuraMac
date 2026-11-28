// SPDX-License-Identifier: GPL-3.0-or-later
import XCTest

final class ProductTests: XCTestCase {
    func testCaptureLifecycle() async throws {
        let count = try await CaptureRegressionChecks.run()
        XCTAssertGreaterThan(count, 10)
    }
    func testAudioAndEffectCalculations() throws {
        XCTAssertGreaterThan(try AudioRegressionChecks.run(), 50)
    }
    func testProfilesAndBoundedSchedulerWithMockTransport() throws {
        XCTAssertGreaterThan(try ProductRegressionChecks.run(), 25)
    }
}

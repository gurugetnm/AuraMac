// SPDX-License-Identifier: GPL-3.0-or-later
@main struct AudioCheckRunner {
    static func main() async throws {
        print("Passed \(try AudioRegressionChecks.run()) synthetic audio, effect and frame scheduler checks.")
        print("Passed \(try await CaptureRegressionChecks.run()) mock audio lifecycle, permission-failure, route-signature and cleanup checks.")
    }
}

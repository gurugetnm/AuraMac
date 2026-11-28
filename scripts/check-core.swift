// SPDX-License-Identifier: GPL-3.0-or-later
@main
struct CoreCheckRunner {
    static func main() throws {
        print("Passed \(try ProductRegressionChecks.run()) hardware-free profile, persistence and repeated-update checks.")
    }
}

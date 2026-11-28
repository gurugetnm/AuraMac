// SPDX-License-Identifier: GPL-3.0-or-later
// Hardware-free check compiled alongside OutputGate.swift; never opens HID devices.
import Foundation
import AuraCore

@main
struct CheckOutputGate {
    enum Expected: Error { case failure }
    static func main() throws {
        if CommandLine.arguments.contains("--child") {
            try OutputGate.perform {
                FileHandle.standardOutput.write(Data([1]))
                Thread.sleep(forTimeInterval: 0.2)
            }
            return
        }
        let child = Process()
        child.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
        child.arguments = ["--child"]
        let ready = Pipe()
        child.standardOutput = ready
        try child.run()
        guard try ready.fileHandleForReading.read(upToCount: 1) == Data([1]) else {
            fatalError("Child failed to acquire guard")
        }
        var entered = false
        do {
            try OutputGate.perform { entered = true }
            fatalError("Concurrent operation was allowed")
        } catch is AuraError { }
        precondition(!entered)
        child.waitUntilExit()
        precondition(child.terminationStatus == 0)
        let start = ProcessInfo.processInfo.systemUptime
        do {
            try OutputGate.perform { throw Expected.failure }
        } catch Expected.failure { }
        precondition(ProcessInfo.processInfo.systemUptime - start >= 0.5)
        try OutputGate.perform { entered = true }
        precondition(entered)
        print("Passed shared output guard checks: cross-process exclusion, cooldown after failure, release after failure.")
    }
}

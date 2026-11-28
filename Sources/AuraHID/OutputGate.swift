// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Darwin
import AuraCore

/// Shared by the app and CLI. No device is opened while another operation holds the gate.
enum OutputGate {
    static func perform(cooldown: TimeInterval = 0.5, _ operation: () throws -> Void) throws {
        guard cooldown >= 0.1 else { throw AuraError.unsupported }
        let directory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("AuraMac", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let descriptor = open(directory.appendingPathComponent("output.lock").path,
                              O_CREAT | O_RDWR | O_NOFOLLOW | O_CLOEXEC, S_IRUSR | S_IWUSR)
        guard descriptor >= 0 else { throw AuraError.hid("Cannot open the shared output guard; no report sent.") }
        defer { close(descriptor) }
        var info = stat()
        guard fstat(descriptor, &info) == 0, info.st_uid == getuid(),
              (info.st_mode & S_IFMT) == S_IFREG else {
            throw AuraError.hid("Invalid shared output guard; no report sent.")
        }
        guard flock(descriptor, LOCK_EX | LOCK_NB) == 0 else {
            throw AuraError.hid("Another lighting operation is active or cooling down. Wait and apply again manually.")
        }
        defer { flock(descriptor, LOCK_UN) }
        // Keep the gate closed after the operation, including errors. Never exceed 10 Hz.
        // No timestamp survives reboot; the kernel releases the lock on process exit.
        defer { Thread.sleep(forTimeInterval: cooldown) }
        try operation()
    }
}

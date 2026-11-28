# AuraMac

Native macOS RGB controller for the wired ASUS ROG Strix Impact P303 (0B05:1847). Red, green, blue and off were individually visually confirmed on 2026-11-29. Includes a one-shot CLI and an initial SwiftUI app for static colour and off.

Requires Apple Silicon, macOS 14+, and the Swift 6 toolchain. Full Xcode is required for XCTest; Command Line Tools can build the CLI. No third-party runtime dependencies, root access or security bypasses.

Build and open the local development app:

```sh
zsh scripts/build-app.sh
open dist/AuraMac.app
```

Choose a colour or enter six hex digits, then click Apply colour. Turn off disables logo lighting. Launching the app, editing a colour and reconnecting never apply settings automatically. Connection checks are read-only. The bundle is ad-hoc signed for local development; notarized distribution is not implemented.

Hardware-free checks:

```sh
zsh scripts/build.sh
python3 scripts/smoke-test.py dist/auramac-cli
zsh scripts/check-output-gate.sh
```

```sh
zsh scripts/test.sh
zsh scripts/build.sh
dist/auramac-cli devices
dist/auramac-cli inspect
dist/auramac-cli color FF0000 --dry-run
dist/auramac-cli color FF0000
# Visually confirm red before testing green, then blue, then off.
dist/auramac-cli color 00FF00
dist/auramac-cli color 0000FF
dist/auramac-cli off
```

Run each physical test separately. A successful HID call is not evidence that the logo changed. Commands never save onboard memory. Discovery does not open devices or send reports. Hardware writes select only FF01:01 and refuse ambiguous devices.

Sources/AuraCore: encoding, capabilities and injectable controller. Sources/AuraHID: discovery, constrained nonexclusive transport and shared output guard. Sources/AuraCLI: one-shot commands. Sources/AuraApp: SwiftUI and actor-based orchestration. Tests: hardware-free XCTest. See [protocol evidence](docs/hardware-protocol.md), [progress](DEVELOPMENT.md), and [troubleshooting](docs/troubleshooting.md).

GPL-3.0-or-later; see LICENSE and THIRD_PARTY_NOTICES.md. When distributing binaries, provide corresponding source and build scripts under these terms.

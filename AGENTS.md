# AuraMac development rules

Build in phases: protocol research → read-only CLI → physical RGB validation → SwiftUI → packaging. Do not implement the GUI until the user visually confirms physical RGB control.

Architecture: AuraCore contains value types, capabilities, packet encoding and an injected transport boundary; AuraHID owns IOKit discovery and transport; AuraCLI provides explicit one-shot commands. Future app, preferences and views remain separate from transport. Use Swift concurrency for application orchestration and XCTest with mock transports.

Safety: only 0B05:1847, usage page FF01, usage 01, wired USB may be opened for output. Never seize devices, subscribe to normal input interfaces, change firmware/DPI/buttons, issue undocumented commands, require root, or weaken macOS security. Discovery must not send reports. Never retry writes automatically or save onboard memory implicitly. Rate-limit writes. Close handles after each CLI operation. A successful write is not physical verification. Ask the user to visually confirm every initial colour and off test.

Research protocol changes against pinned upstream sources. Preserve copyright and GPL notices. All project code is GPL-3.0-or-later. Keep DEVELOPMENT.md and docs/hardware-protocol.md accurate. Build and test each phase; physical tests stay out of automated tests. No external dependencies unless needed. Use native ARM64 builds.

# AuraMac development rules

Build in phases: protocol research → read-only CLI → physical RGB validation → SwiftUI → packaging. Do not implement the GUI until the user visually confirms physical RGB control.

Architecture: AuraCore contains value types, capabilities, packet encoding and an injected transport boundary; AuraHID owns IOKit discovery and transport; AuraCLI provides explicit one-shot commands. Future app, preferences and views remain separate from transport. Use Swift concurrency for application orchestration and XCTest with mock transports.

Safety: only 0B05:1847, usage page FF01, usage 01, wired USB may be opened for output. Never seize devices, subscribe to normal input interfaces, change firmware/DPI/buttons, issue undocumented commands, require root, or weaken macOS security. Discovery must not send reports. Never retry writes automatically or save onboard memory implicitly. Rate-limit writes. Close handles after each CLI operation. A successful write is not physical verification. Ask the user to visually confirm every initial colour and off test.

Research protocol changes against pinned upstream sources. Preserve copyright and GPL notices. All project code is GPL-3.0-or-later. Keep DEVELOPMENT.md and docs/hardware-protocol.md accurate. Build and test each phase; physical tests stay out of automated tests. No external dependencies unless needed. Use native ARM64 builds.

## V2 architecture and verification

Static RGB/off and the bounded 10 Hz repeated-update sweep were visually confirmed on 2026-11-29. Native system-audio Bass Pulse was then physically confirmed after contrast tuning, with playback and mouse movement/clicks normal. Do not generalize this evidence to every audio route, native effect or long-duration stress test.

AuraAudio owns Core Audio tap/aggregate lifecycle and Accelerate DSP. AuraAudioBridge contains the preallocated single-producer/single-consumer ring and C real-time callback: no allocations, locks, logging, Swift calls, disk or network work in that callback. AudioCapture and CaptureSession serialize lifecycle and clean up partial failures. Never mute captured processes or alter the default audio device/volume. Request audio permissions only on explicit activation; microphone remains optional.

AuraCore owns Codable presets, validated JSON import/export, software effect calculations and the latest-value LightingFrameGate. AppModel is the main-actor coordinator; MouseService isolates HID operations. LiveLighting publishes only to live meters/preview so audio frames do not redraw every control. Views contain no IOKit calls.

Use only researched static logo packets for software effects. Keep the hardware ceiling at 10 Hz, with duplicate suppression, no catch-up bursts and no retry after failure. Every report retains one-shot nonexclusive open/write/close. A future persistent HID handle still requires bounded vendor response handling first. Stop capture on disable, disconnect, sleep, failure and shutdown. Restore the last app-owned static state, or off if unknown; never claim a device readback that the protocol does not provide.

Audio Sync is a required core feature. Never use simulated values in the live spectrum or waveform. Preserve the distinction between software preview, accepted report and user-confirmed physical output. Audio and permission/route changes need separate physical verification. Run the hardware-free CLT checks in addition to XCTest when available; unavailable XCTest is not a passing suite. Package the exact working source and licence with local DMGs. Do not claim notarization for ad-hoc signed builds.

## Cross-agent handover

AGENTS.md is the single source of shared rules; CLAUDE.md only imports it. HANDOVER.md records the current state and the exact next step; DEVELOPMENT.md is the chronological log. Read both before working and update both after each significant milestone. Hardware-free checks: `scripts/check-core.sh`, `scripts/check-audio.sh`, `scripts/check-output-gate.sh` (isolated lock, safe while the app runs), `python3 scripts/smoke-test.py dist/auramac-cli` after `scripts/build.sh`. `scripts/test.sh` (XCTest) needs full Xcode.

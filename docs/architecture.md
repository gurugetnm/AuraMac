# V2 architecture

- **AuraCore:** device values, packet encoding, injected HIDTransport, profiles and bounded JSON validation, software effect/audio mappings and latest-value frame policy. No IOKit, microphone or UI operations.
- **AuraHID:** exact USB/vendor-interface discovery, constrained report validation, per-user cross-process output gate and one-shot nonexclusive transport. Ordinary CLI writes keep 500 ms cooldown; realtime writes use at least 100 ms. The original packet layout is unchanged.
- **AuraAudioBridge:** C real-time IOProc and preallocated SPSC ring. Never calls Swift, allocates, waits on a lock, writes files or modifies playback buffers in the callback.
- **AuraAudio:** actor-isolated Core Audio tap/aggregate/input lifecycle; Accelerate FFT and feature extraction; injectable CaptureSession for permission/start/read/cleanup tests.
- **AuraApp:** main-actor AppModel coordinates tasks, profiles, settings, sleep/wake and UI. MouseService serializes HID operations away from the main actor. Frame generation awaits a single write and cannot build a task backlog. Generation tokens invalidate obsolete work. Errors stop, rather than retry.
- **LiveLighting:** independent observable frame state. Only the spectrum, waveform, level and mouse preview observe it; other controls are not invalidated at audio-frame frequency.
- **AuraCLI:** explicit one-shot discovery, colour/off commands and a fixed bounded validation sequence. `--dry-run` paths never discover or open devices.

Persistent settings are local and contain no samples. Profiles are validated before atomic writes. Startup/discovery never send hardware reports unless the user has opted into restoring the last non-audio selection. Imported profiles do not imply permission to apply or capture.

The transport still opens/closes per report, matching the physically validated path. Bounded vendor response draining is still required before any future persistent HID handle. OS write acceptance remains distinct from a visually confirmed output. The app cannot read back the state set by another RGB utility.

Real-time privacy and safety boundaries should remain separately testable. Tests share calculation/lifecycle checks with hardware-free command-line harnesses because this development environment lacks XCTest. A complete full-Xcode run remains required on a machine that provides it.

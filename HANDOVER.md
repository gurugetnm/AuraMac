# AuraMac handover

Last updated: 2026-11-29 by Claude Code (resumed from Codex). Rules: AGENTS.md. Log: DEVELOPMENT.md.

## Completed features

All V2 features in DEVELOPMENT.md are implemented in source: native SwiftUI workspace (Overview, Lighting Studio, Audio Sync, Presets, Settings with device diagnostics and error log), real-time preview, HEX/RGB/colour panel, brightness 0–4, software effects (static, breathing, colour cycle, rainbow, pulse, gradient cycle, random, audio reactive, off) with speed control, Audio Sync (Core Audio process tap, optional microphone, vDSP FFT spectrum/waveform, Bass Pulse, Beat Flash, Frequency Spectrum, Rainbow Pulse, Volume Reactive, Custom Colour Pulse), presets with JSON import/export, menu-bar extra, SMAppService launch at login, 2 s read-only reconnect polling with optional restore, sleep/wake handling, ARM64 app bundle and local DMG packaging.

## Current status

Feature-complete for V2, **uncommitted** on `main` (last commit `c8e01e1`). Remaining work is physical verification, not new code.

## Modified files (uncommitted)

Modified: AGENTS.md, DEVELOPMENT.md, Package.swift, README.md, Sources/AuraApp/AuraMacApp.swift, Sources/AuraHID/HIDDevice.swift, Sources/AuraHID/OutputGate.swift, docs/hardware-protocol.md, docs/troubleshooting.md, scripts/build-app.sh, scripts/build.sh, scripts/check-output-gate.sh, scripts/test.sh.
New: CLAUDE.md, HANDOVER.md, Sources/AuraApp/{AppModel,AudioSyncPage,DesignSystem,LibraryViews,LiveLighting,WorkspaceView}.swift, Sources/AuraAudio/, Sources/AuraAudioBridge/, Sources/AuraCore/{Effects,LightingFrameGate,ProductModels}.swift, Tests/AuraCoreTests/{Audio,Capture,Product}RegressionChecks.swift, Tests/AuraCoreTests/ProductTests.swift, docs/{architecture,audio-sync,compatibility,features}.md, scripts/{check-audio-ring.c,check-audio.sh,check-audio.swift,check-core.sh,check-core.swift,make-icon.swift,package-dmg.sh}.

## Latest build and test results (2026-11-29)

- `swift build -c release --triple arm64-apple-macosx14.2`: pass (only harmless CLT search-path linker warnings).
- `scripts/check-core.sh`: 32 pass. `scripts/check-audio.sh`: 75 DSP/effect + 13 capture lifecycle + ring checks pass. `scripts/check-output-gate.sh`: pass. `smoke-test.py dist/auramac-cli`: 10 pass.
- `scripts/test.sh` (XCTest): **cannot run** — XCTest module missing without full Xcode. Not a pass.

## Known bugs / limits

- No protocol readback: restore uses the last state this app sent; changes by other software are invisible.
- Tap path accepts float32 PCM only; other formats surface an error.
- Ad-hoc signed, not notarized.
- `scripts/check-output-gate.sh` previously failed while the app was running (shared lock contention); fixed by isolating its HOME.

## Verified hardware capabilities (user visually confirmed)

- Static red, green, blue and off on the logo zone.
- Bounded 10 Hz repeated-update sweep (59 reports / 6.8 s), mouse movement/clicks normal.
- System-audio Bass Pulse clearly visible, playback/volume unaffected.
- `51 28` updates are volatile: magenta set by CLI reverted to the onboard default pattern after unplug/replug (2026-11-29).
- Onboard save is rejected by firmware: the mouse echoes `51 28` but answers `50 03` with `FF AA` (error). Three physical tests, none persisted. All save code removed. Do not reintroduce it.

## Unverified assumptions

- Intermediate brightness 1–3, every software effect other than Bass Pulse, microphone source, alternate output routes (Bluetooth/speakers), sleep/wake, unplug/replug during capture, launch-at-login approval, long-duration streaming.

## Remaining tasks

1. Physical coverage of the unverified items above, one at a time.
2. Commit the V2 work once the user approves.
3. Run XCTest on a machine with full Xcode.

## Exact next step

Commit V2 (user approval needed), then physically verify the unverified list one at a time, starting with sleep/wake (Settings → turn off on sleep; sleep the Mac, wake, confirm logo state and that Audio Sync did not auto-start). Record each result here and in DEVELOPMENT.md.

# AuraMac development log

## Environment — verified 2026-11-29

- Codex app on Apple Silicon, arm64, macOS 27.2.1 (26B131).
- Swift 6.4.2, Command Line Tools at /Library/Developer/CommandLineTools. Full Xcode is not installed in /Applications; XCTest cannot be imported.
- Empty project at start. No dependencies installed. Upstream repositories cloned to /tmp for source review only.
- `hidutil list` confirms ASUS 0B05:1847, USB, vendor FF01:01 and separate normal 01:02/01:06 interfaces.

## Phase 1 — complete

- Inspected OpenRGB exact PID implementation, rogdrv and its pinned ratbag-python submodule, rogdrv-web and HIDAPI macOS framing.
- Protocol, supported capabilities, response/persistence limits and source commits documented in docs/hardware-protocol.md.
- Architecture/safety conventions in AGENTS.md; GPL-3.0-or-later licence and upstream attribution added.

## Phase 2 — implementation complete, validation in progress

- Modular Swift package with core, IOKit transport and CLI.
- CLI compiled as part of `swift test`; read-only `inspect` executed successfully.
- Native discovery confirmed vendor interface input/output 64 bytes, feature 0; normal interfaces excluded from writes.
- Static/off encoding, strict HEX, capability checks, mock transport and connection/error XCTest cases implemented.
- `swift test` blocked by unavailable XCTest in Command Line Tools. This is an environment failure, not a passing test result. Full Xcode is required to run that suite.
- ARM64 release build succeeded. Binary: dist/auramac-cli. All 10 hardware-free CLI smoke checks passed (red/green/blue packet bytes, off and invalid HEX); these do not replace the blocked XCTest suite.

## Phase 3 — RGB and off physically confirmed

2026-11-29: Reviewed core encoding, interface filtering, transport and CLI. ARM64 release rebuild succeeded and all 10 hardware-free smoke checks passed again. Read-only discovery confirmed one compatible 0B05:1847 FF01:01 USB interface with 64-byte output; normal mouse/keyboard interfaces were excluded.

Executed `dist/auramac-cli color FF0000`, then `color 00FF00`, then `color 0000FF`, then `off`, exactly once each, waiting for the user's visual confirmation between commands. macOS accepted all four 64-byte reports, and the user visually confirmed red, green, blue and off individually on 2026-11-29. Each handle was closed; no save or retry was sent. The final requested state is off. XCTest remains blocked by the previously documented environment limitation.

Sequential manual validation is complete. Never treat OS write acceptance as visual proof. The physical confirmation gate for SwiftUI is now satisfied.

User requested opening this project in the Codex app before hardware testing. App inventory identifies the running Codex app as com.openai.codex (displayed as ChatGPT); computer-use access to that app was explicitly blocked by the tool for safety. No attempt made to bypass that restriction.

## Phase 4 — initial SwiftUI app

- Added a separate AuraApp target with static colour picker, strict HEX entry, explicit Apply and Off buttons, connection status and write-error feedback. A MouseService actor keeps IOKit work off the main actor. No launch, edit, polling or reconnect event sends reports.
- Read-only connection polling runs every two seconds while the window is active. Every Apply/Off re-enumerates and uses the existing constrained one-shot transport, closing its handle immediately afterward. No long-lived HID handle or input subscription is introduced.
- App and rebuilt CLI share a nonblocking file lock for output exclusion, held through a 500 ms cooldown after each operation, including errors. Concurrent operations fail without retry. The lock is scoped to this user's AuraMac processes; other software and older CLI binaries do not cooperate. A forcibly terminated process releases its lock immediately.
- Native ARM64 release app build succeeds using Command Line Tools. `scripts/build-app.sh` creates an ad-hoc signed local development bundle at `dist/AuraMac.app`, including licence/notices. This is not a notarized distribution.
- Hardware-free shared-gate checks are in `scripts/check-output-gate.sh`; CLI packet smoke checks remain in `scripts/smoke-test.py`. XCTest remains unavailable without full Xcode.
- Validation: both executables verified ARM64; rebuilt CLI passed all 10 smoke checks. Shared-gate checks passed cross-process exclusion, cooldown after failure and release after failure. Bundle plist and code signature verification passed. Launched the app and visually inspected its layout: P303 connected status is present; invalid HEX disables Apply, and valid HEX restores it. No GUI Apply/Off action was invoked and no additional hardware reports were sent during app validation.

## Later phases — deferred

Long-lived transport and bounded vendor response handling, preferences, favourites/recent colours, menu bar, login option, effects validation, custom icon and distributable DMG remain unimplemented. The initial app deliberately retains the physically validated one-shot transport; ACK validation, reconnect/power-cycle testing and persistence remain unverified. No onboard save implemented.

## Audio Sync — required core feature, implementation in progress

- User requires native Core Audio process taps (macOS 14.2+), optional microphone input, Accelerate/vDSP analysis, six reactive effects, a dedicated SwiftUI tab, local preferences and synthetic/mock tests. Audio must remain local and normal playback must be preserved. This is required work, not an optional enhancement.
- Static RGB/off confirmation is complete. The next gate is physical validation of repeated volatile updates before implementing capture, analysis and reactive lighting.
- Added a bounded `validate-stream --restore off|RRGGBB [--dry-run]` CLI diagnostic: approximately six seconds, at most 10 Hz and 61 reports, duplicate coalescing, explicit final restore state, and immediate termination without retry or restore write after an error. The shared output guard spans the sequence; each HID report still opens/closes the vendor interface separately. Ordinary static operations retain their 500 ms guard.
- ARM64 CLI build succeeded. The repeated-update hardware test has NOT been run or visually confirmed. Work was interrupted for a commit request before physical testing. Audio capture, DSP, reactive effects and the Audio Sync UI are not yet implemented; no Audio Sync success is claimed.
- Research: Apple's [Core Audio taps guide](https://developer.apple.com/documentation/coreaudio/capturing-system-audio-with-core-audio-taps) describes process taps feeding aggregate devices and the `NSAudioCaptureUsageDescription` permission requirement. Use [unmuted tap playback](https://developer.apple.com/documentation/coreaudio/catapmutebehavior) to preserve playback. Implement against macOS 14.2 APIs, checking SDK availability rather than assuming all APIs in the current sample are available on 14.2.

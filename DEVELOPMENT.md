# AuraMac development log

## Environment and baseline

2026-11-29: Apple Silicon, macOS 27.2.1, Swift 6.4.2 Command Line Tools. Native ARM64 builds. V2 requires macOS 14.2+. Full Xcode is not installed; `swift test` still fails because XCTest cannot be imported. The original test suite is preserved. Hardware-free standalone harnesses execute shared regression routines without XCTest and do not replace running XCTest on a full-Xcode machine.

Pinned protocol sources and GPL attribution were established before the original CLI. Original static RGB/off encoding and strict VID/PID/usage/USB filters are preserved. The public repository is gurugetnm/AuraMac, default branch main.

## Physical evidence — 2026-11-29

- Static red, green, blue and off were sent one at a time and individually visually confirmed by the user.
- Repeated updates: the first bounded six-second sweep was missed by the user. A second explicit run after the user selected Ready sent 59 reports in 6.80 seconds, coalescing two duplicate frames and ending off. The user confirmed the RGB sweep, final off, and normal movement/clicks. Neither run sent a save command. Every report closed its HID handle.
- System audio: actual Core Audio process-tap samples were observed at 48 kHz with a changing spectrum, waveform and RMS meter. The first Bass Pulse response was too subtle; the user clarified that the logo reacted but not visibly enough.
- Tuning: added normalization headroom, a perceptual contrast curve, faster attack/decay and a beat accent. Added a regression for dynamic range. The user then explicitly confirmed clearly visible music-reactive Bass Pulse with normal sound, volume, movement and clicks.
- These are real observations on this mouse, not proof of all routes/effects or indefinite streaming stability. Optional microphone capture, Bluetooth/wired/speaker switching, protected-content behaviour, sleep/wake and each other effect are implemented but not individually physically certified.

## V2 implementation

### Native workspace and profiles

- Resizable native SwiftUI workspace, default 1000 × 720, minimum 860 × 640; Overview, Lighting Studio, Audio Sync, Presets and Settings navigation.
- Original vector P303 illustration with one illuminated logo zone. Preview, last report and visual confirmation are separate states. Light/dark/system appearance and accent selection.
- HEX/RGB inputs, native colour panel/wheel, curated swatches, favourite/recent colours, editable palettes, five brightness levels and software effect speed.
- Ten built-in palettes, custom creation/edit/rename/duplicate/delete, favourites, bounded versioned JSON import/export, atomic local storage. Corrupt local files are preserved rather than overwritten silently. Import changes no hardware.
- Menu-bar on/off, favourite colours, presets, Audio Sync, status, open and quit. Main-window closure can leave the menu app running. Native SMAppService login-item toggle is opt-in.

### Lighting and lifecycle

- Static, breathing, colour cycle, rainbow, pulse, gradient cycle, random colour, audio reactive and off. Animated modes are generated in software using only verified static logo packets; no unsupported native mode or speed command is invented.
- Latest-value LightingFrameGate suppresses duplicates, clamps to 1–10 Hz and has no catch-up backlog. Serial MouseService writes use a per-user interprocess lock with at least 100 ms post-write cooldown for realtime; ordinary static CLI operations retain 500 ms. No automatic retry.
- Handles open nonexclusively and close per report. No long-lived HID handle/input subscription or onboard save is introduced.
- Read-only USB polling every two seconds, explicit disconnect status, stop on disconnection/error, opt-in restore on launch/reconnect, sleep/wake handling, optional sleep-off and asynchronous quit cleanup. Audio never auto-starts at launch/reconnect.
- Restore uses the last static state sent by this app, retained locally; if none is known, off. Hardware state changed by other software cannot be read back.

### Audio Sync

- Native private Core Audio process tap, `.unmuted`, private aggregate input; no default-device or volume changes. Optional default microphone input with AVFoundation permission handling. No third-party audio drivers.
- C callback copies/downmixes supported float32 PCM into a preallocated lock-free SPSC ring. Bounded overflow drops samples. A capture actor consumes the latest 2048 samples; no recordings, analytics, uploads or network path.
- Reused Accelerate/vDSP FFT setup and buffers; Hann window, bass/mid/treble energy, RMS/peak, adaptive beat/refractory period, gain normalization, noise gate, attack/decay, silence detection.
- Bass Pulse, Beat Flash, Frequency Spectrum, Rainbow Pulse, Volume Reactive and Custom Colour Pulse. Source, sensitivity, smoothing, brightness bounds, beat threshold, noise gate, pulse palette and silence settings persist locally.
- Actual spectrum/waveform and level meter. Permission/start/read errors release resources; output route or format changes rebuild capture once, and failures stop rather than loop. Silence/protected audio is not labelled permission success.
- Performance profiling found full SwiftUI control-tree invalidation on each audio frame. LiveLighting now limits frame invalidation to meters and preview. No FFT or HID operations execute in the audio callback.
- Short local observations during music playback: before render isolation, about 28% of one CPU core; after settling with isolated live views, about 2.7%, with about 134 MiB resident memory. These are session snapshots, not a controlled benchmark or long-duration guarantee.

## Validation

- ARM64 CLI and SwiftUI release builds pass. Bundle plist and ad-hoc signature checked during packaging.
- 10 original hardware-free CLI packet/HEX smoke checks pass.
- 32 shared product checks pass: profiles, corrupt/oversized/unsupported JSON, persistence, bounded sweep timing, duplicate suppression and transport failure/no retry.
- 75 synthetic DSP/effect/scheduler checks pass: frequencies/bands, RMS/peak, beats, noise gate, smoothing/sensitivity, dynamic range, silence, colour mapping, effect output and latest-frame rate limits.
- 13 mock capture lifecycle checks pass: permission/start failure, read/device failure, source changes, cleanup and route-signature changes.
- C ring checks pass: latest samples, bounded overflow, untouched playback buffers and cleanup. Shared output-lock checks pass cross-process exclusion, cooldown and release after failure.
- UI inspected in light and dark appearances; invalid HEX disables Apply; invalid preset palette disables Save. Live system-audio capture and tuned Bass Pulse physically confirmed as above.
- XCTest remains blocked by missing full Xcode. Hardware tests are never part of automated test scripts.

## Distribution and limits

`build-app.sh` creates an ARM64 ad-hoc signed local app with original icon, permission descriptions and GPL notices. `package-dmg.sh` creates a local DMG with an Applications shortcut and the exact working source archive. Not notarized; no release-signing identity is configured. No security bypass is used.

The local DMG was created and its image checksum verified successfully. The final source archive includes the same working source and documentation used to build it.

Still requiring broader physical coverage: alternate output routes, microphone, sleep/wake, unplug/replug during capture, launch-at-login approval, all effect styles and long-duration streaming. The current tap path accepts float32 PCM; unsupported input formats surface an error rather than interpreting unknown sample layouts. Device discovery is bounded polling, not input capture.

## Handover session — 2026-11-29 (Claude Code, resumed from Codex)

- Recovered state: V2 feature set is implemented but uncommitted on main (see HANDOVER.md for the file list). Nothing was rebuilt from scratch.
- Baseline: ARM64 release build of all products passes. Core 32, audio 75, capture 13, ring and 10 CLI smoke checks pass. XCTest still blocked (no full Xcode).
- Fixed: `check-output-gate.sh` failed whenever the AuraMac app was running, because it used the real per-user lock the streaming app holds. The check now uses an isolated temporary HOME, so it neither fails nor delays the live app. Behaviour of OutputGate itself is unchanged and correct (the failure was the intended cross-process exclusion).
- Scripts were not executable in the working tree; marked `scripts/*.sh` executable.
- Added CLAUDE.md (imports AGENTS.md) and HANDOVER.md.
- Physical volatility check: CLI static magenta (`51 28`, no save) visually confirmed, then USB unplug/replug returned the logo to the onboard default pattern. Repeated lighting updates are volatile; effects and Audio Sync remain enabled.
- Added explicit save to onboard memory at the user's request: `P303Protocol.savePacket` (`50 03`, from pinned OpenRGB SaveMode), `NativeHIDTransport.saveToOnboardMemory` (one colour + one save under one gate hold, no retry), CLI `save RRGGBB|off [--dry-run]`, Lighting Studio "Save to mouse…" with a confirmation dialog, static/off only, 10 s minimum spacing. Smoke checks now 13 (save packets and invalid input). XCTest gains testSavePacket (still cannot run here). Physical persistence not yet verified.
- Save physical test 1: `save 00FF00` accepted, but the logo reverted to the old onboard pattern after replug. Added a 100 ms gap between colour update and save; re-test pending.
- Save physical test 2 (100 ms gap): also reverted after replug. Removed the app's Save to mouse button and dialog; CLI `save` kept as a labelled experimental diagnostic. README and protocol doc updated.
- Built bounded vendor-response handling into the CLI save path (drain, write, timed read, raw log, close; no parsing, no retry). Hardware-free checks pass; physical test pending.
- Save physical test 3 (response reading): colour echoed as acknowledgement, save answered `FF AA` (error). Firmware rejects onboard save; investigation closed. CLI reports the rejection.
- User asked to drop saving: removed savePacket, saveToOnboardMemory and reply reading, CLI `save`, its smoke checks and testSavePacket. Core, CLI, smoke test and XCTest files match the last commit again. Evidence kept in docs/hardware-protocol.md.

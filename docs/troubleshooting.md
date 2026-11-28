# Troubleshooting

## Mouse and lighting

- Connect the wired P303. Only 0B05:1847, FF01:01, USB with 64-byte output is writable. Similar product names are not enough.
- If multiple compatible mice are connected, keep only the intended one connected.
- Preview is not hardware feedback. Use Apply, then inspect the physical logo. The Looks correct button records your observation, not an acknowledgement from the device.
- Open/write errors show an IOReturn. Check the cable and competing RGB utilities. Failed writes are not retried automatically. Never use sudo, disable SIP or change device firmware to troubleshoot lighting.
- Disconnecting stops effects/capture. Discovery refreshes about every two seconds. Restore after reconnect is an opt-in setting; audio must be started explicitly.
- Static CLI operations hold a 500 ms guard; realtime operations use at least 100 ms. Concurrent app/CLI writes are rejected. Close other copies/tools before trying again manually.
- P303 has one logo zone and no native adjustable speed. Effect speed is software timing; RGB values emulate intensity between the five device brightness levels.

## Audio Sync

- Start music, select System audio, then enable Audio Sync. Check the spectrum, waveform and level meter. The visualiser contains no synthetic demo animation.
- If macOS requests system-audio permission, allow it only if you want this feature. Check System Settings → Privacy & Security → Screen & System Audio Recording. Microphone has a separate permission and is used only when selected.
- A local ad-hoc rebuild may change macOS permission identity and prompt again. This project does not bypass permission controls or require a paid signing identity for its local build workflow.
- Silence can be actual silence, protected content or denied access. Try a permitted audio source. The app never circumvents protected playback.
- If the pulse is too subtle, increase Sensitivity, reduce Smoothing, and keep minimum brightness low. Bass Pulse follows low frequencies and accents detected beats. Frequency Spectrum and Volume Reactive respond differently to vocal-only material.
- A device/format change rebuilds capture once. On failure, capture stops and surfaces the error; choose a supported float32 input and enable it again manually.
- Disabling Audio Sync stops the tap/IOProc and restores the last app-owned static state. When no such state is known, it turns the logo off. State changed by external tools cannot be recovered from the P303 protocol.
- Audio is never recorded, saved or uploaded. Diagnostic logs contain errors/status, not raw samples.

## Profiles and application lifecycle

Profiles live in `~/Library/Application Support/AuraMac/presets.json`. Export JSON to back them up. Import validates size, version and values before saving; imported profiles never activate themselves. If the local file is malformed, it is preserved and reported rather than silently replaced. Back it up before manually repairing it.

Closing the window leaves the menu-bar app running by default. Use Quit to stop it. Launch-at-login registration may need approval in System Settings → Login Items; enabling it is optional. Restore and sleep-off are optional and disabled initially.

## Build and distribution

Full Xcode is needed for XCTest. Command Line Tools can build ARM64 app/CLI and run `check-core.sh`, `check-audio.sh`, `check-output-gate.sh` and the CLI smoke checks. A blocked XCTest invocation is not a passing result.

The local app and DMG are ad-hoc signed, not notarized. No security settings should be weakened to run them. Rebuild locally from the included source when distributing to another developer, or configure appropriate release signing/notarization separately.

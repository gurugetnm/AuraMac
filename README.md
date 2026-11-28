# AuraMac

Native macOS lighting control for the wired **ASUS ROG Strix Impact P303**. SwiftUI, Core Audio process taps and Accelerate. Apple Silicon · macOS 14.2+ · GPL-3.0-or-later.

AuraMac V2 includes a resizable workspace, original mouse preview, Lighting Studio, local presets, a menu-bar app and real system-audio-reactive lighting. Static RGB/off, a bounded 10 Hz colour sweep and tuned Bass Pulse from actual music have been physically confirmed on the connected P303. Other routes and effect styles have separate verification limits; see [hardware compatibility](docs/compatibility.md).

## Build and run

```sh
zsh scripts/build-app.sh
open dist/AuraMac.app
```

Use Lighting Studio to choose a colour or software effect, then Apply. The illustration is a preview; an accepted report is not physical verification. Lighting is never saved to onboard memory; the mouse returns to its own saved pattern when unplugged. This P303 rejects the onboard save command (see docs/hardware-protocol.md).

In Audio Sync, select System audio and enable the toggle. Grant macOS system-audio permission if prompted, then play music. The spectrum and waveform use actual captured samples. The microphone is optional. Audio stays in transient memory and is never recorded or uploaded. Disabling capture restores the last app-owned static lighting state, or turns the logo off when that state is unknown.

Use Settings to choose appearance, accent, optional login launch, menu-bar behaviour and opt-in lighting restoration. Audio capture never starts automatically on launch or reconnection.

## Features

- Static, breathing, colour cycle, rainbow, pulse, gradient cycle, random colour and off; one combined logo zone.
- Bass Pulse, Beat Flash, Frequency Spectrum, Rainbow Pulse, Volume Reactive and Custom Colour Pulse.
- HEX/RGB input, native colour wheel, palettes, favourites, recent colours, brightness and software timing.
- Ten built-in presets, create/edit/rename/duplicate/delete, favourites, JSON import/export and local persistence.
- Menu-bar controls, read-only connection monitoring, disconnect cleanup, sleep/wake handling and optional launch at login.
- Hardware ceiling of 10 Hz, latest-value coalescing, duplicate suppression, nonexclusive writes, no retries or onboard saves.

See [feature details](docs/features.md), [architecture](docs/architecture.md), [protocol evidence](docs/hardware-protocol.md), [audio design](docs/audio-sync.md) and [development evidence](DEVELOPMENT.md).

## Tests

```sh
zsh scripts/build.sh
python3 scripts/smoke-test.py dist/auramac-cli
zsh scripts/check-core.sh
zsh scripts/check-audio.sh
zsh scripts/check-output-gate.sh
zsh scripts/test.sh  # requires full Xcode / XCTest
```

The standalone checks use synthetic audio and mock transports; no automated test touches the mouse or requests audio permission. Full Xcode is required for XCTest. Command Line Tools can build the app and run the standalone checks.

The CLI retains `devices`, `inspect`, `color RRGGBB [--dry-run]`, `off [--dry-run]` and the explicit bounded diagnostic `validate-stream --restore off|RRGGBB [--dry-run]`. Physical diagnostics require a person watching the logo.

## Local installer

```sh
zsh scripts/package-dmg.sh
```

Creates `dist/AuraMac-0.2.0-arm64.dmg` containing the app, licence and exact working source. Local builds are ad-hoc signed, not notarized. No root access, kernel extensions, audio drivers or macOS security changes are required.

[Licence](LICENSE) · [Upstream attribution](THIRD_PARTY_NOTICES.md) · [Troubleshooting](docs/troubleshooting.md)

AuraMac is an independent project and is not affiliated with ASUS. Only the exact wired P303 vendor interface is supported.

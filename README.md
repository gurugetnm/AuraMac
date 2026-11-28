# AuraMac

Native macOS lighting control for the wired **ASUS ROG Strix Impact P303**, built with SwiftUI, Core Audio process taps and Accelerate.

Apple Silicon · macOS 14.2+ · GPL-3.0-or-later

## Download

**[AuraMac 0.2.0 — download the DMG](https://github.com/gurugetnm/AuraMac/releases/latest)**

1. Open `AuraMac-0.2.0-arm64.dmg` and drag AuraMac to Applications.
2. The build is ad-hoc signed and **not notarized**. On first launch, approve it in System Settings → Privacy & Security.
3. macOS asks for audio capture permission only when you turn on Audio Sync.

No root access, kernel extensions, audio drivers or security changes are needed. The DMG includes the licence, notices and full source. Its SHA-256 is listed on the [release page](https://github.com/gurugetnm/AuraMac/releases/tag/v0.2.0).

## Features

- **Workspace:** Overview, Lighting Studio, Audio Sync, Presets and Settings, in light or dark appearance, with a live mouse preview.
- **Lighting Studio:** HEX/RGB input, native colour wheel, palettes, favourite and recent colours, five brightness levels.
- **Effects:** static, breathing, colour cycle, rainbow, pulse, gradient cycle, random colour and off, with a speed control. Effects are generated in software at up to 10 Hz.
- **Audio Sync:** system audio (or an optional microphone) drives the lighting. It shows a live FFT spectrum, waveform and level meter. Six modes: Bass Pulse, Beat Flash, Frequency Spectrum, Rainbow Pulse, Volume Reactive and Custom Colour Pulse.
- **Presets:** ten built-in palettes and your own presets, with JSON import and export.
- **System:** menu-bar controls, optional launch at login, automatic reconnection, sleep/wake handling, device diagnostics and an error log.

## How it works

- Choose a colour or effect in Lighting Studio, then **Apply**. The on-screen mouse is a preview; check the real logo to confirm.
- In Audio Sync, choose System audio, turn it on and play music. Audio is analysed in memory on your Mac and never recorded or uploaded. Turning it off restores your last static colour, or turns the logo off if none is known.
- Audio capture never starts by itself on launch or reconnection.
- **Lighting is not saved to the mouse.** When unplugged, the mouse returns to its own stored pattern; the P303 firmware rejects the onboard save command ([evidence](docs/hardware-protocol.md)). To get your colour back after replugging, turn on "Restore the last lighting selection on launch and reconnect" in Settings and keep AuraMac running (implemented, not yet tested on the mouse).
- AuraMac never changes firmware, DPI or button mappings, and writes to the mouse at most 10 times a second.

## Tested on the mouse

| Capability | Status |
|---|---|
| Static red, green, blue and off | Confirmed |
| Repeated updates at 10 Hz, movement and clicks normal | Confirmed |
| Audio Sync Bass Pulse with music | Confirmed |
| Colours reset on unplug (not saved to the mouse) | Confirmed |
| Saving a colour to the mouse | Not supported by firmware |
| Brightness 1–3, other effects, microphone, other audio outputs, sleep/wake, launch at login, long sessions | Not yet tested |

See [hardware compatibility](docs/compatibility.md) for details.

## Build from source

Requires the Xcode Command Line Tools (Swift 6).

```sh
zsh scripts/build-app.sh      # builds dist/AuraMac.app
open dist/AuraMac.app
zsh scripts/package-dmg.sh    # builds dist/AuraMac-0.2.0-arm64.dmg
```

### Command-line tool

```sh
zsh scripts/build.sh          # builds dist/auramac-cli
```

Commands: `devices`, `inspect`, `color RRGGBB [--dry-run]`, `off [--dry-run]` and the bounded diagnostic `validate-stream --restore off|RRGGBB [--dry-run]`. Physical diagnostics need someone watching the logo.

### Tests

```sh
python3 scripts/smoke-test.py dist/auramac-cli
zsh scripts/check-core.sh
zsh scripts/check-audio.sh
zsh scripts/check-output-gate.sh
zsh scripts/test.sh           # needs full Xcode for XCTest
```

The checks use synthetic audio and mock transports. No automated test touches the mouse or asks for audio permission.

## Documentation

[Features](docs/features.md) · [Architecture](docs/architecture.md) · [Protocol evidence](docs/hardware-protocol.md) · [Audio design](docs/audio-sync.md) · [Troubleshooting](docs/troubleshooting.md) · [Development log](DEVELOPMENT.md)

Contributors and coding agents: read [AGENTS.md](AGENTS.md) for project rules and [HANDOVER.md](HANDOVER.md) for the current state and next step.

## Licence

GPL-3.0-or-later. See [LICENSE](LICENSE) and [upstream attribution](THIRD_PARTY_NOTICES.md).

AuraMac is an independent project and is not affiliated with ASUS. Only the wired P303 vendor interface (0B05:1847, FF01:01) is supported.

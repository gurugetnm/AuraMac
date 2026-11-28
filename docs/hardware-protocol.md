# ASUS ROG Strix Impact P303 protocol

Research date: 2026-11-29. Source-supported behavior is not physical validation.

## Pinned sources

- [OpenRGB](https://gitlab.com/CalcProgrammer1/OpenRGB/-/tree/9c8911c6888a12213901983aace9c96fd0ffc2dc/Controllers/AsusAuraUSBController/AsusAuraMouseController), commit `9c8911c6888a12213901983aace9c96fd0ffc2dc`: `AsusAuraMouseDevices.h`, `AsusAuraMouseControllerDetect.cpp`, `AsusAuraMouseController.cpp`, `RGBController_AsusAuraMouse.cpp`. Primary implementation, GPL-2.0-or-later, Adam Honse.
- [rogdrv](https://github.com/kyokenn/rogdrv/tree/5a4862614c0bc7c7329a6efc163aedecfaf34fdc), GPLv3: frontend delegates hardware to pinned [ratbag-python](https://github.com/kyokenn/ratbag-python/tree/cd6146e17fb4438619b22f53e875a982a279dd31), `ratbag/devices/asus-rog-strix-impact.device` and `ratbag/drivers/asus.py`. Device definition explicitly matches 0B05:1847 and one LED. `_set_led` corroborates the 64-byte command and brightness 0–4.
- [rogdrv-web](https://github.com/AriseFX/rogdrv-web/tree/ba6b93001d109ca656b6d9b7d2c5f9016da422cf), GPLv3: README and `src/protocol/asus` inspected. Only Gladius III AimPoint IDs 1A70/1A72 are supported. It is not evidence of P303 compatibility. No newer-device commands used.
- [HIDAPI macOS backend](https://github.com/libusb/hidapi/blob/71c88299a4c73727d6c6d0bc29b64928b6a2f6d0/mac/hid.c), `set_report`: removes the synthetic zero report ID before calling IOHIDDeviceSetReport.

## Interface and framing

Exact VID 0B05, PID 1847. OpenRGB detector specifies USB interface 2, usage page FF01. Local `hidutil list` confirms primary usage FF01:01, wired USB. Native matching checks VID, PID, primary usage page, usage and USB transport. Interfaces 0001:0002 and 0001:0006 must never be opened by AuraMac.

OpenRGB device table sets `version_protocol = 4`; this selects firmware-version response formatting, not a declared lighting protocol generation. No official protocol revision is established. P303 uses the older standard `51 28` lighting layout, not the newer direct `51 29` command.

Report type: Output, not Feature. Report ID: 0 (unnumbered). HIDAPI buffer: 65 bytes including its zero prefix. Native IOHID buffer: 64 bytes, beginning with 51. Remaining bytes are zero-filled.

| Native offset | Value | Meaning |
|---|---|---|
| 0–1 | 51 28 | Set LED |
| 2 | 00 | Logo zone |
| 3 | 00 | Reserved |
| 4 | 00 | Static mode |
| 5 | 00–04 | Brightness |
| 6–8 | RR GG BB | RGB channels, 0–255 |
| 9 | 00 | Direction |
| 10 | 00 | Random colour disabled |
| 11 | 00 | Speed (no adjustable range on P303) |
| 12–63 | 00 | Padding |

Red prefix: `51 28 00 00 00 04 FF 00 00`; green: `51 28 00 00 00 04 00 FF 00`; blue: `51 28 00 00 00 04 00 00 FF`. Off uses static black with brightness zero. No speculative off opcode.

## Capabilities

Single logo zone (0); OpenRGB explicitly says P303 rejects ALL zone (3). Mode bytes are positions in the model-specific list: static 0, breathing 1, spectrum cycle 2, reactive 4. Position 3 is a NONE placeholder, not a supported effect. Dedicated direct mode is unsupported. Brightness is discrete 0–4. Speed min=max=0; keep speed UI disabled. All effects and brightness are source-supported but unverified on this physical unit.

## Persistence and responses

OpenRGB separates `SendUpdate` from `SaveMode` (`50 03`, with HIDAPI prefix excluded). Its modes have manual-save flags. Onboard save is source-supported, but actual persistence and unsaved power-cycle behavior have not been tested. AuraMac never emits profile, firmware, DPI or button commands, and never saves implicitly.

Onboard save investigation (2026-11-29, closed): `SaveMode` at the pinned commit is native `50 03` + zeros, sent after the colour update. Three physical tests on this P303 (save immediately after `51 28`, with a 100 ms gap, and with bounded reply reading) all reverted to the onboard pattern after unplug/replug. With reply reading, the mouse echoed the `51 28` report byte-for-byte and answered `50 03` with `FF AA` + zeros, matching ratbag-python's generic ASUS error constant. **This P303 firmware rejects `50 03`.** All save code was removed; AuraMac lighting is volatile by design. Do not reintroduce save or try other save opcodes.

On 2026-11-29 a single `51 28` static magenta report (no `50 03`) was sent by the CLI and visually confirmed; after a USB unplug/replug the user observed the logo return to the onboard default colour pattern. The AuraMac app was still running but sends only static colours, so the animated default pattern came from onboard memory. `51 28` updates are therefore physically confirmed volatile across power cycles on this unit.

OpenRGB drains queued input reports before lighting updates and attempts one 10 ms response read afterward, without parsing or requiring it. ratbag-python reads a response in `_query`; its generic error constant is FFAA. These sources do not establish a mandatory validated P303 acknowledgement schema. Initial AuraMac one-shot writes deliberately do not parse acknowledgements and report only OS write acceptance. No firmware query or input capture is needed for discovery. Before a long-lived app transport is added, implement bounded vendor-interface response draining and document observed responses; never infer visible success from them.

## Physical evidence

`hidutil list` confirmed exact device and vendor usage on this Mac. On 2026-11-29, native read-only discovery reconfirmed the compatible USB FF01:01 interface. One report each for red, green, blue and off was sent sequentially, with the user visually confirming each result before the next command. All four were physically confirmed; OS acceptance alone is not evidence. The final requested state is off. Effects, intermediate brightness levels, reconnect and persistence remain unverified. Automated tests never touch hardware.

The SwiftUI app uses the same one-shot transport with fresh discovery for each action. Read-only connection polling does not open devices. App and rebuilt CLI share a per-user output lock; static operations hold a 500 ms post-operation cooldown, while V2 realtime frames hold at least 100 ms after the bounded validation below. Competing calls fail without retries. No long-lived handle or vendor response capture has been added, so the bounded response-handling requirement above remains a prerequisite for any future long-lived transport.

## Repeated-update validation — bounded test confirmed

Rechecked `SendUpdate` and `SaveMode` at the pinned OpenRGB commit above on 2026-11-29. The source separates lighting updates from onboard save, but establishes no safe sustained update frequency for this physical P303. The new CLI `validate-stream --restore off|RRGGBB [--dry-run]` diagnostic uses only static `51 28` logo packets in a finite six-second sweep capped at 10 Hz/61 reports, coalesces duplicate colours and stops on any error without retry. The final requested state is sent only after the sweep succeeds.

The output gate is held across the whole sequence and its final cooldown; the HID handle is opened nonexclusively and closed separately for each report. No long-lived transport, input subscription, undocumented ACK parser or save command is introduced.

On 2026-11-29 the first run was missed by the user. After a Ready response, a second run sent 59 reports in 6.80 seconds, including final off. The user explicitly confirmed the colour sweep and normal mouse movement/clicks. V2 realtime transport therefore allows at most 10 Hz using the same one-shot open/write/close path and static logo packets. Ordinary static commands keep their 500 ms guard. No higher rate is enabled.

Actual 48 kHz Core Audio system capture and tuned music Bass Pulse were subsequently observed; the user confirmed clearly visible physical response with normal playback, volume, movement and clicks. This evidence does not establish every effect, alternate audio route or long-duration stability. The bounded vendor-response requirement remains in force before any future persistent HID handle.

## Licensing

AuraMac uses GPL-3.0-or-later, compatible with OpenRGB's GPL-2.0-or-later option. Packet encoding is a Swift adaptation of the cited OpenRGB layout; retain upstream attribution in source and THIRD_PARTY_NOTICES.md. Distributions must include licence/notices and corresponding source, including build scripts. No upstream binaries or drivers are bundled.

# Third-party notices

AuraMac is GPL-3.0-or-later; see LICENSE. It is provided without warranty.

The P303 packet layout in Sources/AuraCore/Lighting.swift is adapted into Swift from OpenRGB's AsusAuraMouseController::SendUpdate and its model capability table.

Original: Adam Honse (CalcProgrammer1), 2020; OpenRGB contributors. Upstream licence: GPL-2.0-or-later. Source: https://gitlab.com/CalcProgrammer1/OpenRGB at commit 9c8911c6888a12213901983aace9c96fd0ffc2dc. This adaptation excludes unrelated hardware commands and uses native IOHID report framing. Distribution is under GPL-3.0-or-later, exercising the upstream later-version option.

rogdrv, ratbag-python, rogdrv-web and HIDAPI were consulted as documented in docs/hardware-protocol.md. Their code and binaries are not bundled. ASUS and ROG names identify compatible hardware; this project is unofficial.

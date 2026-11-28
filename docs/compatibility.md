# Hardware and platform compatibility

## Supported target

Apple Silicon Mac, macOS 14.2 or later, wired ASUS ROG Strix Impact P303:

| Property | Required value |
|---|---|
| Vendor/product | 0B05:1847 |
| Primary usage | FF01:01 |
| Transport | USB |
| Output report | 64 bytes, unnumbered report ID 0 |
| Lighting | One logo RGB zone |

Normal mouse/keyboard interfaces are never opened for output or input subscriptions. More than one matching mouse causes writes to be rejected. Similar ASUS names or other product IDs are not supported automatically.

## Verification matrix — 2026-11-29

| Feature | Evidence |
|---|---|
| Red / green / blue / off | Individually visually confirmed |
| Bounded repeated static RGB | 59 accepted reports in 6.80 seconds; sweep/off and normal movement/clicks confirmed |
| System-audio tap | Actual changing 48 kHz samples observed |
| Tuned music Bass Pulse | User confirmed clearly visible response and normal playback/volume/mouse controls |
| Other software/reactive effects | Calculation tests; not individually physically confirmed |
| Intermediate device brightness | Source-supported; individual levels not physically confirmed |
| Microphone | Implemented; permission/lifecycle mocks; no physical microphone test |
| Bluetooth / wired / built-in output switching | Native route detection/rebuild implemented; per-route physical coverage pending |
| Sleep/wake, reconnect, login launch | Implemented; full physical matrix pending |
| Onboard persistence | Not tested; no save command implemented |
| Firmware/DPI/buttons | Never accessed or modified |

The 10 Hz ceiling is fixed by this validation phase and cannot be raised in Settings. The test is not proof of indefinite stress stability. Float32 PCM is required by the audio capture path; unsupported formats return an error. Protected application audio may be unavailable under macOS policy.

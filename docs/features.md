# AuraMac V2 features

## Workspace

Overview, Lighting Studio, Audio Sync, Presets and Settings use a native resizable SwiftUI window. The mouse illustration is original vector artwork with a single combined RGB logo. It is not hardware readback. Status distinguishes the selection/preview, the most recent accepted static command, and a user visual confirmation.

## Lighting Studio

The native colour panel provides the macOS colour wheel. HEX and individual RGB fields, eight curated swatches, local favourites/recent colours and up to 12 palette entries are available. Brightness uses the device's five levels; software intensity is additionally represented in RGB values. The P303 has no native speed setting: the speed slider controls software effect time only.

Static and Off issue one command. Breathing, Colour Cycle, Rainbow, Pulse, Gradient Cycle and Random Colour are computed on the Mac and sent as static logo updates at no more than 10 Hz. Colour Cycle and Gradient Cycle currently share smooth palette interpolation. Random Colour uses deterministic time-based hue choices, allowing reproducible testing. Nothing addresses nonexistent independent zones.

While a software effect is running, selection/colour/palette/speed changes feed the latest value to the scheduler. Reapplying cancels the prior loop. A write error stops effects without retry. Stop restores the last app-owned static state (or off if unknown). The physical 10 Hz sweep and music Bass Pulse were verified; each artistic effect is not separately physically certified.

## Audio Sync

System audio uses a Core Audio process tap, not the microphone or a virtual driver. Optional Microphone captures the default input. Six reactive modes use FFT bands, RMS, beats and intensity. Controls include source, sensitivity, attack/decay smoothing, brightness bounds, beat threshold, noise gate, pulse colour/palette and silence behaviour. The spectrum and waveform show only captured audio samples.

The current system mix may include any application audio permitted by macOS. Protected content can be silent. No per-application selector is implemented. Standard system output routing is preserved; alternate physical output routes still need individual coverage.

## Presets and local settings

Cyberpunk, Aurora, Ocean, Sunset, Midnight, Neon, Fire, Ice, Monochrome and Music Reactive are built in. Most built-ins initially use static lighting and provide a curated palette; choose a software effect in Studio or the editor to animate it. Presets can be created, renamed, duplicated, edited, deleted and favourited. JSON import/export is bounded to 1 MB, 200 presets and validated values; imported IDs are regenerated. Importing never applies lighting.

Preset files use `~/Library/Application Support/AuraMac/presets.json`; user settings/favourites/audio preferences use the app's UserDefaults domain. Neither contains audio. Broken profile files are preserved and surfaced as errors.

## Menu bar and lifecycle

The menu bar offers status, on/off, favourite colours, favourite presets, Audio Sync, Open and Quit. Closing the window keeps the app alive by default; this can be changed in Settings. Launch at login uses SMAppService and is off until the user enables it.

Read-only discovery polls every two seconds. Disconnection or a HID error stops processing/capture; reconnection updates status. Restore on launch/reconnect is opt-in, and audio capture never auto-starts. Sleep stops capture/effects; optional sleep-off is best effort. Wake refreshes discovery and follows the restore preference. Quit awaits cleanup and a best-effort static restoration.

Settings offers appearance, accent, lifecycle options, 1–10 Hz maximum rate and advanced diagnostics. Login, sleep/wake and unplug/replug behaviour have code/mocked coverage but still need a full physical matrix on the target Mac.

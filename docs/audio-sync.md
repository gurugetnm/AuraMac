# Audio Sync implementation and evidence

## Official references

- [Apple: Capturing system audio with Core Audio taps](https://developer.apple.com/documentation/coreaudio/capturing-system-audio-with-core-audio-taps)
- [AudioHardwareCreateProcessTap — macOS 14.2+](https://developer.apple.com/documentation/coreaudio/audiohardwarecreateprocesstap(_:_:))
- [CATapMuteBehavior](https://developer.apple.com/documentation/coreaudio/catapmutebehavior)
- [Accelerate: component frequencies in a composite sine wave](https://developer.apple.com/documentation/accelerate/finding-the-component-frequencies-in-a-composite-sine-wave)

API availability was checked against the local SDK and official documentation. The current Apple sample can use newer API wrappers; AuraMac uses the 14.2 C process-tap APIs. No Apple sample implementation or third-party capture library is bundled.

## Capture and privacy

System audio creates a private stereo global process tap with `muteBehavior = .unmuted`, then a private aggregate input containing that tap. It never becomes the user's default device, sets system volume or mutes a process. Microphone is an explicitly selected alternative using the default input and the microphone permission prompt. Usage descriptions are included in the app plist.

The input must be little-endian float32 linear PCM. Unsupported layouts fail visibly. The real-time C IOProc downmixes available channels into a fixed 65,536-sample SPSC ring using acquire/release atomics. It allocates nothing, takes no locks, logs nothing and leaves output buffers untouched. When full it drops input; the consumer chooses the latest 2,048 samples rather than accumulating lag. Temporary samples are memory only. There is no network client, recording file or analytics in the application.

AudioCapture serializes HAL resources and DSP on an actor. Partial start failures unwind IOProc/device/tap/ring resources. CaptureSession supplies an injectable lifecycle boundary tested with mock sources. An output-route/sample-rate/channel change rebuilds once; a failed rebuild stops capture. Disable, disconnect, error, sleep and quit stop capture. Capturing never starts from restoring a preset on launch/reconnect.

System audio permission is requested by macOS when the tap input starts. Access denial/errors are displayed; zero samples can also mean silence or protected content and are not falsely identified as proof of permission. Bluetooth/wired/built-in output paths use normal Core Audio routing. The current physical test did not identify or individually validate all route types.

## Analysis and mapping

Accelerate reuses one FFT setup and preallocated transform buffers. A 2,048-sample Hann window feeds a complex FFT. Band ranges are 20–250 Hz, 250–4,000 Hz and 4,000 Hz to the lower of 20 kHz/Nyquist. RMS and absolute peak are measured independently. A decaying gain reference with a floor avoids runaway gain; sensitivity, noise gating, attack/decay smoothing and a 250 ms silence threshold shape the response. Bass onsets use an adaptive baseline and a 220 ms refractory period.

Normalization includes headroom and a perceptual contrast curve. This was added after real music initially clamped too much of the output near full brightness. Bass Pulse also accents detected beats. Effects produce one combined RGB value; no independent zones are claimed. The frame mailbox coalesces latest values and duplicates, and the transport enforces at least 100 ms after each realtime operation. No save command is emitted.

## Physical evidence

2026-11-29: the user played actual music. AuraMac received changing 48 kHz system samples, spectrum/waveform and RMS values. The initial physical response was reported as too subtle. After contrast/headroom/decay tuning, the user confirmed clearly visible music-reactive Bass Pulse and normal playback, volume, mouse movement and clicks. No audio recording was made.

This establishes the tested system-audio Bass Pulse path on this P303. Microphone, other audio routes, protected sources, other reactive modes and prolonged operation remain separate physical checks. All six mappings and DSP/lifecycle failure behaviour have synthetic or mock coverage.

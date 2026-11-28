# Troubleshooting

- No device: check wired connection and `hidutil list`; only 0B05:1847 with FF01:01 is writable. Similar mouse names are not sufficient.
- Open/write error: record the IOReturn code. Close competing RGB tools and retry manually after checking the connection. If macOS requests access, review its system prompt. Do not run with sudo or disable SIP. Discovery alone does not prove write permission.
- Sandbox denies build caches or hardware access: use the normal Codex approval flow for the specific command. This is separate from macOS device permission.
- Accepted write but unchanged lighting: report what the logo shows. Do not cycle through guessed commands or automatically retry. Physical validation is still incomplete.
- Unplug during operation: an IOKit error is surfaced, the handle is closed, and no retry occurs. Run discovery again after reconnecting.
- Multiple mice: disconnect the extra P303 before writing. Normal keyboard/mouse interfaces are never opened.
- Speed and other zones: unsupported by the researched P303 implementation. No simulated hardware support.

The app checks connections read-only every two seconds and requires an explicit Apply or Off action to send a report. It never restores lighting on launch or reconnect. App and rebuilt CLI reject overlapping lighting operations and hold a 500 ms cooldown; wait before manually trying again. There are no input subscriptions, long-lived HID handles or preference restoration.

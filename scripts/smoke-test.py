#!/usr/bin/env python3
"""Hardware-free CLI integration checks; does not replace XCTest."""
import subprocess
import sys

binary = sys.argv[1]
for color, rgb in [("FF0000", [255, 0, 0]), ("00FF00", [0, 255, 0]), ("0000FF", [0, 0, 255])]:
    result = subprocess.run([binary, "color", color, "--dry-run"], capture_output=True, text=True, check=True)
    packet = bytes.fromhex(result.stdout.splitlines()[0].split(": ", 1)[1])
    assert packet == bytes([0x51, 0x28, 0, 0, 0, 4] + rgb + [0] * 55)
result = subprocess.run([binary, "off", "--dry-run"], capture_output=True, text=True, check=True)
assert bytes.fromhex(result.stdout.splitlines()[0].split(": ", 1)[1]) == bytes([0x51, 0x28] + [0] * 62)
for value in ["", "FFF", "GG0000", "FF000000", " FF0000", "１２３４５６"]:
    result = subprocess.run([binary, "color", value, "--dry-run"], capture_output=True, text=True)
    assert result.returncode != 0 and "Expected exactly six" in result.stderr
print("Passed 10 hardware-free CLI smoke checks (RGB, off, invalid HEX).")

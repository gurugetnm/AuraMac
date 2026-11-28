#!/bin/zsh
# SPDX-License-Identifier: GPL-3.0-or-later
set -eu
cd "$(dirname "$0")/.."
swift build -c release --triple arm64-apple-macosx14.2 --product AuraMac
auramac_bin_dir=$(swift build -c release --triple arm64-apple-macosx14.2 --show-bin-path)
auramac_bundle=dist/AuraMac.app
mkdir -p "$auramac_bundle/Contents/MacOS" "$auramac_bundle/Contents/Resources"
cp "$auramac_bin_dir/AuraMac" "$auramac_bundle/Contents/MacOS/AuraMac"
cp LICENSE THIRD_PARTY_NOTICES.md "$auramac_bundle/Contents/Resources/"
mkdir -p .build/branding
swift scripts/make-icon.swift .build/branding/AuraMac.iconset
iconutil -c icns .build/branding/AuraMac.iconset -o "$auramac_bundle/Contents/Resources/AuraMac.icns"
cat > "$auramac_bundle/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>AuraMac</string>
<key>CFBundleDisplayName</key><string>AuraMac</string>
<key>CFBundleIdentifier</key><string>org.auramac.AuraMac</string>
<key>CFBundleExecutable</key><string>AuraMac</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.2.0</string>
<key>CFBundleVersion</key><string>2</string>
<key>CFBundleIconFile</key><string>AuraMac</string>
<key>NSHumanReadableCopyright</key><string>AuraMac contributors. GPL-3.0-or-later. Independent project; not affiliated with ASUS.</string>
<key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
<key>LSMinimumSystemVersion</key><string>14.2</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSAudioCaptureUsageDescription</key><string>AuraMac analyzes system audio locally to synchronize your mouse lighting with music. Audio is never recorded, saved or uploaded.</string>
<key>NSMicrophoneUsageDescription</key><string>When you select Microphone, AuraMac analyzes its audio locally for reactive lighting. Audio is never recorded, saved or uploaded.</string>
</dict></plist>
PLIST
codesign --force --sign - "$auramac_bundle"
print "Local development app: $auramac_bundle"

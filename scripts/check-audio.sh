#!/bin/zsh
# SPDX-License-Identifier: GPL-3.0-or-later
set -eu
cd "$(dirname "$0")/.."
auramac_check_dir=$(mktemp -d)
trap 'rm -rf "$auramac_check_dir"' EXIT
cat > "$auramac_check_dir/module.modulemap" <<MAP
module AuraAudioBridge { header "$PWD/Sources/AuraAudioBridge/include/AuraAudioBridge.h" export * }
MAP
clang -arch arm64 -mmacosx-version-min=14.2 -I Sources/AuraAudioBridge/include \
    -c Sources/AuraAudioBridge/AudioRing.c -o "$auramac_check_dir/AudioRing.o"
swiftc -target arm64-apple-macosx14.2 -whole-module-optimization -parse-as-library -emit-module -emit-object \
    -module-name AuraCore Sources/AuraCore/*.swift \
    -emit-module-path "$auramac_check_dir/AuraCore.swiftmodule" -o "$auramac_check_dir/AuraCore.o"
swiftc -target arm64-apple-macosx14.2 -I "$auramac_check_dir" -whole-module-optimization -parse-as-library -emit-module -emit-object \
    -module-name AuraAudio Sources/AuraAudio/*.swift \
    -emit-module-path "$auramac_check_dir/AuraAudio.swiftmodule" -o "$auramac_check_dir/AuraAudio.o"
swiftc -target arm64-apple-macosx14.2 -I "$auramac_check_dir" "$auramac_check_dir/AuraCore.o" "$auramac_check_dir/AuraAudio.o" "$auramac_check_dir/AudioRing.o" \
    Tests/AuraCoreTests/AudioRegressionChecks.swift Tests/AuraCoreTests/CaptureRegressionChecks.swift scripts/check-audio.swift \
    -framework Accelerate -framework CoreAudio -framework AVFoundation -o "$auramac_check_dir/check-audio"
"$auramac_check_dir/check-audio"
clang -arch arm64 -mmacosx-version-min=14.2 -I Sources/AuraAudioBridge/include \
    scripts/check-audio-ring.c "$auramac_check_dir/AudioRing.o" -framework CoreAudio -o "$auramac_check_dir/check-audio-ring"
"$auramac_check_dir/check-audio-ring"
